# Batch 11 · Final academic UI refinement

**Closed. Ready for Batch 12 academic demo packaging with documented limitations.** The recovered worktree was clean at `730f99c` on `recovery/flutter-v2-baseline` when work resumed. That commit contains the five UI changes below. This resume adds only this checkpoint.

## Screen review

| Screen | Result at 393 × 852 |
| --- | --- |
| Splash | Centered the official lockup and session indicator by giving the layout the full viewport width. |
| Authentication | Login fields and actions were visible in both themes. No change. |
| Beranda | Weekly progress, centered totals, agenda and tabs were visible. No change. |
| Board Lamaran | Removed the duplicate logo from the page heading. Shared branding, search, filters and Add remain. |
| Detail Lamaran | Reviewed the record, history, related agenda and document link. No change. |
| Tambah/Edit Lamaran | Reviewed both forms and pinned actions in both themes. No change. |
| Jadwal | Put the heading beside Tambah Agenda and removed the second lockup. The offline smoke used the existing month-calendar flag. |
| Dokumen Saya | Used a single catalog heading alongside Add in the local-PDF-capable catalog. Metadata-only layout and document behavior were unchanged. |
| Statistik | Removed the duplicate lockup above the page heading. Period controls and metric calculations were unchanged. |

Changed source in `730f99c`: `lib/screens/auth/session_splash.dart`, `lib/screens/board/board_screen.dart`, `lib/screens/schedule/schedule_screen.dart`, `lib/screens/documents/documents_screen.dart`, and `lib/screens/statistics/statistics_screen.dart`. No repository, backend, or PDF implementation changes.

## Preserved evidence

- Compared the approved 393 × 852 Figma frame metadata and saved final-screen exports with the offline Flutter demo before editing. No Figma changes. [Approved final screens](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=168-98566)
- One `flutter --suppress-analytics analyze --no-pub` run found zero errors, zero warnings and the same four informational lints documented in Batch 08. The analyzer exit code was 1.
- The offline release Web build passed with exit code 0. It targeted `tool/application_workflow_demo.dart` with the existing month-calendar and agenda-actions flags on, and experimental cloud PDF off. Output `.dart_tool/batch11-web`. The saved `main.dart.js` SHA-256 matches the earlier build evidence: `05e0abc365281bf55ae379954249de4825e51d8909e0349cfbcab8638546377c`.
- Reviewed 26 screenshots from the built Web demo, 13 per theme at 393 × 852. Coverage included the screens above, empty Documents and Statistics, and the initial error and retry affordance. The local screenshot sheets are ignored build evidence. [Light](../../.dart_tool/batch11-smoke-light.png) · [Midnight](../../.dart_tool/batch11-smoke-dark.png)
- The initial debug Web-server attempt could not resolve the offline tool's relative test-support import. The successful release build provided the final visual smoke environment. No completed check was rerun on resume.

## Interrupted and deferred checks

The detailed local PDF preview and contextual theme-toggle checks were not recorded as complete before interruption. The static catalog and both rendered modes were reviewed. Physical keyboard and native device behavior were not verified. Signup mail delivery and hosted two-account isolation remain unverified. Hosted private PDF remains disabled. Batch 09 verified core hosted CRUD and was not repeated. [Batch 09](FLUTTER_BATCH_09_CHECKPOINT.md) · [Batch 10](FLUTTER_BATCH_10_CHECKPOINT.md)

**Batch 12 recommendation:** Package the academic demo from the existing confirmed-account path. Carry the verification limits above into the handoff. If the presentation includes local PDF viewing or live theme switching, smoke-test those specific steps before presenting. This checkpoint does not authorize production release.

Suggested checkpoint commit `docs(qa): close Batch 11 academic UI refinement`.

