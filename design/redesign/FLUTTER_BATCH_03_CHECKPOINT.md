# JobTrail · Flutter Batch 03 checkpoint

## Baseline

The isolated worktree is `C:/JobTrail/.build/flutter-v2` on `redesign/flutter-v2`. Starting HEAD was `8248d51767bdbed5a15ce1a64c9473f7cc755a3c` on top of the validated Batch 02 implementation at `a367da8791a9adc3aefc1a511d3432846fb58a25`. The Batch 03 implementation commit is `5d1c4e6539754e1097d9c12a5afe814b09af5217`.

## Implemented surfaces

| Area | Implementation |
|---|---|
| S02 Board | Branded editorial list, live counts, company or position search, single-status and source filters, original sort choices, saved-record reveal, and confirmed update highlighting. Mouse and keyboard states use the shared interactive surface. The desktop list changes the adjacent preview in place. Mobile preview uses a bottom sheet and keeps status selection in the same task. |
| S03 Detail | Lavender identity, recorded timeline in store order, scoped WIB agenda, linked metadata, notes, and an independent destructive action. Desktop splits primary content from linked records. Status selection and delete confirmation use shared task overlays with the existing action ownership and revision guards. |
| S04 Add/Edit | Responsive sections and fixed action bar on the existing full-screen routes. Reuses existing inputs, supported source and document choices, work arrangement, the native Material date picker, shared status selection, and guarded discard and conflict tasks. A stable Edit identity follows the loaded draft. |
| Shared | The adaptive confirmation placement bottom-anchors critical tasks on mobile and centers them at larger widths. Draft confirmation blocks backdrop dismissal. Delete retains its existing outside-cancel behavior. The reduced-motion path, shared transitions, focus containment and scrim cover both screen types. |
| Loading | Board and Detail invoke shared shimmer on an initial read without a usable snapshot. The protected startup gate still exposes Home first. Cached content stays visible during refresh. Form routing already waits for an atomic snapshot, so there is no artificial linked-options shimmer. Save feedback uses the action label while existing recovery actions stay reachable. |

[Board](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=17-1079) · [Detail](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=26-1567) · [Add](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=27-1672) · [Edit](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=27-1779) · [Status sheet](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=105-10822) · [Discard](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=106-21704)

The implementation preserves the existing repository and store APIs, application IDs, scope and post-save routes, actual status semantics, guarded retries, observed deletion, server revision review, confirmed receipts and account isolation. Production Detail continues to use the existing document metadata preview. Documents V2 still requires local binary PDF preview, committed PDF rendering, thumbnails, private Storage, guarded replacement, cache invalidation, account isolation and byte-identical download in its dedicated batch. [Documents V2 development contract](DOCUMENT_FILE_MANAGEMENT_PRD.md)

## Evidence and validation

- Chromium rendered 320 × 852, 393 × 852, 768 × 900 and 1440 × 900. The 393 px offline journey exercised simulated sign-in, search, source and sort filter, preview to Detail, Edit, draft continuation, confirmed status change, required-field errors, and Add to Board with the saved record in view. The captures use the existing shared fixture with additional fictional detail for Nusa. The browser manifest reports no runtime, asset or external request errors. Captures precede the final change to make draft-confirmation backdrop taps inert. The full suite ran with that change, and the exact candidate was compiled and served locally. Widget tests separately cover backdrop blocking, 150% and 200% text, desktop selection, reduced-motion initial loading, cached refresh, recovery and deletion.
- The targeted Unslop pass simplified status density, restored visible status filters on desktop, gave application identity and position distinct type hierarchy, and kept attention on the agenda and status action. The compact mobile Add control, horizontally scrolling mobile status filters and native date picker are deliberate implementation adaptations. At larger widths the status filters wrap and Add has a text label. Method adapted from Damir Sokolovsky’s Unslop under CC BY 4.0. [Unslop](https://github.com/heydamir/unslop) · [License](https://creativecommons.org/licenses/by/4.0/)
- `flutter analyze --no-pub` found no issues. `flutter test --no-pub --reporter expanded` passed **572 tests**. The separate flag-on run passed **104 tests** with `flutter test --no-pub --reporter expanded --dart-define=JOBTRAIL_ENABLE_CONNECTED_AGENDA_ACTIONS=true test/schedule_agenda_actions_test.dart test/schedule_persistence_test.dart test/w13_shared_navigation_test.dart`. Both runs used the implementation commit's source. The build and documented server returned HTTP 200 at port 8093 for Login, Home, compiled JavaScript and the local renderer. Git diff checks passed.
- Android and assistive technology playback, live hosted mutations and large-catalog performance profiling remain unverified. No hosted data was used in the local browser journeys.

[Comparison gallery](flutter-batch-03/evidence/figma-flutter-comparison.png) · [Evidence index](flutter-batch-03/evidence/README.md)

## Run the offline application

```powershell
Set-Location C:/JobTrail/.build/flutter-v2
flutter build web --no-pub --no-web-resources-cdn --target tool/application_workflow_demo.dart --output .dart_tool/batch03-web
python -m http.server 8093 --bind 127.0.0.1 --directory .dart_tool/batch03-web
```

Open [Offline Login](http://127.0.0.1:8093/). The Google button simulates sign-in through the existing presentation and a standalone fake provider. [Loaded Home](http://127.0.0.1:8093/?view=home), [initial loading](http://127.0.0.1:8093/?view=loading), [empty records](http://127.0.0.1:8093/?view=empty) and [initial load failure](http://127.0.0.1:8093/?view=error) share the real routes. With a writable record, use [revision conflict](http://127.0.0.1:8093/?view=home&write=conflict) on the first Edit, [lost write acknowledgment](http://127.0.0.1:8093/?view=home&write=uncertain) or [confirmed receipt with one failed refresh](http://127.0.0.1:8093/?view=home&write=receipt) to explore recovery.

Source changes are in the Board, Detail and Form folders, `app_navigation.dart`, `app_shell.dart`, `app_task_overlay.dart` and `app_button.dart`. The standalone demo and regression changes are under `tool/` and `test/`. New widget coverage is in `test/application_workflow_batch03_test.dart`.

## Batch 04 continuation

Reuse the application Detail agenda link and released scope in Schedule. Preserve WIB date grouping, flag gating, revisions and agenda recovery. Integrate Statistics using the accepted S07 layout and the actual period, distribution and recorded-interview definitions. Keep the Documents V2 binary, private Storage and account-isolation checks in their dedicated batch.
