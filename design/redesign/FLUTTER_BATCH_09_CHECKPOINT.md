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



## Batch 09B · Authorized hosted target and localhost handoff

**Status BLOCKED at synthetic sign-in and authenticated RPC verification.** The recovered branch is now clean at entry on `recovery/flutter-v2-baseline`, HEAD `ba72ac5d94d2bb77a6bf274eaebe9178f3ba8e10`, which includes Batch 08/09. The owner authorized application-level testing of synthetic accounts and their own records on the existing project, including the production-backed project. Configuration discovery found only the project `ehzdmsdhdlqmicmwbnwh`. The existing root defines file targets its HTTPS origin, contains a publishable key, and configures `http://localhost:3000`. No service-role credentials were used.

The target's public Auth settings returned HTTP 200 and reported email authentication enabled and signup not disabled. This confirms reachability and basic Auth configuration. Actual project RPC availability and the entity-revision marker still require an authenticated synthetic session. Historical QA account labels were documented, but no credentials for an approved synthetic account were available to the agent. No account records were read and no external writes, cleanup, or backend changes occurred. Disposable PostgreSQL suites were not repeated.

### Localhost launch

Run from the recovered worktree. The connected Flutter server was launched and `GET http://localhost:3000/` returned HTTP 200 with the Flutter bootstrap. Hosted PDF is explicitly disabled.

```powershell
& C:/Android/flutter/bin/flutter.bat --suppress-analytics run -d web-server --no-pub --web-hostname=localhost --web-port=3000 --dart-define-from-file=C:/JobTrail/.env.jobtrail.json --dart-define=JOBTRAIL_ENABLE_CONNECTED_AGENDA_ACTIONS=true --dart-define=JOBTRAIL_EXPERIMENTAL_CLOUD_PDF=false
```

| Check | Hosted result |
| --- | --- |
| Public Auth configuration and localhost response | PASS |
| Synthetic login/logout, revision marker and account isolation | BLOCKED |
| Application CRUD, recruitment status and history | BLOCKED |
| Connected agenda CRUD with the supported flag | BLOCKED |
| Document metadata CRUD, links and deletion guard | BLOCKED |
| Directory selection and manual entry | BLOCKED |
| Home and Statistics, refresh and re-login | BLOCKED |
| Targeted cleanup | No fixtures created |

### Manual resume procedure

1. Open `http://localhost:3000/` in Chrome. Use approved synthetic account A. If existing QA logins are unavailable, register two synthetic accounts with email addresses or aliases you control using the app, and complete existing confirmation if required. Do not use a real user account. Keep credentials out of chat.
2. Before any fixture writes, verify the authenticated `jobtrail_load_snapshot` request succeeds and returns `entity_revision_version: 1`. Report only status and marker presence. Do not share headers, tokens or account data. If the RPC fails or the marker is absent, stop before writes and record the sanitized error or missing marker.
3. In A, create two recognizable synthetic applications using Directory selection and manual input. Add a synthetic document metadata record, link it in application Edit, and verify linked deletion is refused. Change recruitment status and verify one new history event. Create and edit one agenda. Check Home and Statistics against the test records.
4. Refresh, sign out, and sign in to A again. Check the same records, latest status and history, agenda revision and document link. Sign in to approved account B and confirm the A fixture identifiers are absent.
5. Return to A. Unlink and delete the test document, delete the test agenda and applications, then refresh to confirm cleanup of those exact fixtures. Record observed outcomes and sanitized IDs or labels. Leave all other records and configuration untouched.

No Batch 09B application changes. Suggested commit `docs(qa): record hosted Supabase preflight and manual verification gate`.



## Batch 09B · Connected Flutter verification, 8 December 2026

**Core academic database integration PASS for the authorized synthetic account.** Browser CRUD was verified on the existing localhost Flutter V2 app at `ba72ac5`, using Chrome CDP connected to an isolated QA profile. The owner signed in once as `test-b@example.com`. All subsequent UI actions were automated. The connection used the authorized Supabase project `ehzdmsdhdlqmicmwbnwh`, the existing agenda-actions flag, and hosted PDF disabled. Before writes, a fresh authenticated `jobtrail_load_snapshot` returned HTTP 200 and `entity_revision_version: 1`. The optional company identity marker was absent, so the released backend persisted the selected company name as text.

| Check | Result | Evidence |
| --- | --- | --- |
| Sign-in, refresh and logout | PASS | Automated browser observed authenticated Home after the owner's one sign-in, restored the session on page reload, and returned to login after automated logout. The designated browser no longer had the QA session afterward. |
| Application CRUD | PASS | Flutter created two applications. Fresh reads showed both at revision 1. Editing the Directory fixture changed the position and moved it to revision 3 after a separate status change. Both applications were deleted through Flutter and confirmed absent by exact ID. |
| Recruitment status and history | PASS | Flutter changed the Directory fixture from Applied to Interview. Fresh snapshot showed the two ordered events and Detail rendered both after reload. |
| Agenda CRUD | PASS | Flutter created an interview for 9 December at 09.00 WIB, changed the location at revision 2, and deleted the agenda without deleting the application. Fresh authenticated reads confirmed each state. |
| Document metadata CRUD | PASS | Flutter created the metadata, edited and read back the note at revision 3, and deleted the metadata after unlinking. No file was uploaded. |
| Link and unlink | PASS | Flutter Add/Edit linked the test document at application revision 3 and unlinked it at revision 4. Fresh snapshots confirmed both states. |
| Linked-document deletion guard | PASS via authenticated RPC | `jobtrail_delete_document` returned HTTP 400 / `JT005` for the exact linked fixture. Flutter still showed the link until the explicit unlink. This guard rejection is RPC evidence. |
| Directory and manual entry | PASS | Flutter selected PT Bank Central Asia Tbk. from the Directory and separately submitted `PT QA09B AUT 8C41` manually. Both appeared in fresh snapshots. |
| Home and Statistics | PASS | Browser and authenticated snapshot agreed on 21 total, 6 Interview and 2 Offering with the fixtures. Home and Statistics showed 2/8 for the current week. After cleanup the snapshot and Home returned to 19, 5 and 2. |
| Fresh password re-login in this run | BLOCKED for independent replay | The owner reports re-login succeeded in their earlier manual run. This execution independently verified refresh and session restoration, followed by confirmed logout. |
| Two-account isolation | BLOCKED | No second approved synthetic session was available. Local SQL ownership tests remain historical separate evidence. |

### Evidence and cleanup

| Fixture | Exact ID |
| --- | --- |
| Manual application | `8a79a594-04d6-4800-a0c8-f1efd5ab075c` |
| Directory application | `93680c9d-146f-4718-b566-f827575c3d0e` |
| Agenda | `40e69ba5-337d-45f0-b00d-f0df45f488f0` |
| Document metadata | `01d835cf-7615-420e-a94a-c1ceede58cf2` |

After the four Flutter deletes, a final authenticated snapshot returned zero matching applications, agendas, documents, status events and links by exact fixture IDs. The document count returned to seven. The owner previously reported creating and confirming `PT QA JobTrail 09B`, as well as updating it and checking history and re-login. No earlier screenshot of that run was available for independent review in this turn. Its exact company name was absent from fresh authenticated snapshots at the start and end of this run. No similarly named or pre-existing record was deleted.

Local screenshots in the ignored `.dart_tool` directory document the independent run: [Detail with history, agenda and link after reload](../../.dart_tool/batch09b-unlink-detail.png), [Statistics matching the snapshot](../../.dart_tool/batch09b-stats.png), and [signed-out screen](../../.dart_tool/batch09b-signed-out.png). Fresh RPC checks used the same synthetic browser session, returned only fixture fields or aggregates, and did not display session credentials.

No application code changes or analyzer rerun. No migrations, backend configuration changes, push, merge, deployment, or hosted PDF work. Suggested commit `docs(qa): record verified Flutter Supabase CRUD and cleanup`. Batch 10 was not started.

