# Flutter Batch 05 · Documents V2

Starting worktree `C:/JobTrail/.build/flutter-v2` on `redesign/flutter-v2` was clean at `c15bf0a9c2b93ba28f0337f4494b748be0eb4ce6`. The Batch 05 candidate is `1c5bec77f046f9b98d85a7cedc57aa70c206854b`. Its base implementation is `18acd9e7ed399546a742b0849e10218fa70aea9a`. Batch 04 implementation is `220af5008b120beaa0aa0146e0a9dd92a688649f`.

## Phase A — Renderer proof

The accepted Figma catalog, full-screen reading surface, desktop split, preflight and replacement establish the visual target. Use a quiet catalog, direct attachment labels, and reserve the richness of each page for the PDF itself. Selection and reading share indigo actions and a visible document identity.

Selected renderer `pdfrx 2.13.1` is compatible with Dart 3.13.7. The 3.2 line requires Flutter 3.50 and Dart 3.14. The selected version bundles the PDFium Web runtime. Selected picker `file_picker 13.4.1` supplies native selection and platform save. The proof reads actual one-page and two-page fixtures from the local demo server. The portfolio mixes portrait and landscape pages. The spike is reproducible from `tool/pdf_render_probe.dart` and `tool/fixtures/pdf/`.

[Accepted Figma](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=121-99791) · [pdfrx versions](https://pub.dev/packages/pdfrx/versions) · [file_picker](https://pub.dev/packages/file_picker)

Chromium rendered both binary fixtures using the bundled same-origin PDFium worker and WASM. The CV and portfolio cover are visibly distinct. The proof manifest records zero external requests, runtime errors or resource errors. The integrated viewer checks page navigation and visual orientation below.

## Phases B–E — Implementation checkpoint

- The Documents screen enables binary file UX only when its current account repository implements the optional PDF capability. The production Supabase repository keeps the existing metadata flow. The same store mutation, revision, receipt, and linked-document deletion guards remain in place.
- Binary routes read by document ID and per-account file generation. A replacement publishes new bytes and metadata together. Old readers and first-page thumbnails are discarded when the generation changes. A failed replacement keeps the previous published file. Downloads use committed bytes directly.
- The file picker checks the stream against 10,000,000 bytes and validates the PDF signature, parser result, pages and encryption before selection. The mobile preflight stays inside one guarded task and returns to its draft. The full-screen reader is also reachable from a linked document in Application Detail.
- Same-origin Web PDFium, the worker, and CanvasKit build with the current Flutter SDK. The PDFium Web asset is 5,231,809 bytes. Both direct packages are MIT-licensed. PDFium and its third-party assets carry upstream notices to preserve when distributing. Native Android uses the NDK and the pinned PDFium binary. The renderer decodes pages on demand with a 32 MiB viewer image-cache budget and small, disposable first-page thumbnails. Pinning preserves installed SDK compatibility. Review engine updates and native toolchains before rollout. Local builds keep fixture PDFs under the offline output directory. The package lock pins the renderer and picker. Routine offline saves use local processing feedback. Documents persist for the current demo session.
- The focused Unslop review followed the accepted S06 design. Improvements strengthened the catalog title hierarchy and reduced reader dividers to the GSM border. The PDF dominates the viewer. Page and zoom controls are grouped, with edit, replacement and contextual information behind the document actions menu. [Unslop by heydamir](https://github.com/heydamir/unslop)


## Validation

| Check | Result |
| --- | --- |
| Analyzer | No issues on the final single-file picker candidate. |
| Default Flutter tests | 579 passed after fixing a late mutation result accessing an unmounted Documents state. Existing test assertions were retained. |
| Focused Documents | 25 passed, including the 21 existing persistence cases and four new binary repository and presentation cases. |
| Schedule flag on | 160 passed with JOBTRAIL_ENABLE_CONNECTED_AGENDA_ACTIONS=true across schedule_agenda_actions_test.dart, schedule_persistence_test.dart, w13_shared_navigation_test.dart, schedule_screen_test.dart, schedule_date_range_test.dart, and add_agenda_sheet_test.dart. |
| Windows native build hook | The unmodified Windows test launch needs an MSVC C toolchain for PDFium. The widget/unit runs used an alternate, ignored package config pointing at the identical PDFium Dart sources without the Windows native hook. The browser used the unmodified pinned WASM package. |
| Chromium | Real CV and portfolio rendered at 320 × 852, 393 × 852, 768 × 900 and 1440 × 900. Page 2 showed original landscape proportions. Page navigation, zoom, fit-to-width, local file selection, preflight draft return, save and reopen, failed replacement, successful replacement, thumbnail update, linked deletion protection, missing legacy attachment, invalid-file handling, retry and sign-out into an empty second account were exercised. |
| Byte integrity | Browser downloads matched the actual input files, SHA-256 5dc99f48822e119fdc5bdf1789edfd804dd9c66981b42104e54bb70f9dbcc383 for the CV and 91f438ead8e5aacfcede4e0723f8fc32d8304255f78939024f9858facd8e0c51 for the portfolio. |
| Android | API 37 x86_64 emulator passed native picker, local multipage preflight, save/reopen at page 2, zoom and fit controls, byte-identical file export, and replacement with the single-page CV. The picker cache contained no PDFs after the workflow. The isolated APK used the complete installed NDK 30.0.16248370 and its own application ID because the default local NDK lacked x86 sysroot libraries. |

The full regression run caught a legacy late outcome briefly addressing a dismissed screen. The final guard checks mount and context before feedback. The native QA run exposed missing generated plugin registration after a Windows desktop symlink failure. Resolving dependencies for Web and Android produced a valid native picker. The explicit single-file picker prevents multiple selections from being treated as a read error. Browser and Android byte downloads match the original fixtures. Screen-reader playback, physical arm64 Android and arbitrary high-complexity PDFs remain unverified.

[Browser, Android and Figma evidence](flutter-batch-05/evidence/README.md)

## Implementation files

- lib/screens/documents implements the catalog, PDF reader, real thumbnails, the existing document form lifecycle, and linked-application access.
- lib/data adds the optional binary repository capability and routes writes through the existing account-scoped store. The production Supabase repository is unaffected.
- tool/application_workflow_demo.dart and tool/offline_document_repository.dart supply local fixtures, deterministic failure and the second fictional account. The dependency manifests and test/documents_v2_test.dart record the two pinned dependencies and focused tests.

## Offline demo

Run in PowerShell. The Windows desktop flag is scoped to this shell and avoids unrelated desktop symlink setup for the Web build.

```powershell
Set-Location C:/JobTrail/.build/flutter-v2
$env:FLUTTER_WINDOWS = 'false'
flutter pub get
flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run --dart-define=JOBTRAIL_ENABLE_CONNECTED_AGENDA_ACTIONS=true --target tool/application_workflow_demo.dart --output .dart_tool/batch05-web
New-Item -ItemType Directory -Force .dart_tool/batch05-web/assets/fixtures | Out-Null
Copy-Item tool/fixtures/pdf/*.pdf .dart_tool/batch05-web/assets/fixtures/
python -m http.server 8095 --bind 127.0.0.1 --directory .dart_tool/batch05-web
```

Open http://127.0.0.1:8095/?view=home and choose **Dokumen**. The default URL starts at offline Login. Open either test PDF from tool/fixtures/pdf when using the picker. The `?view=home&files=fail-replace` specimen rejects the first file replacement before commit. The `?view=home&files=errors` specimen includes a corrupt attachment. Sign out and use the fictional email `raka@example.invalid` with any form-valid demo password to see a second account's empty catalog. These states exist in the offline tool entry point.

## Batch 06 handoff

The optional DocumentBinaryRepository contract can accept a separately authorized private Storage adapter. The underlying AppDocument metadata, document-to-application links and current receipt reconciliation remain the integration anchor. Add atomic pointer finalization, retry/reconciliation and old-object retention/cleanup in the authorized sandbox, then verify server-side PDF and size checks, hosted read/write and signed URL scope, cross-account and cache isolation, failed/uncertain commits, and Android/Web memory and temp-file behavior. Preserve byte-identical authorized download and the legacy missing-file experience.

The offline check is evidence about the user-facing lifecycle and one in-memory owner scope. Hosted persistence, authorization, transport progress, Vercel deployment, security review of arbitrary PDFs, and production enablement require validation in their approved phases. Browser worker and WASM assets must remain same-origin, cache policy must avoid retaining private bytes, and deployment headers and CSP must be checked before rollout.
