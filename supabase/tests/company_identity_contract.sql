\set ON_ERROR_STOP on
begin;
create function pg_temp.check_result(actual boolean, label text) returns void
language plpgsql as $$
begin
    if actual is distinct from true then raise exception 'Failed: %', label; end if;
end
$$;

create function pg_temp.expect_error(command text, expected_state text) returns void
language plpgsql as $$
begin
    begin execute command;
    exception when others then
        if sqlstate = expected_state then return; end if;
        raise;
    end;
    raise exception 'Expected SQLSTATE %: %', expected_state, command;
end
$$;

create function pg_temp.create_company_app(app uuid, lei text) returns jsonb
language sql as $$
    select public.jobtrail_create_application_company(app, 'PT Bank Central Asia Tbk.', lei,
        'Engineer', 'Website', '2025-06-15', 'applied', 'Surabaya', 'hybrid', null, '', '{}')
$$;

create function pg_temp.update_company_app(app uuid, revision integer, lei text) returns jsonb
language sql as $$
    select public.jobtrail_update_application_company(app, revision, 'PT Bank Central Asia Tbk.', lei,
        'Engineer', 'Lainnya', '2025-06-15', 'applied', 'Surabaya', 'hybrid', null, '', '{}')
$$;

\set owner '86000000-0000-4000-8000-000000000001'
\set other '86000000-0000-4000-8000-000000000002'
\set app '87000000-0000-4000-8000-000000000001'
\set legacy '87000000-0000-4000-8000-000000000002'
\set lei '254900BR956G2OHVOM21'

insert into auth.users (id) values (:'owner'), (:'other');
select pg_temp.check_result(
    (select count(*) = 2 and bool_and(prosecdef and pg_get_userbyid(proowner) = 'jobtrail_mutator'
        and proconfig = array['search_path=""'])
    from pg_proc where pronamespace = 'public'::regnamespace and proname in
        ('jobtrail_create_application_company','jobtrail_update_application_company')),
    'company RPCs use the released restricted mutator role');

set local role anon;
select pg_temp.expect_error(format('select pg_temp.create_company_app(%L,%L)', :'app', :'lei'), '42501');
reset role;

set local role authenticated;
select set_config('request.jwt.claim.sub', :'owner', true);
select pg_temp.expect_error(format('select pg_temp.create_company_app(%L,%L)', :'app', 'bad'), '22023');
select pg_temp.check_result(pg_temp.create_company_app(:'app', :'lei')->>'replayed' = 'false', 'select new identity');
select pg_temp.check_result(pg_temp.create_company_app(:'app', :'lei')->>'replayed' = 'true', 'same create replay');
select pg_temp.expect_error(format('select pg_temp.create_company_app(%L,null)', :'app'), 'JT004');
select pg_temp.check_result((public.jobtrail_load_snapshot()->>'company_identity_version')::integer = 1
    and (public.jobtrail_load_snapshot()#>>'{applications,0,company_lei}') = :'lei',
    'advertised identity is present in owner snapshot');

select pg_temp.update_company_app(:'app', 1, :'lei');
select pg_temp.check_result((select company_lei from public.applications where id = :'app') = :'lei',
    'changing listing source leaves selected company identity alone');
select pg_temp.expect_error(format('select pg_temp.update_company_app(%L,1,null)', :'app'), 'JT002');

-- Released clients preserve identity with a source-only edit, and clear stale
-- identity on a non-directory rename. Stable reads are still name compatible.
select public.jobtrail_update_application(:'app', 2, 'PT Bank Central Asia Tbk.',
    'Engineer','Website','2025-06-15','applied','Surabaya','hybrid',null,'','{}');
select pg_temp.check_result((select company_lei from public.applications where id = :'app') = :'lei',
    'legacy source edit preserves identity');
select public.jobtrail_update_application(:'app', 3, 'Manual name',
    'Engineer','Website','2025-06-15','applied','Surabaya','hybrid',null,'','{}');
select pg_temp.check_result((select company_lei from public.applications where id = :'app') is null,
    'legacy manual rename clears stale identity');
select pg_temp.check_result(pg_temp.create_company_app(:'app', :'lei')->>'replayed' = 'true'
    and (select company_lei from public.applications where id = :'app') is null,
    'replay does not restore the old identity after edit');

select pg_temp.update_company_app(:'app', 4, :'lei');
select pg_temp.update_company_app(:'app', 5, null);
select pg_temp.check_result((select company_lei from public.applications where id = :'app') is null,
    'explicit manual save can clear selected identity without changing name');

select public.jobtrail_create_application(:'legacy', 'Manual legacy', 'Engineer',
    'Website', '2025-06-15', 'applied', 'Surabaya', 'hybrid');
select pg_temp.check_result((select company_lei from public.applications where id = :'legacy') is null,
    'legacy create continues without metadata');
select set_config('request.jwt.claim.sub', :'other', true);
select pg_temp.check_result(jsonb_array_length(public.jobtrail_load_snapshot()->'applications') = 0,
    'cross-account company-bearing application remains hidden');
select pg_temp.expect_error(format('select pg_temp.update_company_app(%L,6,%L)', :'app', :'lei'), 'JT001');
reset role;

\echo JobTrail company identity contract assertions passed
rollback;
