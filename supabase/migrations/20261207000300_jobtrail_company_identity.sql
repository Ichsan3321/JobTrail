begin;

-- Optional public registry metadata. A manual or legacy name is still valid.
alter table public.applications
    add column company_lei text check (company_lei ~ '^[A-Z0-9]{18}[0-9]{2}$'),
    add column company_create_lei text check (company_create_lei ~ '^[A-Z0-9]{18}[0-9]{2}$');

grant select (company_lei) on public.applications to authenticated;
grant update (company_lei, company_create_lei) on public.applications to jobtrail_mutator;

create function jobtrail_private.clear_company_identity_after_manual_rename() returns trigger
language plpgsql set search_path = ''
as $$
begin
    if new.company is distinct from old.company then
        new.company_lei := null;
    end if;
    return new;
end
$$;
revoke all on function jobtrail_private.clear_company_identity_after_manual_rename()
    from public, anon, authenticated, service_role;
create trigger clear_company_identity_after_manual_rename
before update of company on public.applications
for each row execute function jobtrail_private.clear_company_identity_after_manual_rename();

create function public.jobtrail_create_application_company(
    p_id uuid, p_company text, p_company_lei text, p_position text, p_source text,
    p_applied_on date, p_status text, p_location text, p_work_type text,
    p_salary_monthly_idr bigint, p_notes text, p_document_ids uuid[]
) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
    actor uuid := jobtrail_private.require_user();
    receipt jsonb;
    original_lei text;
begin
    if p_company_lei is not null and p_company_lei !~ '^[A-Z0-9]{18}[0-9]{2}$' then
        raise exception using errcode = '22023', message = 'Invalid company identifier';
    end if;
    receipt := public.jobtrail_create_application(p_id, p_company, p_position, p_source,
        p_applied_on, p_status, p_location, p_work_type, p_salary_monthly_idr, p_notes, p_document_ids);
    if (receipt->>'replayed')::boolean then
        select company_create_lei into original_lei from public.applications
        where user_id = actor and id = p_id;
        if original_lei is distinct from p_company_lei then
            raise exception using errcode = 'JT004', message = 'Create ID conflict';
        end if;
    else
        update public.applications
        set company_lei = p_company_lei, company_create_lei = p_company_lei
        where user_id = actor and id = p_id;
    end if;
    return receipt;
end
$$;

create function public.jobtrail_update_application_company(
    p_id uuid, p_expected_revision integer, p_company text, p_company_lei text,
    p_position text, p_source text, p_applied_on date, p_status text, p_location text,
    p_work_type text, p_salary_monthly_idr bigint, p_notes text, p_document_ids uuid[]
) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
    actor uuid := jobtrail_private.require_user();
    receipt jsonb;
begin
    if p_company_lei is not null and p_company_lei !~ '^[A-Z0-9]{18}[0-9]{2}$' then
        raise exception using errcode = '22023', message = 'Invalid company identifier';
    end if;
    receipt := public.jobtrail_update_application(p_id, p_expected_revision, p_company,
        p_position, p_source, p_applied_on, p_status, p_location, p_work_type,
        p_salary_monthly_idr, p_notes, p_document_ids);
    update public.applications set company_lei = p_company_lei
    where user_id = actor and id = p_id;
    return receipt;
end
$$;

-- Add only an optional column and capability to the released snapshot.
create or replace function public.jobtrail_load_snapshot() returns jsonb
language sql stable security invoker set search_path = ''
as $$
    select jsonb_build_object(
        'company_identity_version', 1,
        'entity_revision_version', 1,
        'reference_instant', statement_timestamp(),
        'reference_date', (statement_timestamp() at time zone interval '+07:00')::date,
        'applications', coalesce((select jsonb_agg(to_jsonb(a) order by a.applied_on desc, a.id)
            from (select id, company, company_lei, position, source, applied_on, status, location, work_type,
                salary_monthly_idr::text as salary_monthly_idr, notes, revision
                from public.applications) as a), '[]'::jsonb),
        'agendas', coalesce((select jsonb_agg(to_jsonb(a) order by a.scheduled_at, a.id)
            from (select id, application_id, type, scheduled_at, location_or_link, notes, revision
                from public.agendas) as a), '[]'::jsonb),
        'history', coalesce((select jsonb_agg(to_jsonb(h) order by h.application_id, h.event_no)
            from (select id, application_id, status, changed_at, event_no
                from public.application_status_history) as h), '[]'::jsonb),
        'documents', coalesce((select jsonb_agg(to_jsonb(d) order by d.updated_at desc, d.id)
            from (select id, title, category, file_name, version, updated_at, notes, revision
                from public.documents) as d), '[]'::jsonb),
        'application_documents', coalesce((select jsonb_agg(to_jsonb(l)
                order by l.application_id, l.document_id)
            from (select application_id, document_id from public.application_documents) as l), '[]'::jsonb)
    );
$$;

grant jobtrail_mutator to current_user;
grant create on schema public to jobtrail_mutator;
do $$
declare
    signatures regprocedure;
begin
    foreach signatures in array array[
        'public.jobtrail_create_application_company(uuid,text,text,text,text,date,text,text,text,bigint,text,uuid[])'::regprocedure,
        'public.jobtrail_update_application_company(uuid,integer,text,text,text,text,date,text,text,text,bigint,text,uuid[])'::regprocedure
    ] loop
        execute format('revoke all on function %s from public, anon, authenticated, service_role', signatures);
        execute format('grant execute on function %s to authenticated', signatures);
        execute format('alter function %s owner to jobtrail_mutator', signatures);
    end loop;
end
$$;
revoke create on schema public from jobtrail_mutator;
revoke jobtrail_mutator from current_user;
notify pgrst, 'reload schema';
commit;
