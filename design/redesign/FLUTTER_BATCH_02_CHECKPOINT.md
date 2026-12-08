# JobTrail · Flutter Batch 02 checkpoint

## Baseline and scope

Batch 02 continued on `redesign/flutter-v2` in `C:/JobTrail/.build/flutter-v2` from `9e0d9e046f4e2d818d2b4dde3da485e41815bc06`. The tested Batch 02 implementation is `a367da8791a9adc3aefc1a511d3432846fb58a25`. The local branch also carries this documentation checkpoint. The release and integration source tree remain the Batch 01 baseline. The primary checkout retains the historical design archive and contributor work.

## Accepted design sources

- [Final review index](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=89-7013)
- [Splash](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=60-5135) · [Mobile Login](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=59-4223) · [Desktop Login](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=59-4287)
- [Registration](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=59-4328) · [Confirm email](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=59-4450) · [Forgot password](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=59-4401) · [Reset password](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=59-4425)
- [Home](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=10-730) · [Account](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=106-17814) · [Notifications](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=106-18234) · [Weekly goal](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=106-18692)

The application uses the project mark, Poppins and Plus Jakarta Sans, and the approved Google mark export. The focused Unslop pass reserved strong indigo for the weekly target and primary actions, tightened the 320 px greeting and target composition, restored the numbered milestones at standard text sizes, and kept the agenda ticket and record rails readable when text wraps. The 1,600 ms shimmer is bound to real pending reads and respects reduced motion. Method adapted from Damir Sokolovsky’s Unslop under CC BY 4.0. [Unslop](https://github.com/heydamir/unslop) · [License](https://creativecommons.org/licenses/by/4.0/)

## Implementation inventory

| Area | Files and behavior |
| --- | --- |
| Authentication and startup | `lib/main.dart`, `lib/app.dart`, `lib/screens/auth/{auth_screen,auth_journey,auth_brand,session_splash,auth_session_controller}.dart`. Branded startup is tied to initialization and session resolution. The accepted login and supporting forms reuse existing validators, field autofill, password visibility, and provider calls. Wide Login and Registration use a 420 px form beside a clearly marked fictional appointment preview. |
| Confirmation, recovery, provider states | Existing registration, resend, recovery/callback, reset and sign-in handlers remain the authority. Acknowledgment of resend follows a completed request and avoids a delivery claim. A successful reset message follows provider completion and the signed-out route. Google availability, pending, cancellation, failure and retry remain provider-driven. Production callback adapters, SDK storage, deployment flags and repository interfaces are untouched. |
| Account and overlays | `lib/widgets/{account_overlay,app_task_overlay,app_shell}.dart`. Device-sized modal barrier, bottom-anchored mobile surfaces, anchored desktop Account and Notification panels, critical sign-out confirmation, and focus return. Moving from Account to confirmation closes the Account route first. Batal returns to Account. Refresh retains valid same-account records and shares the existing refresh/mutation guards. Signed-out return is owned by the existing controller. |
| Home dashboard and loading | `lib/screens/home/{home_screen,home_loading}.dart`. The ready screen uses the actual weekly scope, achieved and target values, weekday activity, streak, all-time status counts, ordered future agenda and recent records. Numbered slots adapt to available width and target. Large targets use proportional progress. Initial connected Home shows branded placeholders and a disabled navigation preview, with the existing pre-snapshot retry and sign-out actions. Resolved empty, first-read failure and cached refresh/error each use their own presentation. |
| Shared and legacy integrations | `lib/widgets/{app_button,bottom_navbar,status_chip}.dart`, `lib/core/theme/app_layout.dart` and `lib/core/routes/app_navigation.dart`. Reuse Batch 01 controls, motion, skeleton, and feedback. Preserve existing routes, route guards, origin ownership, agenda feature flags, and 600 px layout caps on destinations awaiting redesign. |
| Offline demo and tests | `tool/auth_home_demo.dart`, `test/auth_home_batch02_test.dart`, and updated selectors in affected release tests. Production entry points use the existing provider and repository configuration. The standalone tool injects fictional providers and scripted snapshots. |

## Run the actual screens offline

```powershell
Set-Location C:/JobTrail/.build/flutter-v2
flutter build web --no-pub --no-web-resources-cdn --target tool/auth_home_demo.dart --output .dart_tool/batch02-web
python -m http.server 8092 --bind 127.0.0.1 --directory .dart_tool/batch02-web
```

Open [Login](http://127.0.0.1:8092/). Enter a fictional address and a password of at least eight characters, or use the simulated Google button. No real credentials are needed. The same standalone entry supports [Splash](http://127.0.0.1:8092/?view=splash), [Loading → Home](http://127.0.0.1:8092/?view=loading), [Empty Home](http://127.0.0.1:8092/?view=empty), [Initial failure → retry](http://127.0.0.1:8092/?view=error), [Cached refresh failure](http://127.0.0.1:8092/?view=cached-error), [Password recovery callback](http://127.0.0.1:8092/?view=recovery), [Invalid link](http://127.0.0.1:8092/?view=invalid), and [Long specimen](http://127.0.0.1:8092/?view=home&long=1).

## Validation

- `flutter analyze --no-pub` found no issues. The recovered final `flutter test --no-pub` run completed with **569 passing tests** on the final source. Coverage includes authentication and callback handling, stale sessions and account isolation, Home loading and cached refresh, focus and overlay dismissal, reduced motion and keyboard clearance, and the released mutation and recovery contracts.
- **104 passing tests** in the separately scoped flag-on run. The command was `flutter test --no-pub --dart-define=JOBTRAIL_ENABLE_CONNECTED_AGENDA_ACTIONS=true test/schedule_agenda_actions_test.dart test/schedule_persistence_test.dart test/w13_shared_navigation_test.dart`. This is targeted Schedule and shared-navigation coverage. Later changes addressed Account fallback copy and default-suite assertions for redesigned controls.
- Changes to regression assertions follow the replacement presentation: the session-driven splash replaces the timed storyboard, goal summaries use the real counts, agenda tickets expose WIB date, time and place separately, and keyboard and scrim assertions target the shared overlay. The Auth controller adds a read-only sign-out flag. The navigation diff retains route IDs, guards and result handling, with width wrappers for earlier destinations. The protected shell still mounts only after the account's first snapshot.
- Chromium exercised 320 × 852, 393 × 852, 768 × 900 and 1440 × 900. The captures include offline sign-in and recovery, loading to populated Home, account refresh, Escape, confirmation cancellation and sign-out. There were no recorded browser runtime, resource or external-request errors. The captures use named fictional profiles. Later Account copy fixes cover missing identity and refresh failure, outside the captured views, and were verified in the default suite. [Comparison gallery](flutter-batch-02/evidence/figma-flutter-comparison.png) · [Evidence index](flutter-batch-02/evidence/README.md)
- The compiled offline target served HTTP 200 on localhost for Login, Home and the compiled assets. The SDK's debug web runner failed to resolve the test-support import in this standalone target. The verified build-and-serve command above uses the same widgets and existing offline fixture dependency.
- Native Android, screen-reader behavior and live authentication providers remain unverified. The release regression tests cover the provider-facing contracts locally. Hosted Storage and Documents V2 remain later work.

The interrupted implementation had already corrected desktop popover anchoring, the pre-snapshot shell gate, narrow Home geometry and milestone layout. The final Account fallback avoids a duplicate title for unnamed accounts. The resumed pass verified the completed logs, the final analyzer, the local launch path and the evidence manifest.

The next batch is Board, Application Detail and Add/Edit Application. Keep their account and snapshot guards, stable IDs, existing revision enforcement, confirmed receipts, uncertain-write recovery, and contextual return routes. Reuse the validated layout and modal primitives. Documents V2 remains subject to its real-binary preview and rendering, private Storage, replacement lifecycle, byte-identical download, and account-isolation acceptance criteria. [Figma-to-Flutter handoff](FIGMA_TO_FLUTTER_HANDOFF.md)
