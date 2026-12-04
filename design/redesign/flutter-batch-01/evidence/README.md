# Flutter Batch 01 · Chromium evidence

Actual localhost renders of the standalone offline Flutter demo. Nusa Digital, its agenda and the sample note are fictional. The images capture the demo and its component states. Product screen integration begins in Batch 02.

[Responsive gallery](gallery.png) · [Browser results](browser-results.json)

| Viewport | Main render | Task render |
| --- | --- | --- |
| 320 × 852 | [Components](320-components.png) | Preview and outside dismissal exercised |
| 393 × 852 | [Components](393-components.png) | [Bottom sheet](393-overlay.png) |
| 768 × 900 | [Components](768-components.png) | Preview and outside dismissal exercised |
| 1440 × 900 | [Components](1440-components.png) | [Centered dialog](1440-overlay.png) |

[Anchored popover](1440-popover.png) · [Optional backdrop blur](1440-blur.png) · [Indigo shimmer](1440-shimmer.png) · [Static reduced motion](1440-reduced-motion.png) · [Cached refresh](1440-cached-refresh.png)

Chromium interacted with the previews, draft dismissal and restoration, confirmatory save feedback, menu, blur and motion toggle. Frame comparisons verify that Shimmer moves while enabled and is static after reduced motion. Flutter widget tests separately cover keyboard insets, Android-style Back dispatch, independent focus and selection, modal hit testing and visibility lifecycle. Browser images do not establish native device, screen-reader or hosted workflow behavior.
