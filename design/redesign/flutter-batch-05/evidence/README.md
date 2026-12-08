# Batch 05 visual evidence

Actual Flutter Chromium frames use fictional PDF fixtures under tool/fixtures/pdf. Figma uses visual specimens. The Flutter renderer preserves the content and geometry of the actual selected PDF, so the specimen artwork differs between columns.

| View | Accepted Figma | Running Flutter |
| --- | --- | --- |
| Mobile catalog | [Figma frame](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=80-5497) · [Render](figma-catalog.png) | [393 × 852](393-catalog.png) · [320 × 852](320-catalog.png) |
| Full-screen CV | [Figma frame](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=121-98373) · [Render](figma-cv.png) | [393 × 852](393-cv.png) · [320 × 852](320-cv.png) |
| Desktop split view | [Figma frame](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=121-99791) · [Render](figma-desktop.png) | [1440 × 900](1440-portfolio.png) · [768 × 900](768-portfolio.png) |
| Portfolio and pages | [Multipage design](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=121-98570) | [Portfolio cover](393-portfolio.png) · [Landscape page 2](393-portfolio-page-2.png) · [Zoom](393-zoomed.png) |
| Local file preview | [Figma frame](https://www.figma.com/design/2vOlPPrMfCsucjpzeCoMle?node-id=121-99085) | [Preflight of locally selected CV](393-preflight.png) |

The same-origin renderer spike is documented in [proof manifest](pdf-proof.json), [one-page CV](proof-cv.png) and [portfolio cover](proof-portfolio.png). The landscape page is shown in the integrated application above. The browser images show presentation and fixture behavior. The [checkpoint](../../FLUTTER_BATCH_05_CHECKPOINT.md) records platform and security coverage.

## File lifecycle evidence

- Chromium confirmed [preflight](393-preflight.png), [failed replacement](393-replacement-failed.png), [committed replacement](393-replacement-committed.png), and [the updated catalog thumbnail](393-replacement-catalog.png).
- Chromium also checked a [legacy missing attachment](393-legacy.png), a [corrupt committed PDF](393-corrupt.png), [invalid local selection](393-invalid-selection.png), and [the second account's empty catalog](393-second-account.png). The [browser manifest](chromium.json) records file hashes and responsive checkpoints.
- Native Android API 37 x86_64 rendered the [local multipage document](android-preflight.png), [reopened its second page after save](android-committed-page-2.png), and [rendered the CV after replacement while retaining document identity](android-replacement.png). The portfolio saved through Android's system dialog matched SHA-256 91f438ead8e5aacfcede4e0723f8fc32d8304255f78939024f9858facd8e0c51.
