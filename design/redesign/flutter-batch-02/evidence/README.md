# Batch 02 · local visual evidence

The PNGs come from Chromium running the standalone Flutter entry point on localhost. The entry point uses the application’s real presentation widgets and fictional offline dependencies. The comparison sheet pairs the accepted Figma images with local renders from the same mobile viewport. [Figma and Flutter comparison](figma-flutter-comparison.png) · [Chromium checkpoints](browser-results.json)

| View | 320 × 852 | 393 × 852 | 768 × 900 | 1440 × 900 |
| --- | --- | --- | --- | --- |
| Login | [PNG](320-login.png) | [PNG](393-login.png) | [PNG](768-login.png) | [PNG](1440-login.png) |
| Home | [PNG](320-home.png) | [PNG](393-home.png) | [PNG](768-home.png) | [PNG](1440-home.png) |
| Account | — | [Sheet](393-account.png) | — | [Anchored panel](1440-account.png) |
| Notifications | — | [Sheet](393-notifications.png) | — | [Anchored panel](1440-notifications.png) |
| Weekly goal | — | [Sheet](393-goal.png) | — | [Dialog](1440-goal.png) |
| Sign-out | — | [Confirmation](393-sign-out.png) | — | [Confirmation](1440-sign-out.png) |

- [Splash](393-splash.png) · [Registration](393-registration.png) · [Forgot password](393-forgot.png) · [Request acknowledged](393-request-received.png) · [Reset form](393-reset.png) · [Invalid link](393-invalid-link.png)
- [Home initial snapshot](393-home-loading.png) · [Long Home content at 320 px](320-long-content.png)

The browser exercised a simulated Google cancel and successful sign-in, a recovery request, the first-read transition to populated Home, account refresh, modal cancellation, Escape dismissal, and sign-out return. The widget tests separately cover release-provider callbacks, recovery errors, stale sessions, retained refresh content, guarded navigation, 150% and 200% text, and keyboard insets. Native Android, screen-reader and live provider behavior require separate runtime verification.
