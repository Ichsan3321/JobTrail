# JobTrail V2 · Engineering execution checkpoint

**Arsip checkpoint rencana sebelumnya.** Keputusan pasca-demo 7 Desember 2026 memindahkan fokus ke CRUD yang benar-benar persisten pada backend yang sudah dirilis. Lanjutkan dari [Roadmap Akademik V2](JOBTRAIL_V2_ACADEMIC_ROADMAP.md) dan [Checkpoint Batch 08](FLUTTER_BATCH_08_CHECKPOINT.md). Instruksi sandbox dan pipeline di bawah ini adalah riwayat dan tidak menentukan batch aktif.


## Baseline and authority

Worktree `C:/JobTrail/.build/flutter-v2`, branch `redesign/flutter-v2`, starting commit `6d71467a0908cf3ea02ff089178d8656288bd3dc`. Stable tag `v1.2.0` remains `d55b3e652d45e4048967beffd58c4bd514733ae5`. The starting V2 worktree contained unrelated untracked `app/`, `docs/tracing/`, `resources/` and `routes/`. These and the other checkout are outside scope. The approved [engineering handoff](../../../../design/redesign/stitch-final/JOBTRAIL_V2_ENGINEERING_HANDOFF.md), [frozen GSM](../../../../design/redesign/stitch-final/JOBTRAIL_V2_GSM.md), [prototype manifest](../../../../design/redesign/stitch-final/JOBTRAIL_V2_PROTOTYPE_MANIFEST.md) and [acceptance requirements](../../../../design/redesign/stitch-final/JOBTRAIL_V2_FLUTTER_ACCEPTANCE_MATRIX.md) are in the original checkout.

## Pipeline status

| Batch | Status | Evidence |
| --- | --- | --- |
| 01–05 | Recovered committed baseline | [Batch 05](FLUTTER_BATCH_05_CHECKPOINT.md) and earlier local checkpoints |
| 06A | Recovered committed baseline | [SQL locking and parser tests](FLUTTER_BATCH_06A_CHECKPOINT.md) |
| 06B | Hosted BLOCKED, local worker and ingress tested | [Sandbox gate and runbook](FLUTTER_BATCH_06B_CHECKPOINT.md) |
| 06C | Gated local integration in progress | Disabled pending hosted verification |
| 07A | Local directory in progress | Licensed GLEIF snapshot and optional company identity |
| 07B | Theme and Schedule parity in progress | Reviewed approved design; local implementation and tests |
| Integration, full acceptance, candidate | In progress | Individual statuses will be recorded in the runtime matrix |
| Independent comprehensive audit | NOT RUN | Separate session after candidate gating |
| Production | NOT RUN | Protected and outside scope |

The owner approved the bounded new Free-tier sandbox named `jobtrail-v2-storage-qa`. The organization name/slug and authenticated Supabase session are not available in this session. No resource has been provisioned and no cleanup is pending. Keep the cloud workflow disabled until the actual hosted gate passes. While waiting, work on local adapters, licensed Company Directory, frozen semantic themes, month Schedule and regression tests.

## Resume point

Read the sandbox checkpoint and pending acceptance rows. Complete and verify local changes independently. When the organization and an authenticated session are available, discover the exact target through official tooling and execute Batch 06B only within the approved envelope.
