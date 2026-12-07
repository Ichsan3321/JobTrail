begin;

grant jobtrail_pdf_worker to current_user;
grant create on schema public to jobtrail_pdf_worker;
grant select (revision) on public.documents to jobtrail_pdf_worker;

-- Resolve binary pointers at the same MVCC snapshot as the owner's metadata.
create function public.jobtrail_pdf_catalog() returns jsonb
language sql stable security definer set search_path = ''
as $$
    select coalesce(jsonb_agg(jsonb_build_object('document_id', d.id,
        'revision', d.revision, 'generation', o.generation,
        'bytes', o.expected_bytes, 'sha256', o.expected_sha256)), '[]'::jsonb)
    from public.documents d
    join jobtrail_private.pdf_current c on c.owner_id = d.user_id and c.document_id = d.id
    join jobtrail_private.pdf_operations o using (owner_id, document_id, generation)
    join storage.objects s on s.bucket_id = 'jobtrail-private-pdf'
        and s.name = jobtrail_private.pdf_key(o.generation)
        and s.id = o.object_id and s.version = o.object_version
    where d.user_id = jobtrail_private.require_user();
$$;
revoke all on function public.jobtrail_pdf_catalog() from public, anon, authenticated, service_role;
grant execute on function public.jobtrail_pdf_catalog() to authenticated;
alter function public.jobtrail_pdf_catalog() owner to jobtrail_pdf_worker;

create function public.jobtrail_pdf_snapshot() returns jsonb
language sql stable security invoker set search_path = ''
as $$
    select public.jobtrail_load_snapshot() || jsonb_build_object('pdf_files', public.jobtrail_pdf_catalog());
$$;
revoke all on function public.jobtrail_pdf_snapshot() from public, anon, authenticated, service_role;
grant execute on function public.jobtrail_pdf_snapshot() to authenticated;

-- Preserve the original finalization contract and include the authoritative
-- metadata timestamp in every newly committed receipt and its replays.
create or replace function public.jobtrail_pdf_finalize(p_operation uuid) returns jsonb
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
                'generation', op.generation, 'revision', (saved->>'revision')::integer,
                'updated_at', saved->'updated_at');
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

revoke create on schema public from jobtrail_pdf_worker;
revoke jobtrail_pdf_worker from current_user;
notify pgrst, 'reload schema';
commit;
