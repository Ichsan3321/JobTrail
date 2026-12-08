\set ON_ERROR_STOP on
begin;
create function pg_temp.check_result(result boolean, description text) returns void
language plpgsql as $$
begin
    if result is distinct from true then raise exception 'Failed: %', description; end if;
end
$$;

create function pg_temp.expect_error(command text, state text) returns void
language plpgsql as $$
begin
    begin
        execute command;
    exception when others then
        if sqlstate = state then return; end if;
        raise;
    end;
    raise exception 'Expected SQLSTATE %: %', state, command;
end
$$;

create function pg_temp.reserve(op uuid, doc uuid, rev integer, title text default 'Fixture')
returns jsonb language sql as $$
    select public.jobtrail_pdf_reserve(op, doc, rev, title, 'cv_resume',
        'example.pdf', '1', '', repeat('a', 64), 99)
$$;
create function pg_temp.stage(op uuid) returns void language sql as $$
    insert into storage.objects (bucket_id, name)
    select 'jobtrail-private-pdf', jobtrail_private.pdf_key(generation)
    from jobtrail_private.pdf_operations where operation_id = op
$$;
create function pg_temp.attest(op uuid, rejected boolean default false) returns void language sql as $$
    select public.jobtrail_pdf_attest(o.owner_id, op, s.id, s.version,
        99, repeat('a', 64), 1, rejected)
    from jobtrail_private.pdf_operations o join storage.objects s
        on s.bucket_id = 'jobtrail-private-pdf' and s.name = jobtrail_private.pdf_key(o.generation)
    where o.operation_id = op
$$;

\set owner '81000000-0000-4000-8000-000000000001'
\set other '81000000-0000-4000-8000-000000000002'
\set doc '82000000-0000-4000-8000-000000000001'
\set app '83000000-0000-4000-8000-000000000001'
\set initial '84000000-0000-4000-8000-000000000001'
\set rejected '84000000-0000-4000-8000-000000000002'
\set replacement '84000000-0000-4000-8000-000000000003'
\set stale '84000000-0000-4000-8000-000000000004'
\set swapped '84000000-0000-4000-8000-000000000005'
\set interrupted '84000000-0000-4000-8000-000000000006'
\set in_flight '84000000-0000-4000-8000-000000000007'
\set new_doc '82000000-0000-4000-8000-000000000002'
\set create_op '84000000-0000-4000-8000-000000000008'
\set aba_op '84000000-0000-4000-8000-000000000009'

select pg_temp.check_result(
    (select count(*) = 9 and bool_and(prosecdef and pg_get_userbyid(proowner) = 'jobtrail_pdf_worker'
        and proconfig = array['search_path=""'])
     from pg_proc where pronamespace = 'public'::regnamespace and left(proname, 13) = 'jobtrail_pdf_')
    and (select not (rolsuper or rolbypassrls or rolcanlogin or rolinherit) from pg_roles
        where rolname = 'jobtrail_pdf_worker')
    and not pg_has_role('authenticated', 'jobtrail_pdf_worker', 'MEMBER')
    and not has_schema_privilege('jobtrail_pdf_worker', 'public', 'CREATE')
    and not has_schema_privilege('jobtrail_pdf_worker', 'auth', 'USAGE')
    and not has_table_privilege('jobtrail_pdf_worker', 'public.documents', 'UPDATE, INSERT, DELETE')
    and not has_table_privilege('jobtrail_pdf_worker', 'storage.objects', 'UPDATE, INSERT, DELETE'),
    'PDF definer role has only bounded privileges');
insert into auth.users values (:'owner'), (:'other');
select pg_temp.check_result(exists (select from storage.buckets where id = 'jobtrail-private-pdf'
    and not public and file_size_limit = 10000000 and allowed_mime_types = array['application/pdf']),
    'private bucket with matching byte and MIME limits');

set local role authenticated;
select set_config('request.jwt.claim.sub', :'owner', true);
select public.jobtrail_save_document(:'doc', true, 'Legacy', 'cv_resume', 'legacy.pdf', '1');
select pg_temp.check_result(public.jobtrail_pdf_current(:'doc') is null, 'legacy no binary');
select pg_temp.reserve(:'initial', :'doc', 1);
select pg_temp.reserve(:'initial', :'doc', 1);
select pg_temp.check_result(public.jobtrail_pdf_upload_owner(:'initial') = :'owner',
    'JWT owner may authorize the mediated transfer');
select pg_temp.expect_error(format('select pg_temp.reserve(%L,%L,1,%L)',
    :'initial', :'doc', 'Conflicting title'), 'JT004');
select pg_temp.expect_error(format(
    'select public.jobtrail_pdf_attest(%L,%L,null,null,99,null,1,false)', :'owner', :'initial'), '42501');
select pg_temp.expect_error(
    'insert into storage.objects(bucket_id,name) values (''jobtrail-private-pdf'',''forged.pdf'')', '42501');
select pg_temp.check_result(public.jobtrail_pdf_operation(:'initial')->>'state' = 'pending_upload',
    'interrupted upload has no confirmed failure or committed result');
select pg_temp.check_result(public.jobtrail_pdf_finalize(:'initial')->>'state' = 'awaiting_validation',
    'unvalidated finalization cannot write');

reset role;
select pg_temp.stage(:'initial');
select generation as old_generation from jobtrail_private.pdf_operations where operation_id = :'initial' \gset
select id as object_id, version as object_version from storage.objects
where name = :'old_generation' || '.pdf' \gset
set local role service_role;
select pg_temp.check_result(public.jobtrail_pdf_candidate(:'other', :'initial') is null,
    'service lookup cannot retarget a reservation to another owner');
select pg_temp.expect_error(format(
    'select public.jobtrail_pdf_attest(%L,%L,gen_random_uuid(),%L,99,repeat(''a'',64),1,false)',
    :'owner', :'initial', :'object_version'), 'JT001');
select pg_temp.expect_error(format(
    'select public.jobtrail_pdf_attest(%L,%L,%L,%L,99,repeat(''b'',64),1,false)',
    :'owner', :'initial', :'object_id', :'object_version'), '22023');

reset role;
set local role authenticated;
select pg_temp.check_result(public.jobtrail_pdf_operation(:'initial')->>'state' = 'uploaded', 'upload discovered');
select pg_temp.check_result((select count(*) from storage.objects where bucket_id = 'jobtrail-private-pdf') = 0,
    'owner cannot fetch staging through committed Storage path');
select pg_temp.expect_error(format(
    'insert into storage.objects (bucket_id,name) values (''jobtrail-private-pdf'', %L)',
    :'old_generation' || '.pdf'), '42501');
select set_config('request.jwt.claim.sub', :'other', true);
select pg_temp.check_result(public.jobtrail_pdf_operation(:'initial') is null, 'owner-scoped receipts');
select pg_temp.check_result(public.jobtrail_pdf_upload_owner(:'initial') is null, 'cross-owner transfer denied');
select pg_temp.expect_error(format('select public.jobtrail_pdf_finalize(%L)', :'initial'), 'JT001');
select pg_temp.expect_error(format('select pg_temp.reserve(%L,%L,1)', :'replacement', :'doc'), 'JT001');
select pg_temp.expect_error(format('select public.jobtrail_delete_document(%L,1)', :'doc'), 'JT001');
reset role;

select pg_temp.attest(:'initial');
set local role authenticated;
select set_config('request.jwt.claim.sub', :'owner', true);
select pg_temp.check_result(public.jobtrail_pdf_operation(:'initial')->>'state' = 'validated', 'validation recorded');
select public.jobtrail_pdf_finalize(:'initial') as confirmed \gset
select pg_temp.check_result(public.jobtrail_pdf_operation(:'initial') = :'confirmed'::jsonb,
    'read-only receipt recovers a lost response');
select pg_temp.check_result(public.jobtrail_pdf_finalize(:'initial') = :'confirmed'::jsonb,
    'duplicate finalization replays result');
select pg_temp.check_result((select revision from public.documents where id = :'doc') = 2,
    'only one metadata mutation');
select pg_temp.check_result(public.jobtrail_pdf_current(:'doc')->>'generation' = :'old_generation',
    'new committed pointer');
select pg_temp.check_result((select count(*) from storage.objects where bucket_id = 'jobtrail-private-pdf') = 0,
    'owner reads through the authorized worker, without raw object listing or signed URLs');
with edited as (update storage.objects set version = 'forged' where id = :'object_id' returning 1)
select pg_temp.check_result(not exists (select from edited), 'owner cannot overwrite');
with removed as (delete from storage.objects where id = :'object_id' returning 1)
select pg_temp.check_result(not exists (select from removed), 'owner cannot delete physical bytes');
select set_config('request.jwt.claim.sub', :'other', true);
select pg_temp.check_result(public.jobtrail_pdf_current(:'doc') is null, 'wrong owner cannot resolve pointer');
select pg_temp.check_result((select count(*) from storage.objects where bucket_id = 'jobtrail-private-pdf') = 0,
    'wrong owner cannot read bytes');
reset role;
set local role anon;
select set_config('request.jwt.claim.sub', '', true);
select pg_temp.check_result((select count(*) from storage.objects where bucket_id = 'jobtrail-private-pdf') = 0,
    'anonymous read denied despite broad policy');
select pg_temp.expect_error(format('select public.jobtrail_pdf_operation(%L)', :'initial'), '42501');
reset role;

set local role authenticated;
select set_config('request.jwt.claim.sub', :'owner', true);
select public.jobtrail_create_application(:'app','Fixture','Engineer','Website','2025-06-15',
    'applied','Surabaya','hybrid', p_document_ids => array[:'doc'::uuid]);
select pg_temp.expect_error(format('select public.jobtrail_delete_document(%L,2)', :'doc'), 'JT005');
select pg_temp.reserve(:'rejected', :'doc', 2);
select pg_temp.reserve(:'replacement', :'doc', 2);
select pg_temp.reserve(:'stale', :'doc', 2);
select pg_temp.reserve(:'swapped', :'doc', 2);
select pg_temp.reserve(:'interrupted', :'doc', 2);
select pg_temp.reserve(:'in_flight', :'doc', 2);
reset role;

select pg_temp.stage(:'rejected');
select pg_temp.stage(:'replacement');
select pg_temp.stage(:'stale');
select pg_temp.stage(:'swapped');
select pg_temp.stage(:'in_flight');
select pg_temp.attest(:'rejected', true);
select pg_temp.attest(:'replacement');
select pg_temp.attest(:'stale');
select pg_temp.attest(:'swapped');
select generation as swapped_generation from jobtrail_private.pdf_operations
where operation_id = :'swapped' \gset
-- Simulate a privileged Storage version change. Ordinary app roles cannot do this.
update storage.objects set version = gen_random_uuid()::text where name = :'swapped_generation' || '.pdf';

set local role authenticated;
select pg_temp.check_result(public.jobtrail_pdf_finalize(:'rejected')->>'code' = 'invalid_pdf',
    'rejected validation is durable failure');
select pg_temp.check_result(public.jobtrail_pdf_finalize(:'swapped')->>'code' = 'candidate_changed',
    'version substitution cannot publish');
select pg_temp.check_result(public.jobtrail_pdf_current(:'doc')->>'generation' = :'old_generation',
    'old PDF readable after replacement rejection');
select pg_temp.check_result(public.jobtrail_pdf_finalize(:'replacement')->>'state' = 'committed',
    'replacement succeeds with matching revision');
select pg_temp.check_result(public.jobtrail_pdf_finalize(:'stale')->>'code' = 'JT002',
    'stale replacement fails with durable receipt');
select pg_temp.check_result((select revision from public.documents where id = :'doc') = 3, 'winning revision');
select pg_temp.check_result((select count(*) from public.application_documents where document_id = :'doc') = 1,
    'link intact after replacement');
select pg_temp.check_result((select count(*) from storage.objects where id = :'object_id') = 0,
    'retired generation no longer served to the owner');
reset role;

update jobtrail_private.pdf_operations set cleanup_after = clock_timestamp() - interval '1 minute'
where operation_id = :'initial';
update jobtrail_private.pdf_operations set expires_at = clock_timestamp() - interval '25 hours'
where operation_id = :'interrupted';
select generation as expired_generation from jobtrail_private.pdf_operations
where operation_id = :'interrupted' \gset
set local role service_role;
select pg_temp.check_result((select array_agg(generation order by generation)
    from public.jobtrail_pdf_claim_cleanup()) =
    (select array_agg(g order by g) from unnest(array[:'old_generation'::uuid, :'expired_generation'::uuid]) g),
    'only expired and retired generations are leased');
select pg_temp.check_result(not public.jobtrail_pdf_finish_cleanup(:'old_generation'),
    'cleanup cannot acknowledge bytes still registered');
select pg_temp.check_result((select count(*) from public.jobtrail_pdf_claim_cleanup()) = 0, 'lease prevents immediate retry');
select pg_temp.check_result(public.jobtrail_pdf_finish_cleanup(:'expired_generation'), 'missing expired object is idempotent');
reset role;
update jobtrail_private.pdf_operations set next_cleanup_at = clock_timestamp() - interval '1 minute'
where generation in (:'old_generation', :'expired_generation');
select pg_temp.stage(:'interrupted'); -- Late object row after the first cleanup check.
set local role service_role;
select pg_temp.check_result((select count(*) from public.jobtrail_pdf_claim_cleanup()) = 2,
    'failed delete and late object are both retried');
delete from storage.objects where name in (:'old_generation' || '.pdf', :'expired_generation' || '.pdf');
select pg_temp.check_result(public.jobtrail_pdf_finish_cleanup(:'old_generation'), 'erase retired object');
select pg_temp.check_result(public.jobtrail_pdf_finish_cleanup(:'expired_generation'), 'erase late object');
select pg_temp.check_result(public.jobtrail_pdf_finish_cleanup(:'expired_generation'), 'replayed cleanup acknowledgement');
reset role;
set local role authenticated;
select pg_temp.check_result(public.jobtrail_pdf_operation(:'interrupted')->>'code' = 'expired',
    'abandoned upload cannot be resurrected');
select pg_temp.check_result(public.jobtrail_pdf_current(:'doc') is not null, 'active replacement never cleaned');
select pg_temp.expect_error(format('select public.jobtrail_delete_document(%L,3)', :'doc'), 'JT005');
reset role;

-- Legacy deletion must retire a binary when it succeeds, without clearing the receipt.
delete from public.application_documents where document_id = :'doc';
set local role authenticated;
select public.jobtrail_delete_document(:'doc', 3);
select pg_temp.check_result(public.jobtrail_pdf_current(:'doc') is null, 'legacy delete invalidates pointer');
select pg_temp.check_result(public.jobtrail_pdf_operation(:'replacement')->>'state' = 'committed',
    'receipt remains historical after delete');
reset role;
select pg_temp.check_result(exists (select from jobtrail_private.pdf_operations
    where operation_id = :'replacement' and cleanup_after is not null), 'legacy delete queues retirement');

set local role authenticated;
select pg_temp.reserve(:'create_op', :'new_doc', null);
reset role;
select pg_temp.stage(:'create_op');
select pg_temp.attest(:'create_op');
set local role authenticated;
select pg_temp.check_result(public.jobtrail_pdf_finalize(:'create_op')->>'revision' = '1',
    'initial binary create commits metadata and current pointer');
select pg_temp.reserve(:'aba_op', :'new_doc', 1);
select public.jobtrail_delete_document(:'new_doc', 1);
select public.jobtrail_save_document(:'new_doc', true, 'Fixture', 'cv_resume', 'example.pdf', '1');
reset role;
select pg_temp.stage(:'aba_op');
select pg_temp.attest(:'aba_op');
set local role authenticated;
select pg_temp.check_result(public.jobtrail_pdf_finalize(:'aba_op')->>'code' = 'JT001',
    'old intent cannot attach to a different document incarnation at the same revision');
select pg_temp.check_result(public.jobtrail_pdf_current(:'new_doc') is null,
    'recreated metadata remains PDF-free');
reset role;
\echo JobTrail document storage contract assertions passed
rollback;
