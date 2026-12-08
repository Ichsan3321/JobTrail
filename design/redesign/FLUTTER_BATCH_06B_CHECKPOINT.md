# Flutter Batch 06B · Isolated private PDF verification

**Hosted status BLOCKED.** The owner approved creation and bounded verification of one Free-tier project named `jobtrail-v2-storage-qa`. The project has not been created. Its organization and authenticated provisioning session are pending, so there is no assigned project reference. No sandbox or production Supabase request was made. The production reference `ehzdmsdhdlqmicmwbnwh` is explicitly refused by the verification worker.

## Authorization envelope

- One newly provisioned Free-tier sandbox in the owner-designated organization. Verify its exact assigned reference and name against the official project registry before obtaining scoped credentials or applying migrations. Stop if creation requires a paid plan, project deletion, or any production change.
- Apply checked-in migrations in ascending order. The 06A storage migration follows the three released migrations. Apply any subsequent candidate migrations only when their scope is approved for that same sandbox.
- Create two synthetic users, run anonymous and authenticated claims, transfer only synthetic local PDF fixtures, and clean only those users, named fixture records and generated fixture objects. Do not delete the project.
- Worker runs in isolated Linux behind an HTTPS reverse proxy. Artifact staging and worker provisioning require the designated sandbox. No real customer data or live application route is required.

## Local preparation

`supabase/workers/private_pdf/server.py` is a loopback-only worker upstream. It accepts `POST /v1/documents/pdf/candidate?operation=<uuid>` (raw PDF, 10,000,000 bytes inclusive) and `GET /v1/documents/<uuid>/pdf`. Upload request identity comes from the caller JWT and reserved operation. A 204 means staged bytes were validated. Finalization still requires the owner-scoped RPC. A 422 may require reading the operation to distinguish rejected stored bytes from pre-transfer rejection. Timeout and 503 always require read-only reconciliation before another write. Responses use private no-store caching, nosniff and a generic attachment name. A single configured HTTPS Web origin is allowed. Anonymous requests and unknown route shapes cannot reach object lookup. The upstream caps concurrent connections at two and upload read time at 20 seconds. The HTTPS proxy must additionally enforce connection, header, body and rate limits and avoid recording Authorization, object paths or query parameters.

For Linux, install the hash-locked parser into `/opt/jobtrail-parser`, with a system Python under `/usr` and `/usr/bin/bwrap` available to a non-root worker. Keep this interpreter tree dedicated to the parser and free of service material. A Bubblewrap command isolates user and network namespaces, mounts only the runtime and parser read-only, clears inherited credentials, and runs with CPU/address-space and wall-clock caps. Run `python -B supabase/workers/private_pdf/server.py check-parser --fixture tool/fixtures/pdf/cv-nara.pdf` on the intended host before enabling ingress. If unprivileged namespaces or resource limits fail, stop there and provision an isolated Linux runtime that supports them. Do not fall back to an unconfined parser. The Linux confinement command and real object transfer remain unverified on this Windows host.

The worker requires `JOBTRAIL_WORKER_APPROVED_PROJECT_REF`, `JOBTRAIL_WORKER_SUPABASE_ORIGIN`, `JOBTRAIL_WORKER_SERVICE_ROLE_JWT`, `JOBTRAIL_WORKER_PUBLIC_API_KEY` and optionally `JOBTRAIL_WORKER_WEB_ORIGIN`. Use environment configuration, never paste secrets into chat or store them in Git. Run `python -B supabase/workers/private_pdf/server.py serve` behind the proxy. Schedule `python -B supabase/workers/private_pdf/server.py cleanup` only under the service principal. Keep the leased 24-hour grace window. If rollback is needed, disable new writes and ingress, preserve current generations and receipts, and retain controlled reads and reconciliation.

## Verification matrix

| Requirement | Local evidence | Hosted sandbox |
| --- | --- | --- |
| Exact project, free quota, migrations, roles and private bucket | Disposable PostgreSQL and Storage schema shim in [06A](FLUTTER_BATCH_06A_CHECKPOINT.md). Production-reference guard tested in HTTP suite. | BLOCKED |
| Owner, wrong owner, anonymous, direct Storage restrictions | SQL RLS checks; loopback HTTP verifies missing-token rejection and distinguishes user denial from service failure with mocked transport. | BLOCKED |
| Genuine bytes, malformed/encrypted/pageless input and exact caps | Twelve parser and worker tests passed. Two genuine Batch 05 specimens and padded size boundary tested. | BLOCKED |
| Finalization, rollback, revision race, lost receipt and idempotent replay | PostgreSQL real two-session replacement race and SQL receipts covered in 06A; real Storage behavior remains open. | BLOCKED |
| Cleanup lease, retry, late or missing objects and protected active generations | SQL shim and simulated worker transport, including Storage 404 requiring catalog confirmation. | BLOCKED |
| Proxy boundaries, parser filesystem/network confinement, timeout and secret safety | Five real loopback HTTP tests with fake worker passed. Windows local timeout contract exercised. | BLOCKED |
| Production acceptance | No production requests, migrations or resources. | NOT RUN |

Commands run on Windows with the isolated Python environment and pinned wheel: `python -B supabase/tests/test_private_pdf_worker.py` (12 passed), `python -B supabase/tests/test_private_pdf_server.py` (5 passed). The latter starts a short-lived random-port loopback server with mocked Storage.

**Exact resume point:** identify the approved nonproduction organization through an authorized, authenticated Supabase session, create the named Free-tier sandbox, record the assigned project reference, and verify it is isolated. Confirm the migration role and Linux parser confinement before applying migrations or uploading fixtures. Continue independent Flutter and directory work while this external gate remains open.
