-- Storage catalog shim only. This test database has no Storage API or bytes.
\set ON_ERROR_STOP on
begin;
do $$
begin
    if current_database() !~ '^jobtrail_test_[a-z0-9_]+$'
        or coalesce(inet_server_addr() not in ('127.0.0.1'::inet, '::1'::inet), true)
        or to_regnamespace('storage') is not null then
        raise exception 'Use a disposable local test database without a Storage schema';
    end if;
end
$$;

create schema storage;
create table storage.buckets (
    id text primary key, name text not null unique, public boolean not null,
    file_size_limit bigint, allowed_mime_types text[]
);
create table storage.objects (
    id uuid primary key default gen_random_uuid(),
    bucket_id text not null references storage.buckets(id),
    name text not null,
    version text not null default gen_random_uuid()::text,
    unique (bucket_id, name)
);
alter table storage.objects enable row level security;
grant usage on schema storage to anon, authenticated, service_role;
grant select, insert, update, delete on storage.objects to anon, authenticated, service_role;

-- Deliberately broad existing policies verify the new restrictive boundaries.
create policy existing_broad_select on storage.objects for select to anon, authenticated using (true);
create policy existing_broad_insert on storage.objects for insert to anon, authenticated with check (true);
create policy existing_broad_update on storage.objects for update to anon, authenticated
    using (true) with check (true);
create policy existing_broad_delete on storage.objects for delete to anon, authenticated using (true);
commit;
