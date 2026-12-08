# Flutter Batch 12B preparation | Branded authentication email

**Local design and HTML ready. Hosted approval and application status are recorded below.** The recovered worktree was clean on `recovery/flutter-v2-baseline` at `e981509` before preparation. The supplied JobTrail Auth Email Kit was treated as a design input. Reviewed the existing auth provider and callback routes, released Flutter tokens, V2 GSM, official app mark usage, and Batch 10–12A evidence. Current hosted template bodies, settings, and notification switches were outside the locally verified evidence.

- Prepared 13 Indonesian HTML candidates, subject mapping, preview generator, and exact dashboard and rollback instructions. First rollout proposal covers only Confirm sign up (including resend) and Reset password. Other entries remain conditional on existing project support and separate approval. [Template inventory and runbook](../../supabase/templates/README.md)
- Preserved the standard link and reauthentication code semantics described in the checked-in implementation and Supabase documentation. The required hosted read-only comparison protects any existing custom token, OTP, or verification routes before a write. Existing Flutter and Supabase CLI configuration are unchanged.
- Used the requested five email brand colors and text-only wordmark. No approved stable HTTPS source for the official mark was established.
- Local structural and placeholder validation passed on 13 templates. Headless Chrome passed all 39 template and viewport combinations at 320, 393 and 900 CSS pixels. Long fake links wrapped without horizontal overflow. Action buttons measured 52 CSS pixels. Representative color contrast measured 7.28:1 for white on the Primary Dark button, 14.14:1 for the white wordmark on Navy, and 5.57:1 for secondary text on Background. The browser run checked local HTML, with inbox clients and hosted Supabase rendering still unverified.
- Generated preview index and sample screenshots in `.dart_tool/batch12b-email-preview/`, with measurements in `browser-results.json`. No Flutter build was needed. No hosted reads, saves, test emails or callback actions were performed. The existing email-delivery issue remains unresolved. [Batch 10](FLUTTER_BATCH_10_CHECKPOINT.md) · [Batch 11](FLUTTER_BATCH_11_CHECKPOINT.md) · [Batch 12A](FLUTTER_BATCH_12A_CHECKPOINT.md)

## Hosted application attempt | 8 December 2026

**Owner approved the two exact subject/body pairs. Hosted application is blocked by unavailable authenticated configuration access.** No Supabase management connector, Supabase CLI login, or management credential was available to this session through authorized tooling. No credential extraction or authentication bypass was attempted. The live templates and default/custom state could therefore not be read, backed up, or compared. Neither entry was saved. Hosted settings were left untouched.

Source comparison against the released `v1.2.0` tag (`d55b3e6`) found identical V1 and V2 auth configuration source. Both providers start PKCE, pass the confirmation redirect on signup and resend, pass the recovery redirect on password reset, and exchange the callback code with a recovery-type check. Both approved bodies use the generated `{{ .ConfirmationURL }}` for the action and fallback. This is compatible with the standard Supabase link contract. The live project’s use of that contract remains unverified.

| Verification | Signup confirmation | Password recovery |
| --- | --- | --- |
| Live template inspection and private rollback backup | BLOCKED | BLOCKED |
| Hosted save and readback | BLOCKED | BLOCKED |
| Synthetic request and inbox delivery | NOT RUN | NOT RUN |
| Actual inbox rendering | NOT RUN | NOT RUN |
| Authentication callback | NOT RUN | NOT RUN |

The exact approved HTML, subjects, and consolidated owner dashboard instructions are in the [template runbook](../../supabase/templates/README.md#hosted-application-and-rollback). The owner can now inspect and back up both live entries, compare their token semantics, apply the two approved edits only if they match, and run one synthetic attempt per flow. If a save cannot be read back or a previously working callback breaks, restore the backed-up values and original default/custom state as documented. The 39 prior local preview cases were reused. No Flutter changes, rebuilds or deployments were made.

## Owner follow-up | 8 December 2026

The owner reports that both approved branded templates were saved manually in Supabase. Signup confirmation reached Gmail Spam, the confirmation link worked, and the account could subsequently log in. Recovery email reached Gmail and rendered as expected. Password reset callback completion remains unverified. These are owner-reported outcomes. This session did not inspect the live template bodies, their backup, or either inbox. The earlier rows record what the agent could verify before the owner's manual update.

The owner also reports that Google Sign-In was initially disabled on localhost because the local defines omitted `JOBTRAIL_GOOGLE_OAUTH_ENABLED`. With the flag explicitly set to `true`, Google authentication succeeded on localhost. The current application exposes Google sign-in only on Web when the configured origin matches. Android Google sign-in remains unsupported in the packaged app and was not tested. [Batch 12B deployment preparation](FLUTTER_BATCH_12B_CHECKPOINT.md)

## Hosted V2 deployment follow-up | 8 December 2026

The approved branded templates remained in place during V2 publication. Vercel served the expected login build and the three callback query routes. The work session could not modify or read back the Supabase redirect allowlist. The owner reports adding and verifying exactly the three authorized V2 entries, with 11 total redirects. Existing Site URL, V1 and localhost redirects, and Android deep links remain in place. No Google Cloud change was made. Redirect configuration is PASS on owner dashboard evidence. Hosted email delivery, Gmail rendering at this origin, and actual callback outcomes are pending owner evidence. Earlier Gmail and localhost results remain owner-reported historical evidence. [Deployment QA matrix](FLUTTER_BATCH_12B_CHECKPOINT.md#hosted-qa-matrix)

## Owner-confirmed final hosted verification | 8 December 2026

The owner confirmed PASS on hosted V2 HTTPS for signup and email confirmation, Forgot Password and recovery, and Google Sign-In. Hosted email/password login and session refresh had separate agent-observed evidence. No tests were repeated at engineering closure. Previous Gmail Spam placement and recovery rendering remain historical owner evidence. The owner did not separately report inbox placement or appearance for this final hosted run. [Final deployment QA matrix](FLUTTER_BATCH_12B_CHECKPOINT.md#hosted-qa-matrix)
