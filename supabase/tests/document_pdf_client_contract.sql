\set ON_ERROR_STOP on
begin;

create function pg_temp.test_pdf_client(p_boolean boolean, p_message text) returns void
language plpgsql as $$
begin
    if p_boolean is distinct from true then
        raise exception '%', p_message;
    end if;
end;
$$;

\set owner '71000000-0000-4000-8000-000000000001'
\set other '71000000-0000-4000-8000-000000000002'
\set document_id '73000000-0000-4000-8000-000000000001'
\set operation_id '78100000-0000-4000-8000-000000000001'

select pg_temp.test_pdf_client(
    not has_function_privilege('anon', 'public.jobtrail_pdf_snapshot()', 'EXECUTE')
    and not has_function_privilege('service_role', 'public.jobtrail_pdf_snapshot()', 'EXECUTE')
    and not has_function_privilege('anon', 'public.jobtrail_pdf_catalog()', 'EXECUTE'),
    'snapshot and catalog must be user-only');

set local role authenticated;
select set_config('request.jwt.claim.sub', :'other', true);
select pg_temp.test_pdf_client(
    public.jobtrail_pdf_snapshot()->'pdf_files' = '[]'::jsonb,
    'another account cannot see the owner pointer, and its legacy metadata is valid');

select set_config('request.jwt.claim.sub', :'owner', true);
select pg_temp.test_pdf_client(
    public.jobtrail_pdf_snapshot()->'pdf_files'->0->>'document_id' = :'document_id'
    and public.jobtrail_pdf_snapshot()->'pdf_files'->0->>'revision' =
        public.jobtrail_pdf_snapshot()->'documents'->0->>'revision',
    'initial catalog is paired with current owner metadata');

select public.jobtrail_pdf_reserve(:'operation_id', :'document_id', 3, 'Attached',
    'cv_resume', 'cv.pdf', '4', '', repeat('d', 64), 99);

reset role;
insert into storage.objects (bucket_id, name)
select 'jobtrail-private-pdf', generation::text || '.pdf'
from jobtrail_private.pdf_operations where operation_id = :'operation_id';

select public.jobtrail_pdf_attest(:'owner', :'operation_id', s.id, s.version,
    99, repeat('d', 64), 1, false)
from storage.objects s join jobtrail_private.pdf_operations o
    on s.name = o.generation::text || '.pdf'
where o.operation_id = :'operation_id';

set local role authenticated;
select pg_temp.test_pdf_client(
    public.jobtrail_pdf_snapshot()->'pdf_files'->0->>'sha256' <> repeat('d', 64),
    'staged candidate is excluded until finalization');
select public.jobtrail_pdf_finalize(:'operation_id') as receipt \gset
select pg_temp.test_pdf_client(
    (:'receipt'::jsonb->>'updated_at')::timestamptz = (
        select updated_at from public.documents where id = :'document_id')
    and public.jobtrail_pdf_operation(:'operation_id') = :'receipt'::jsonb
    and public.jobtrail_pdf_finalize(:'operation_id') = :'receipt'::jsonb,
    'same authoritative mutation timestamp on first commit and read-only replay');
select pg_temp.test_pdf_client(
    public.jobtrail_pdf_snapshot()->'pdf_files'->0->>'generation' = :'receipt'::jsonb->>'generation'
    and public.jobtrail_pdf_snapshot()->'pdf_files'->0->>'sha256' = repeat('d', 64)
    and public.jobtrail_pdf_snapshot()->'pdf_files'->0->>'revision' = '4',
    'replacement publishes only the current generation and matching revision');
reset role;
rollback;
\echo JobTrail PDF client snapshot and receipt assertions passed
