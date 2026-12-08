# JobTrail V2 | Academic release notes and handoff

**8 December 2026. Academic engineering complete. Feature freeze active.** JobTrail is an ITS Emerging Technology final project. Deployment and evidence are scoped to that academic release. Keep the existing V1.2.0 deployment available.

| Item | Final reference |
| --- | --- |
| Academic Web | [jobtrail-v2-its.vercel.app](https://jobtrail-v2-its.vercel.app/) |
| Vercel | `bem-f/jobtrail-v2-its`, deployment `dpl_2xm3Uwt6ZD3XRBuXLxqM17syZXiD` |
| Web source | `89d30221d0516f6ec4b9771078609109a0fff599`, from `recovery/flutter-v2-baseline` |
| Android source | `24db9774943acc26bfd89d8ef113b9feb90b7de4`, connected release from `lib/main.dart` |
| Android package | `com.example.jobtrail`, version `1.2.0+3`, 56,302,066 bytes, Android 7.0/API 24+, ARM64 and x86-64, Android Debug certificate and APK Signature Scheme v2 |
| APK SHA-256 | `a85928a6a71d88ebe0c15fb4e3a0e48610187cfb3f76f3a0104be350eeb53fc2` |
| Deployed Web `main.dart.js` SHA-256 | `7c1641fae7eb00d3775a6a2dd76060ac9a1ae031d1ec5932d2f8aa612b620611` |
| Repository | [Ichsan3321/JobTrail](https://github.com/Ichsan3321/JobTrail), academic branch `redesign/flutter-v2` pending approved synchronization |

The connected release provides application CRUD with recorded recruitment history, agenda CRUD, document metadata and links, company directory and manual entry, and database-backed Home and Statistics. Web includes email authentication and Google Sign-In. The owner manually verified signup confirmation, password recovery, and Google Sign-In on hosted HTTPS. The independently observed checks include email/password login, session restoration, five-tab navigation, and an application create/read/reload/delete smoke. [Batch 09](FLUTTER_BATCH_09_CHECKPOINT.md) · [Batch 12B](FLUTTER_BATCH_12B_CHECKPOINT.md)

## Handoff

- **Configuration.** The app uses Supabase project `ehzdmsdhdlqmicmwbnwh` with the public client key and the existing authenticated RPCs. Preserve the exact V2 redirect URLs for confirmation, recovery, and Google. Leave the V1/localhost entries and Site URL in place. Connected agenda actions are on. Experimental hosted PDF stays disabled. Treat changes to settings, schema, or hosting as separately authorized maintenance.
- **Artifacts.** The academic APK is the inspected Batch 12A binary. There is no Android runtime source change requiring a rebuild since `24db977`. The earlier Batch 12A Web ZIP targets localhost. The final Web output is the Batch 12B static Vercel package with 74 verified output files. Build instructions are in the Batch 12A and 12B checkpoints. No rebuild was performed at closure.
- **Verification scope.** Hosted two-account isolation, physical-device Android and a full connected smoke on the exact APK remain unverified. Android Google sign-in is gated to Web. The final connected release uses document metadata. Local PDF rendering and preflight passed in separate Batch 05 tests, while final-package PDF preview and contextual theme switching were unverified. Signup previously landed in Spam. Android signing is for academic sideloads. Standard native Windows tests previously hit an MSVC/PDFium toolchain requirement. [Batch 05](FLUTTER_BATCH_05_CHECKPOINT.md) · [Batch 11](FLUTTER_BATCH_11_CHECKPOINT.md) · [Batch 12A](FLUTTER_BATCH_12A_CHECKPOINT.md)
- **Rollback.** Leave V1 intact. For later V2 deployments restore the last known-good deployment of the same V2 Vercel project. The initial V2 deployment has no previous V2 target. Limit distribution and seek approval before making a maintenance deployment or removing any V2 redirect. Never roll V2 into V1 as a rollback operation.
- **Submission.** Obtain approval for the fast-forward GitHub sync, confirm reviewer access, then upload the frozen package to the approved course channel. Use a confirmed synthetic account for the live demo. [Evidence summary](JOBTRAIL_V2_ACADEMIC_EVIDENCE.md)
