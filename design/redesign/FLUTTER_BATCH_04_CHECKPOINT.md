# JobTrail · Flutter Batch 04 checkpoint

## Baseline

The clean starting commit on `redesign/flutter-v2` in `C:/JobTrail/.build/flutter-v2` was `2bd2b23fd88caf845f4f7753729f6997251fddc1`. Batch 03 implementation is `5d1c4e6539754e1097d9c12a5afe814b09af5217`. Batch 04 implementation is `220af5008b120beaa0aa0146e0a9dd92a688649f`.

## Schedule and Statistics

| Area | Implementation |
|---|---|
| Schedule | Branded seven-day calendar, current-day and selected-day treatments, previous and next week, scoped agenda, count summary, and primary Add. The desktop splits calendar from tickets. Tickets give WIB time, agenda type, company, role, location and any notes separate reading priority. Eligibility, scope, filter reset and actual agenda references continue to use the released contracts. |
| Agenda actions | Add and Edit use the shared task route with a bottom-anchored mobile surface and bounded desktop dialog. Draft discard replaces the form within the same route. Native date and time controls temporarily replace the visible task surface and reuse its scrim. Application choices retain their eligible menu behavior. Delete uses the shared critical surface. Confirmed and uncertain operation feedback comes from the existing handlers. |
| Statistics | Indigo summary and mint bars. At desktop sizes the chart and achievements sit alongside proportional status distribution. The mobile chart scrolls horizontally when labels need space. Counts, percentages, markers and disclosure remain visible when a narrow layout omits the bars. Expansion uses the shared motion duration and reduced-motion policy. |
| Loading | Initial reads use shared skeletons. Schedule hides unresolved agenda counts and indicators. Statistics keeps the period control stable without displaying fictional metrics. Cached content stays visible during refresh and the app retains its startup snapshot gate. |
| Shared changes | The app shell applies responsive S05/S07 layout without a legacy mobile width cap. The offline entry point retains earlier application workflows and adds isolated agenda revisions, mutation receipts, retry fixtures and fictional long agenda content. |

[Schedule mobile](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=35-1910) · [Schedule desktop](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=35-2191) · [Corrected Add Agenda](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=105-7816) · [Statistics mobile](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=44-4484) · [Statistics desktop](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=44-4880)

## Functional and metric checks

- Agenda writes retain the current feature flag, account ownership, eligible application and date validation, optimistic revisions, duplicate prevention and exact-intent retries. Confirmed operations reconcile through reads. Uncertain Edit and Delete preserve the existing protections. Store, repository and navigation contracts are unchanged.
- Schedule calendar weeks start Sunday and use WIB. Statistics activity weeks start Monday. **Saat Ini** is unbounded in the released cohort selector. The three historical selectors use an inclusive month-clamped start. The trend excludes dates after the WIB reference day and counts only days within the selected interval.
- The fictional fixture yields 8 applications, weekly buckets of 3/3/2, status counts of 2/2/1/1/1/1, and a 2 of 8 weekly target across the account. The shared activity calculation gives a three-week streak. Interview Conversion counts unique matching applications with an explicit Interview event and yields 13% for 1 of 8. Tests also cover a current status that differs from recorded history. Response Rate stays **Belum tersedia**. Status bars use the exact count ratio, while the six individually rounded labels can sum to 102%.
- The Unslop direction centers JobTrail's career log and evidence of progress. A precise, approachable calendar leads Schedule. The actual application chart leads Statistics. Clear date and status markers tie both back to the records. The final visual pass removed obsolete planning copy, clarified day labels and aligned chart ticks with the zero-based scale. Method adapted from Damir Sokolovsky’s Unslop under CC BY 4.0. [Unslop](https://github.com/heydamir/unslop) · [License](https://creativecommons.org/licenses/by/4.0/)

## Validation

- Flutter analyzer found no issues. The full default suite passed **575 tests**. Git diff checks passed.
- The separate **160-test Schedule flag-on run** used `JOBTRAIL_ENABLE_CONNECTED_AGENDA_ACTIONS=true` with `test/schedule_agenda_actions_test.dart`, `test/schedule_persistence_test.dart`, `test/w13_shared_navigation_test.dart`, `test/schedule_screen_test.dart`, `test/schedule_date_range_test.dart`, and `test/add_agenda_sheet_test.dart`. It includes the three-file Batch 03 scope plus three Schedule UI and form files.

Chromium evidence covers 320 × 852, 393 × 852, 768 × 900 and 1440 × 900. It includes week navigation, form validation, native selectors, Detail-to-scoped-Schedule navigation, and confirmed offline Add, Edit and Delete. It also covers Statistics period selection and expansion, and the Batch 03 guarded-discard check. Enlarged text, reduced motion, loading, linked navigation, and mutation recovery are covered in widgets and regression tests. [Comparison gallery](flutter-batch-04/evidence/figma-flutter-comparison.png) · [Evidence index](flutter-batch-04/evidence/README.md)

The cumulative demo served the Login and signed-in entries, compiled JavaScript and CanvasKit with HTTP 200 on localhost port 8094. The Chromium runs logged zero external requests, runtime errors or failed resources. Native picker controls inherit the existing Flutter locale, with Indonesian JobTrail field and action labels. Android, assistive-technology playback and hosted mutations remain unverified.

## Run the cumulative offline demo

```powershell
Set-Location C:/JobTrail/.build/flutter-v2
flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run --dart-define=JOBTRAIL_ENABLE_CONNECTED_AGENDA_ACTIONS=true --target tool/application_workflow_demo.dart --output .dart_tool/batch04-web
python -m http.server 8094 --bind 127.0.0.1 --directory .dart_tool/batch04-web
```

Open [Offline Login](http://127.0.0.1:8094/) and use the simulated Google sign-in. [Loaded Home](http://127.0.0.1:8094/?view=home), [initial load](http://127.0.0.1:8094/?view=loading), [empty account](http://127.0.0.1:8094/?view=empty) and [read failure](http://127.0.0.1:8094/?view=error) use the same application. To test the first applicable offline agenda write, use [revision conflict](http://127.0.0.1:8094/?view=home&write=conflict), [uncertain outcome](http://127.0.0.1:8094/?view=home&write=uncertain) or [receipt with a failed read](http://127.0.0.1:8094/?view=home&write=receipt). The compile-time flag enables connected Edit and Delete for this offline demo.

Changed source is under `lib/screens/schedule/`, `lib/screens/statistics/`, and `lib/widgets/app_shell.dart`. Fixture changes are in `tool/application_workflow_demo.dart`. Focused presentation, chart geometry and loading tests are in `test/schedule_statistics_batch04_test.dart`. The affected release tests use the new visual locators while retaining behavior assertions.

## Next batch

Batch 05 is ready to exercise real binary PDF fixtures offline through actual file selection, local preview, multipage rendering, page count, zoom and thumbnail handling while keeping released metadata compatibility. Keep actual byte-identical downloads, guarded replacement, cache invalidation, linked-document protection and account isolation as acceptance criteria. Private Storage stays a separate authorized sandbox and production gate. [Documents V2 contract](DOCUMENT_FILE_MANAGEMENT_PRD.md)
