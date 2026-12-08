# JobTrail · Flutter Batch 01 checkpoint

Owner decision recorded 4 December 2026. The final JobTrail visual direction is the accepted implementation target. Batch 01 covers shared Flutter presentation foundations. Screen-by-screen adoption starts in Batch 02.

## Baseline and preserved work

| Reference | Verified value |
| --- | --- |
| Fetched `origin/main` and stable tag `v1.2.0` | `d55b3e652d45e4048967beffd58c4bd514733ae5` |
| Fetched `origin/develop` and candidate parent | `ee56357fcb1dc2263f1a4f3a01733b337cd71f2c` |
| Identical Git tree at both revisions | `e469219abb86e5056ba7cb331398297f83a1a6de` |
| Local branch and worktree | `redesign/flutter-v2` in `C:/JobTrail/.build/flutter-v2` |

Main has release merge history beyond develop. The complete tree diff is empty, so developing from the integration tip adds no unreleased code or content relative to v1.2.0. The original worktree was on `feature/backend-entity-revisions` at `b5c58ec`, with five generated-plugin paths marked modified and a local design archive. Existing feature, review, release and detached worktrees were inspected. Five pre-existing local branch tips were outside the fetched develop history and remain separate. The implementation lives in the new worktree. The original design archive remains the source for the linked historical documents and evidence.

## Design freeze

| Accepted reference | Figma |
| --- | --- |
| Canonical review index | [89:7013](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=89-7013) |
| Interaction specimens read for this batch | [79:5520](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=79-5520) |
| Light and indigo Skeleton Shimmer read for this batch | [79:5619](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=79-5619) |
| Future Documents V2 | [80:5497](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=80-5497) |
| Future desktop PDF viewer | [121:99791](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=121-99791) |

Owner implementation approval and previous Figma playback evidence are independent. The previous rejected overlays, later repair and saved prototype reactions remain historical references. Full Present-mode playback, native accessibility and future file operations have their own verification. Scrims follow the final overlay repair at 38% and 46% navy. The older architecture document lists 36% and 44%. [Freeze history](DESIGN_FREEZE_CANDIDATE.md) · [Figma-to-Flutter handoff](FIGMA_TO_FLUTTER_HANDOFF.md)

## Component inventory and integration

| Path | Use |
| --- | --- |
| `lib/core/constants/app_tokens.dart` | Extends the existing GSM with the strong body style, touch targets, focus outline, scrims, elevation and skeleton palettes. Poppins, Plus Jakarta Sans, the official mark and all six status mappings use repository foundations. |
| `lib/core/theme/app_theme.dart` | Branded switch thumb and track, including a visible outline in the off state. |
| `lib/core/theme/app_layout.dart` | 768 and 1024 px breakpoints, adaptive gutters, content cap and modal widths. |
| `lib/core/theme/app_motion.dart` | 90/120 ms press/hover, 160/140 ms popover tokens, 220 ms page and expansion, 200/180 ms dialog, 260/220 ms sheet, 1,600 ms shimmer and 140 ms reveal. The platform reduced-motion preference selects instant/static alternatives. The optional page transition is available at existing route ownership points. |
| `lib/widgets/app_button.dart`, `input_field.dart`, `bottom_navbar.dart` | Shared primary, secondary, destructive, icon and loading treatment, search/input extensions, and a selectable navigation indicator. The five destinations and their callbacks use the existing contract. |
| `lib/widgets/app_interactive_surface.dart` | Keyboard-operable record and selection surfaces. A visible keyline can coexist with the selected tint. |
| `lib/widgets/app_task_overlay.dart` | One active app task per root navigator. Bottom sheets reach the mobile viewport edge and reserve space for a visible scrim. Centered dialogs, compact confirmations and optional side panels have constrained scroll bodies and safe footers. An optional desktop blur has a scrim-only default. Dirty or uncertain activities inject their existing guard. Back, Escape, drag-handle dismissal and explicit close follow that guard. Guarded tasks ignore backdrop taps. Move dependent steps inside the active task, then complete the route only after the current operation contract permits. The native anchored menu has a transparent backdrop and Flutter-managed focus. |
| `lib/widgets/app_skeleton.dart` | One phase and shader mask per visible placeholder region. Supports arbitrary line, avatar, record, timeline, metric, chart and PDF geometry. Static shapes stay in place when reduced motion applies. Route, ticker and app visibility stop the loop. Set `visible` from the selected tab when children are retained. |
| `lib/widgets/app_feedback.dart` | Inline validation/recovery presentation, confirmed Snackbar, and same-owner snapshot retention during refresh. `AppSnapshotRegion` accepts already-resolved caller state. Keep reconciliation, mutation locks, receipts and owner checks in the existing workflow. |
| `tool/ui_foundations_demo.dart` | Standalone entry point using fictional Nusa Digital data, native Material controls, simulator actions and existing status/navigation widgets. Tab labels change the placeholder specimen in the demo. Production discovery and routing are independent of this harness. |
| `test/ui_foundations_test.dart` | Widget coverage for control targets, keyboard focus, overlay geometry and safety, reduced motion, skeleton lifecycle and cached refresh. |

The Unslop pass retained the indigo appointment as the demo’s main visual accent. Neutral frames and the existing type hierarchy keep the working controls legible. Stronger button contrast, focus independent of selection, a bounded task header/footer and data-shaped placeholders address functional issues. Methodology adapted from Damir Sokolovsky’s Unslop. [Unslop](https://github.com/heydamir/unslop) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)

## Open the demo

Run in PowerShell. Use the existing lockfile and Flutter SDK. The demo opens without any account or service keys.

```powershell
Set-Location C:/JobTrail/.build/flutter-v2
flutter run -d web-server --no-pub --no-web-resources-cdn --web-hostname=127.0.0.1 --web-port=8091 --target tool/ui_foundations_demo.dart
```

Open [localhost](http://127.0.0.1:8091). Click **Pratinjau** to see the adaptive overlay. **Ubah catatan** tests validation and draft protection. **Opsi lamaran** opens the anchored menu with panel and confirmation variants. Select a tab to change the skeleton geometry, then choose **Selesai**, **Muat ulang**, or **Gagal**. **Kurangi gerakan** renders placeholders without a moving band.

## Verification

- `flutter analyze --no-pub` reported no issues. `flutter test --no-pub` passed 568 tests, including 14 new foundation checks. Coverage includes adaptive geometry and live resize, scrim hit testing, focus containment and return, Escape and system Back dispatch, draft protection, keyboard insets at 200% text, motion preferences, shimmer lifecycle and same-owner cached refresh. The unchanged suite exercises release auth/session, routing, agenda, linked documents, revision and write-recovery contracts.
- The localhost demo build completed with the installed Flutter 3.47.9 and Dart 3.13.7. The documented launch command served HTTP 200. Chromium 158 rendered 320 × 852, 393 × 852, 768 × 900 and 1440 × 900. All four opened and dismissed the adaptive preview. Desktop checks exercised draft restoration, non-blocking save feedback, menu dismissal, blur, shimmer movement, reduced motion and cached refresh. The capture served CanvasKit locally and blocked the engine’s optional Google font fallback requests. The demo rendered with the bundled fonts and no browser runtime or local resource errors. [Gallery](flutter-batch-01/evidence/gallery.png) · [Individual captures and test evidence](flutter-batch-01/evidence/README.md)
- The SDK resolved the locked offline dependencies. On this Windows host the standalone `flutter pub get` command then reported missing plugin symlink support. Web build, launch and tests used the resolved cache with `--no-pub`.
- The native Flutter contextual menu uses the 160 ms entry and a 140 ms exit target in its style. Flutter 3.47.9 uses the entry duration for that menu route in both directions. Main task sheets and dialogs set independent enter and exit durations. Android device, screen-reader, native keyboard and blur profiling remain open. Hosted flows and true PDF storage/viewer acceptance tests are later milestones.

## Documents V2 acceptance gate

The released v1.2.0 path remains metadata-only. The dedicated presentation batch must exercise visibly different offline binary PDF fixtures through an isolated fake repository. Future file management resolves the current committed pointer for the selected document and renders its actual PDF bytes, page sizes, layout, typography and images. Preflight uses selected local bytes before upload. Require true page count and visible-page indicator, complete multipage scroll, zoom in and out and fit to width on Android and Web. Generate a first-page thumbnail with a file-icon fallback. Download must return byte-identical committed content. On confirmed replacement invalidate thumbnail and preview caches for the affected pointer, retain links and preserve the prior valid file through failed or unconfirmed replacement. Exercise legacy missing files, corrupt files, actual progress, recovery, linked deletion and account-switch isolation. PDF-only and 10 MB are proposed MVP limits pending validation. Evaluate maintained renderer and picker options for platform support, license, performance and security in the dedicated batch. Private Storage sandbox and schema work, production security and rollout are separate approval gates. [PDF tests and implementation order](FIGMA_TO_FLUTTER_HANDOFF.md) · [Private Storage lifecycle](DOCUMENT_STORAGE_TECHNICAL_PLAN.md)

## Batch 02

Implement Authentication, Account and Home. Start from the released callback/session and route contracts. Map launch resolution and the first authorized Home snapshot to the new loading primitives. Retain valid data during refresh. Adopt the shared overlays for Account, Notifications, Weekly Goal and sign-out with their existing outcomes. Reuse the official brand assets and 393/320/768/1440 layout checks. Add runtime smoke coverage for Login, registration callbacks, recovery, logout and account switching using offline fixtures before any live verification is considered.

Then apply the shared visual, motion, overlay and Skeleton Shimmer primitives to existing screen presentation in order. Add Documents V2 offline binary fixtures in its own batch. Follow that with separately approved private Storage sandbox and additive schema work, file picker and upload transport, actual PDF rendering and thumbnails, downloads and replacement, and integration/security regression before production enablement.
