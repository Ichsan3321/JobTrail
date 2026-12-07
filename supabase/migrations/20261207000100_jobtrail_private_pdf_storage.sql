begin;

create role jobtrail_pdf_worker nologin noinherit nobypassrls;
grant jobtrail_pdf_worker, jobtrail_mutator to current_user;
grant usage, create on schema jobtrail_private, public to jobtrail_pdf_worker;
grant create on schema jobtrail_private to jobtrail_mutator;
grant usage on schema storage to jobtrail_pdf_worker;
-- A fresh name makes a pre-existing bucket a deployment error.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('jobtrail-private-pdf', 'jobtrail-private-pdf', false, 10000000, array['application/pdf']);

-- Bind replacement to a document incarnation as well as its revision. A
-- legacy delete/recreate with the same ID and revision cannot consume an old intent.
alter table public.documents add column pdf_storage_identity uuid not null default gen_random_uuid();

create table jobtrail_private.pdf_operations (
    owner_id uuid not null,
    operation_id uuid not null,
    document_id uuid not null,
    generation uuid not null unique default gen_random_uuid(),
    expected_revision integer check (expected_revision > 0),
    document_identity uuid,
    request_hash bytea not null,
    payload jsonb,
    expected_sha256 text not null,
    expected_bytes integer not null check (expected_bytes between 1 and 10000000),
    expires_at timestamptz not null default (clock_timestamp() + interval '1 hour'),
    object_id uuid,
    object_version text,
    pages integer check (pages between 1 and 500),
    receipt jsonb,
    cleanup_after timestamptz,
    next_cleanup_at timestamptz,
    cleaned_at timestamptz,
    primary key (owner_id, operation_id),
    unique (owner_id, document_id, generation)
);

create table jobtrail_private.pdf_current (
    owner_id uuid not null,
    document_id uuid not null,
    generation uuid not null unique,
    primary key (owner_id, document_id),
    foreign key (owner_id, document_id) references public.documents(user_id, id) on delete cascade,
    foreign key (owner_id, document_id, generation)
        references jobtrail_private.pdf_operations(owner_id, document_id, generation)
);

alter table jobtrail_private.pdf_current enable row level security;
alter table jobtrail_private.pdf_operations enable row level security;
revoke all on jobtrail_private.pdf_current, jobtrail_private.pdf_operations
    from public, anon, authenticated, service_role;

grant select, insert, update on jobtrail_private.pdf_operations, jobtrail_private.pdf_current
    to jobtrail_pdf_worker;
create policy pdf_operations_worker on jobtrail_private.pdf_operations to jobtrail_pdf_worker
using (true) with check (true);
create policy pdf_current_worker on jobtrail_private.pdf_current to jobtrail_pdf_worker
using (true) with check (true);
grant select (id, user_id, pdf_storage_identity) on public.documents to jobtrail_pdf_worker;
create policy pdf_document_owner_read on public.documents for select to jobtrail_pdf_worker
using (user_id = (select jobtrail_private.request_user_id()));
grant select (id, version, name, bucket_id) on storage.objects to jobtrail_pdf_worker;
create policy jobtrail_pdf_worker_catalog on storage.objects for select to jobtrail_pdf_worker
using (bucket_id = 'jobtrail-private-pdf');
create policy jobtrail_pdf_worker_catalog_boundary on storage.objects as restrictive
for select to jobtrail_pdf_worker using (bucket_id = 'jobtrail-private-pdf');

-- Keep Auth-table access and the released document lock at their original
-- ownership boundaries. The new role has no direct write to documents.
create function jobtrail_private.pdf_owner_exists(p_owner uuid) returns boolean
language sql stable security definer set search_path = ''
as $$ select exists (select 1 from auth.users where id = p_owner) $$;

create function jobtrail_private.pdf_lock_original(p_document uuid, p_identity uuid) returns boolean
language sql security definer set search_path = ''
as $$
    select exists (select 1 from public.documents where user_id = jobtrail_private.require_user()
        and id = p_document and pdf_storage_identity = p_identity for update);
$$;

create function jobtrail_private.pdf_key(p_generation uuid) returns text
language sql immutable strict set search_path = ''
as $$ select p_generation::text || '.pdf' $$;

create function jobtrail_private.pdf_retire() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
    update jobtrail_private.pdf_operations
    set cleanup_after = clock_timestamp() + interval '24 hours'
    where generation = old.generation;
    return null;
end
$$;

create trigger pdf_retire_current
after update of generation or delete on jobtrail_private.pdf_current
for each row execute function jobtrail_private.pdf_retire();

-- All byte access goes through the trusted worker. Owner reads first resolve
-- the committed pointer with the owner's JWT. Do not allow app roles to list,
-- make public/bearer links, or otherwise access this bucket directly.
create policy jobtrail_pdf_no_client_read on storage.objects as restrictive for select to anon, authenticated
using (bucket_id <> 'jobtrail-private-pdf');
create policy jobtrail_pdf_no_client_insert on storage.objects as restrictive for insert to anon, authenticated
with check (bucket_id <> 'jobtrail-private-pdf');
create policy jobtrail_pdf_no_client_update on storage.objects as restrictive for update to anon, authenticated
using (bucket_id <> 'jobtrail-private-pdf') with check (bucket_id <> 'jobtrail-private-pdf');
create policy jobtrail_pdf_no_client_delete on storage.objects as restrictive for delete to anon, authenticated
using (bucket_id <> 'jobtrail-private-pdf');

create function public.jobtrail_pdf_reserve(
    p_operation uuid, p_document uuid, p_expected_revision integer, p_title text,
    p_category text, p_file_name text, p_version text, p_notes text, p_sha256 text, p_bytes integer
) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
    actor uuid := jobtrail_private.require_user();
    request_payload jsonb;
    request_digest bytea;
    document_identity uuid;
    op jobtrail_private.pdf_operations;
begin
    p_title := jobtrail_private.trim_text(p_title);
    p_file_name := jobtrail_private.trim_text(p_file_name);
    p_version := jobtrail_private.trim_text(p_version);
    if not jobtrail_private.pdf_owner_exists(actor) then
        raise exception using errcode = '42501', message = 'Authentication required';
    end if;
    if p_operation is null or p_document is null or p_expected_revision <= 0
        or coalesce(length(p_title), 0) not between 1 and 250
        or coalesce(length(p_version), 0) not between 1 and 80
        or coalesce(length(p_notes), 10001) > 10000
        or p_category is null or p_category not in ('cv_resume', 'portfolio')
        or coalesce(length(p_file_name), 0) not between 5 and 240
        or p_file_name !~* '\.pdf$' or p_file_name ~ '[[:cntrl:]/]'
        or strpos(p_file_name, chr(92)) > 0
        or p_sha256 is null or p_sha256 !~ '^[0-9a-f]{64}$'
        or p_bytes is null or p_bytes not between 1 and 10000000 then
        raise exception using errcode = '22023', message = 'Invalid PDF reservation';
    end if;

    request_payload := jsonb_build_array(p_title, p_category, p_file_name, p_version, p_notes);
    request_digest := jobtrail_private.fingerprint(
        jsonb_build_array(p_document, p_expected_revision, request_payload, p_sha256, p_bytes));

    -- First resolve replay, even if the target has since changed or been deleted.
    select * into op from jobtrail_private.pdf_operations
    where owner_id = actor and operation_id = p_operation;
    if not found then
        if p_expected_revision is not null then
            select pdf_storage_identity into document_identity from public.documents
            where user_id = actor and id = p_document;
            if not found then
                raise exception using errcode = 'JT001', message = 'Record unavailable';
            end if;
        end if;

        insert into jobtrail_private.pdf_operations (owner_id, operation_id, document_id,
            expected_revision, document_identity, request_hash, payload, expected_sha256, expected_bytes)
        values (actor, p_operation, p_document, p_expected_revision,
            document_identity, request_digest, request_payload, p_sha256, p_bytes)
        on conflict (owner_id, operation_id) do nothing;
        select * into strict op from jobtrail_private.pdf_operations
        where owner_id = actor and operation_id = p_operation;
    end if;
    if op.request_hash <> request_digest then
        raise exception using errcode = 'JT004', message = 'PDF operation payload conflict';
    end if;
    return jsonb_build_object('operation_id', op.operation_id, 'expires_at', op.expires_at);
end
$$;

-- The upload worker uses this owner proof with the user JWT. Its service
-- credential is used only for the subsequent reserved candidate and bytes.
create function public.jobtrail_pdf_upload_owner(p_operation uuid) returns uuid
language sql stable security definer set search_path = ''
as $$
    select o.owner_id from jobtrail_private.pdf_operations o
    where o.owner_id = jobtrail_private.require_user() and o.operation_id = p_operation
        and o.receipt is null and o.object_id is null and o.expires_at > statement_timestamp()
        and jobtrail_private.pdf_owner_exists(o.owner_id);
$$;

-- Service-only lookup. p_owner comes from the owner proof or a protected job.
create function public.jobtrail_pdf_candidate(p_owner uuid, p_operation uuid) returns jsonb
language sql stable security definer set search_path = ''
as $$
    select jsonb_build_object('key', jobtrail_private.pdf_key(o.generation),
        'bytes', o.expected_bytes, 'sha256', o.expected_sha256,
        'object_id', s.id, 'object_version', s.version)
    from jobtrail_private.pdf_operations o
    left join storage.objects s on s.bucket_id = 'jobtrail-private-pdf'
        and s.name = jobtrail_private.pdf_key(o.generation)
    where o.owner_id = p_owner and o.operation_id = p_operation
        and o.receipt is null and o.object_id is null and o.expires_at > statement_timestamp()
        and jobtrail_private.pdf_owner_exists(o.owner_id);
$$;

create function public.jobtrail_pdf_attest(
    p_owner uuid, p_operation uuid, p_object uuid, p_object_version text,
    p_bytes integer, p_sha256 text, p_pages integer, p_rejected boolean
) returns void
language plpgsql security definer set search_path = ''
as $$
declare
    op jobtrail_private.pdf_operations;
begin
    select * into op from jobtrail_private.pdf_operations
    where owner_id = p_owner and operation_id = p_operation for update;
    if not found or op.expires_at <= clock_timestamp() or op.receipt is not null
        or op.object_id is not null or p_rejected is null
        or p_object is null or coalesce(p_object_version, '') = ''
        or not exists (select 1 from storage.objects s
            where s.bucket_id = 'jobtrail-private-pdf' and s.name = jobtrail_private.pdf_key(op.generation)
                and s.id = p_object and s.version = p_object_version) then
        raise exception using errcode = 'JT001', message = 'PDF candidate unavailable';
    end if;

    if not p_rejected and (p_bytes is distinct from op.expected_bytes
        or p_sha256 is distinct from op.expected_sha256
        or p_pages is null or p_pages not between 1 and 500) then
        raise exception using errcode = '22023', message = 'PDF attestation does not match reservation';
    end if;

    if p_rejected then
        update jobtrail_private.pdf_operations
        set receipt = jsonb_build_object('state', 'failed', 'code', 'invalid_pdf'),
            payload = null, cleanup_after = clock_timestamp() + interval '24 hours'
        where generation = op.generation;
    else
        update jobtrail_private.pdf_operations
        set object_id = p_object, object_version = p_object_version, pages = p_pages
        where generation = op.generation;
    end if;
end
$$;

create function public.jobtrail_pdf_operation(p_operation uuid) returns jsonb
language sql stable security definer set search_path = ''
as $$
    select coalesce(o.receipt, jsonb_build_object('state', case
        when o.expires_at <= statement_timestamp() then 'expired'
        when o.object_id is not null then 'validated'
        when exists (select 1 from storage.objects s where s.bucket_id = 'jobtrail-private-pdf'
            and s.name = jobtrail_private.pdf_key(o.generation)) then 'uploaded'
        else 'pending_upload' end))
    from jobtrail_private.pdf_operations o
    where o.owner_id = jobtrail_private.require_user() and o.operation_id = p_operation;
$$;

create function public.jobtrail_pdf_finalize(p_operation uuid) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
    actor uuid := jobtrail_private.require_user();
    op jobtrail_private.pdf_operations;
    result jsonb;
    saved jsonb;
begin
    select * into op from jobtrail_private.pdf_operations
    where owner_id = actor and operation_id = p_operation for update;
    if not found then
        raise exception using errcode = 'JT001', message = 'PDF operation unavailable';
    end if;
    if op.receipt is not null then
        return op.receipt;
    end if;

    if op.expires_at <= clock_timestamp() then
        result := jsonb_build_object('state', 'failed', 'code', 'expired');
    elsif op.object_id is null then
        return jsonb_build_object('state', 'awaiting_validation');
    elsif not exists (select 1 from storage.objects s
        where s.bucket_id = 'jobtrail-private-pdf' and s.name = jobtrail_private.pdf_key(op.generation)
            and s.id = op.object_id and s.version = op.object_version) then
        result := jsonb_build_object('state', 'failed', 'code', 'candidate_changed');
    else
        begin
            if op.expected_revision is not null
                and not jobtrail_private.pdf_lock_original(op.document_id, op.document_identity) then
                raise exception using errcode = 'JT001', message = 'Original document unavailable';
            end if;
            saved := public.jobtrail_save_document(op.document_id, op.expected_revision is null,
                op.payload->>0, op.payload->>1, op.payload->>2, op.payload->>3, op.payload->>4,
                op.expected_revision);
            -- A legacy metadata create with the same ID cannot authorize attaching a file.
            if (saved->>'replayed')::boolean then
                raise exception using errcode = 'JT004', message = 'Document create ID conflict';
            end if;
            insert into jobtrail_private.pdf_current (owner_id, document_id, generation)
            values (actor, op.document_id, op.generation)
            on conflict (owner_id, document_id) do update set generation = excluded.generation;
            result := jsonb_build_object('state', 'committed', 'document_id', op.document_id,
                'generation', op.generation, 'revision', (saved->>'revision')::integer);
        exception when sqlstate 'JT001' or sqlstate 'JT002' or sqlstate 'JT004' then
            result := jsonb_build_object('state', 'failed', 'code', sqlstate);
        end;
    end if;

    update jobtrail_private.pdf_operations
    set receipt = result, payload = null,
        cleanup_after = case when result->>'state' = 'failed' then clock_timestamp() + interval '24 hours' end
    where generation = op.generation;
    return result;
end
$$;

create function public.jobtrail_pdf_current(p_document uuid) returns jsonb
language sql stable security definer set search_path = ''
as $$
    select jsonb_build_object('key', jobtrail_private.pdf_key(o.generation), 'generation', o.generation,
        'bytes', o.expected_bytes, 'sha256', o.expected_sha256, 'pages', o.pages)
    from jobtrail_private.pdf_current c
    join jobtrail_private.pdf_operations o using (owner_id, document_id, generation)
    join storage.objects s on s.bucket_id = 'jobtrail-private-pdf'
        and s.name = jobtrail_private.pdf_key(o.generation)
        and s.id = o.object_id and s.version = o.object_version
    where c.owner_id = jobtrail_private.require_user() and c.document_id = p_document;
$$;

-- Lease a bounded batch. An expired or retired generation can never be
-- recommitted. Keep tombstones so a late Storage row is picked up again.
create function public.jobtrail_pdf_claim_cleanup() returns table (generation uuid, object_key text)
language sql security definer set search_path = ''
as $$
    with due as (
        select o.generation from jobtrail_private.pdf_operations o
        where coalesce(o.cleanup_after, o.expires_at + interval '24 hours') <= clock_timestamp()
            and coalesce(o.next_cleanup_at, '-infinity'::timestamptz) <= clock_timestamp()
            and (o.cleanup_after is not null or o.receipt->>'state' is distinct from 'committed')
            and not exists (select 1 from jobtrail_private.pdf_current c where c.generation = o.generation)
            and (o.cleaned_at is null or exists (select 1 from storage.objects s
                where s.bucket_id = 'jobtrail-private-pdf' and s.name = jobtrail_private.pdf_key(o.generation)))
        order by coalesce(o.cleanup_after, o.expires_at + interval '24 hours'), o.generation
        limit 20 for update of o skip locked
    )
    update jobtrail_private.pdf_operations o
    set next_cleanup_at = clock_timestamp() + interval '5 minutes',
        cleaned_at = null, payload = null,
        receipt = coalesce(o.receipt, jsonb_build_object('state', 'failed', 'code', 'expired'))
    from due where o.generation = due.generation
    returning o.generation, jobtrail_private.pdf_key(o.generation);
$$;

create function public.jobtrail_pdf_finish_cleanup(p_generation uuid) returns boolean
language sql security definer set search_path = ''
as $$
    with done as (
        update jobtrail_private.pdf_operations o set cleaned_at = clock_timestamp()
        where o.generation = p_generation and o.next_cleanup_at is not null
            and not exists (select 1 from jobtrail_private.pdf_current c where c.generation = o.generation)
            and not exists (select 1 from storage.objects s where s.bucket_id = 'jobtrail-private-pdf'
                and s.name = jobtrail_private.pdf_key(o.generation))
        returning 1
    )
    select exists (select 1 from done);
$$;

revoke all on function jobtrail_private.pdf_key(uuid), jobtrail_private.pdf_retire(),
    jobtrail_private.pdf_owner_exists(uuid), jobtrail_private.pdf_lock_original(uuid,uuid)
    from public, anon, authenticated, service_role;
grant execute on function jobtrail_private.pdf_key(uuid), jobtrail_private.pdf_owner_exists(uuid),
    jobtrail_private.pdf_lock_original(uuid,uuid), jobtrail_private.request_user_id(),
    jobtrail_private.require_user(), jobtrail_private.trim_text(text), jobtrail_private.fingerprint(jsonb),
    public.jobtrail_save_document(uuid,boolean,text,text,text,text,text,integer)
    to jobtrail_pdf_worker;
alter function jobtrail_private.pdf_retire() owner to jobtrail_pdf_worker;
alter function jobtrail_private.pdf_lock_original(uuid,uuid) owner to jobtrail_mutator;

do $$
declare
    rpc record;
begin
    for rpc in
        select p.oid::regprocedure as signature, p.proname
        from pg_proc p join pg_namespace n on n.oid = p.pronamespace
        where n.nspname = 'public' and p.proname like 'jobtrail_pdf_%'
    loop
        execute format('revoke all on function %s from public, anon, authenticated, service_role', rpc.signature);
        if rpc.proname in ('jobtrail_pdf_candidate', 'jobtrail_pdf_attest',
                'jobtrail_pdf_claim_cleanup', 'jobtrail_pdf_finish_cleanup') then
            execute format('grant execute on function %s to service_role', rpc.signature);
        else
            execute format('grant execute on function %s to authenticated', rpc.signature);
        end if;
        execute format('alter function %s owner to jobtrail_pdf_worker', rpc.signature);
    end loop;
end
$$;

revoke create on schema jobtrail_private, public from jobtrail_pdf_worker;
revoke create on schema jobtrail_private from jobtrail_mutator;
revoke jobtrail_pdf_worker, jobtrail_mutator from current_user;

notify pgrst, 'reload schema';
commit;
