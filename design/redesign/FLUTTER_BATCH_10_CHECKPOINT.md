# Batch 10 · Minimal email authentication completion

**Code review complete. Reported signup mail delivery remains unverified.** Started clean in `C:/JobTrail/.build/flutter-v2-recovered-20261207-190510-299491` on `recovery/flutter-v2-baseline` at `fa8aeaa82d85ffdda2bdc682e17688e82d330b4d`. The academic priority remains database integration first, authentication email second and UI refinement last. Batch 09 CRUD was not repeated. [Academic roadmap](JOBTRAIL_V2_ACADEMIC_ROADMAP.md) · [Batch 09 evidence](FLUTTER_BATCH_09_CHECKPOINT.md)

| Flow | Status | Evidence |
| --- | --- | --- |
| Existing confirmed-account login, session restore and logout | PASS in Batch 09B | Connected Flutter and the approved synthetic account. No re-test in Batch 10. |
| Signup request | Reviewed in source | Validated form calls Supabase Flutter `signUp` with display name and explicit confirmation URL. The verification screen does not prove message delivery. No Batch 10 signup submitted. |
| Confirmation and resend | Historical localhost PASS, current delivery unverified | V1 Gmail SMTP QA on 27 November 2026 (build `53f23b8`) recorded delivered initial and resend mail, verification and authenticated Home. V2 still uses signup resend with the same confirmation target and acknowledges requests without claiming delivery. |
| Password recovery | Historical localhost PASS, current callback unverified | V1 recorded recovery mail, localhost return, password reset and login with the new password. Current code requests a recovery URL, checks callback type and requires a recovery session before password update. |
| Two-account hosted isolation | BLOCKED | No second approved synthetic session in Batch 09B. Local SQL evidence is separate. |

Sources: [Historical Gmail QA and callback entries](../../docs/AUTH_UI.md) · [Release origin contract](../../docs/FRONTEND_RELEASE.md) · [Auth provider](../../lib/screens/auth/supabase_auth_provider.dart) · [Auth configuration](../../lib/screens/auth/auth_configuration.dart).

## Finding

No application-side blocker for sending the signup request was identified. The V2 provider still uses the same signup, resend, recovery and callback paths as v1.2.0. The current local defines use `http://localhost:3000`. Flutter requests `http://localhost:3000/?auth=confirm` for signup/resend and `http://localhost:3000/?auth=recovery` for reset. Android declares matching `com.example.jobtrail://auth/confirm` and `/recovery` handlers. The configured app origin and callback purpose matter when a received link is opened. Neither source inspection nor the previous delivery pass verifies the current hosted allowlist, email template or Gmail relay.

The reported attempt has no recorded timestamp, sanitized Auth response, SMTP outcome or inbox evidence attached. A provider success response alone cannot establish delivery or prove a new account was created. Supabase can obscure duplicate signup outcomes for already-confirmed accounts, depending on project settings. Flutter maps HTTP 429 and documented email/request rate-limit errors, but none was recorded for this incident. Root cause remains **undetermined**. [Supabase signup behavior](https://supabase.com/docs/reference/dart/auth-signup) · [Redirect configuration](https://supabase.com/docs/guides/auth/redirect-urls) · [SMTP delivery and limits](https://supabase.com/docs/guides/auth/auth-smtp)

## One targeted manual check

1. Start with the original attempt if it used a controlled synthetic address and the timestamp can be identified. Match it in the Supabase dashboard Auth logs. Check only that address and time. Note the request status/error code and whether the synthetic account was already confirmed or pending. If there is no usable evidence for that attempt, submit **one** signup from the existing connected localhost app using a fresh email alias that the owner controls. Record the time in WIB. Check Inbox, Spam and any bounce or SMTP rejection visible to the owner. Avoid repeated resend requests.
2. Classify the same attempt. A missing request points to local form validation or connectivity. HTTP 429 points to a rate limit. A confirmed duplicate can explain an accepted response without a new confirmation email. An Auth/SMTP sending error points to the provider or relay. An accepted request with no message and no visible transport result leaves delivery unresolved. If mail arrives but the link fails, verify the callback origin, redirect allowlist, template destination and same browser profile before changing anything. Record only sanitized error codes, timestamps and the outcome. Exclude full links, tokens, message bodies and secrets.

No application change, analyzer rerun, signup/resend attempt, dashboard mutation or SMTP change was performed. Existing confirmation remains enabled according to the project contract and no settings were changed. Hosted PDF and new email notifications remain outside scope.

**Batch 11 recommendation:** Prepare the academic demo using the already verified confirmed account and persistence flows. If fresh signup is needed for the demo, close the one targeted email check first. Defer infrastructure changes and limit any UI refinement to issues that block the demo. Suggested commit `docs(auth): record Batch 10 signup confirmation investigation`.


## Owner follow-up | 8 December 2026

Following manual installation of the two branded auth templates, the owner reports that signup confirmation reached Gmail Spam, the link confirmed the account, and subsequent login succeeded. The owner also reports recovery email delivery and Gmail rendering. Recovery callback completion, primary Inbox placement for signup, and the cause of the original reported non-delivery remain unverified. [Batch 12B email checkpoint](FLUTTER_BATCH_12B_AUTH_EMAIL_CHECKPOINT.md)

## Closure evidence | 8 December 2026

The owner manually confirmed PASS for signup and email confirmation, password recovery, and Google Sign-In on the final HTTPS V2 deployment. This supersedes the previous pending status for those journeys. Previous Spam placement and the cause of the earlier non-delivery remain separate matters. [Final hosted evidence](FLUTTER_BATCH_12B_AUTH_EMAIL_CHECKPOINT.md)
