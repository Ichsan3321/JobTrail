# Batch 09 · Database persistence

**End-to-end status BLOCKED. Released SQL contracts PASS in disposable local PostgreSQL.**

## Target and authorization

- Recovered workspace `C:/JobTrail/.build/flutter-v2-recovered-20261207-190510-299491`, branch `recovery/flutter-v2-baseline`, HEAD `0b39bb994addcbb84f83482a766621934342dfdc`. The Batch 08 changes were already present and remain uncommitted. [Batch 08 checkpoint](FLUTTER_BATCH_08_CHECKPOINT.md)
- The workspace has only `.env.jobtrail.example` and the checked-in Supabase CLI template. No configured project link, Supabase CLI, or Supabase-related environment variables were found. No existing nonproduction project and synthetic accounts were identified or authorized. The historical permission for a new project does not identify an existing test target and Batch 09 prohibits provisioning.
- Docker Desktop's local Linux engine pipe was absent. No listener was reported on the configured API, database, or Studio ports. No stack was started. The installed PostgreSQL 18 binary was available for a temporary loopback cluster.
- Local tests applied only the three released migrations, ending at `20261126000100`. The Auth shim sets request claims for synthetic users. It does not test GoTrue, PostgREST, Flutter sign-in, or hosted deployment. No external database requests, hosted migrations, PDF worker operations, or production actions occurred.

## Verification matrix

| Flow | Released SQL on local PostgreSQL | Flutter with authorized Supabase |
| --- | --- | --- |
| Authentication and account isolation | PASS for owner-scoped snapshot, row access and negative claims checks using injected roles and subjects | BLOCKED for real sign-in, sign-out and account switch |
| Application CRUD | PASS for create, snapshot read, update, stale revision and delete | BLOCKED |
| Recruitment status and history | PASS for status writes, ordered history, no-op deduplication and stale writes | BLOCKED |
| Agenda CRUD | PASS for create/read/edit/delete, including a competing edit | BLOCKED for connected Schedule with the existing build flag |
| Document metadata and application links | PASS for CRUD, cross-owner link denial, linked-delete guard and document preservation when removing a linked application | BLOCKED |
| Directory selection and manual company name | PASS for text field persistence at the SQL boundary. Directory selection was not exercised. | BLOCKED |
| Home and Statistics | PASS for owner-scoped WIB snapshot contents at the SQL boundary. Flutter-derived values were not exercised. | BLOCKED |
| Persistence after refresh and sign-in | PASS for committed agenda/document revisions read by a new PostgreSQL session | BLOCKED for Flutter refresh and re-login |

## Executed evidence

`python -B supabase/tests/run_entity_revision_tests.py --pg-bin "C:/Program Files/PostgreSQL/18/bin"` exited **0**. Both released contract suites passed. The transactional contract fixtures were rolled back. In the two independent-session races, the winning agenda and document each committed revision 2, the competing writer got `JT002`, and a fresh SQL session confirmed the winning revision and payload. The temporary loopback server shut down after the run. [Test harness](../../supabase/tests/run_entity_revision_tests.py) · [Database contract](../../supabase/tests/database_contract.sql) · [Entity revision contract](../../supabase/tests/entity_revision_contract.sql)

No Batch 09 application code changes. There was no runtime failure to reproduce without an authorized Supabase target. No exhaustive regression suite was run.

## Shortest path to unblock

1. Have the owner identify and explicitly authorize an **existing nonproduction Supabase project** with the released RPCs, the allowed local Chrome origin, two synthetic test accounts and fixture cleanup. Configure the project URL and publishable key in the ignored local defines file following the example. Use accounts already confirmed for testing. Keep credentials out of Git and chat.
2. Before writes, verify target identity, authenticate both accounts and confirm `jobtrail_load_snapshot` returns `entity_revision_version: 1`. The current Auth configuration requires an HTTPS `*.supabase.co` origin and a publishable key. A conventional HTTP loopback Supabase setup would require a separate local Auth configuration adjustment, so it is not the shortest route while no stack exists.
3. Run the Batch 08 Chrome command with `JOBTRAIL_ENABLE_CONNECTED_AGENDA_ACTIONS=true` and `JOBTRAIL_EXPERIMENTAL_CLOUD_PDF=false`. Execute the synthetic CRUD and linked-delete sequence, record IDs and revisions, reload and sign in again, and verify another account cannot see the same IDs. Reconcile Home and Statistics with the confirmed snapshot. Remove only authorized fixtures.

Finish this verification before additional email or visual work. Suggested Batch 09 documentation commit `docs(qa): record Batch 09 database persistence evidence`. No commit, push, merge, or deployment performed.

