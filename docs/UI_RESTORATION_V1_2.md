# JobTrail v1.2.0 original UI restoration

The presentation baseline is Git commit `8b06812fbe08f26d33664af417f5f6a024f6705e` and historical Vercel deployment `dpl_7Crg8is1XGjFMownxaZmmirqKfAt`. The release integrates the original widget source into the current history and retains the existing release documentation and tags.

The original palette, gradients, type, cards, dashboard order, 600 px shell, navigation, authentication, screens, dialogs, and sheets return from Git history. The application continues to use the same backend, models, store, routes, authentication adapters, and mutation protections as v1.1.0.

## Presentation differences retained for accessibility

- The weekly goal sheet reads each weekday together with its date and count. Its day buttons have enough room for the visible weekday abbreviations.
- The application form footer clears the keyboard. At large text sizes, its original two-line header has room to wrap.
- The original Statistics summary stacks at narrow widths with large text so metric labels can wrap between words.
- Navigation retains a visible keyboard focus tint.

The screenshot comparison uses local synthetic data for both commits, with matched dimensions and actions. The historical deployment was inspected through Vercel metadata. The application screenshots use a Chromium build from the historical commit. The gallery, comparison report, build manifest, and verification logs are saved in `.build/restore-original-evidence/` in the shared workspace.

Production checks cover the public signed-out app and synthetic callback errors. Existing presentation accounts, hosted records, and Supabase settings were left untouched. Signed-in production behavior, native Android, and manual assistive technology checks are outside this release evidence.
