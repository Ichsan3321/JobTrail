# JobTrail authentication emails

Local candidates for the shared JobTrail Supabase project `ehzdmsdhdlqmicmwbnwh`. Only **Confirm sign up** and **Reset password** are proposed for the first hosted change. Signup resend shares the confirmation template. Production v1.2.0 and V2 use the same project, so these two edits would affect both. Local `supabase/config.toml` and its development settings stay independent of this package.

## Templates and dashboard mapping

In the Supabase dashboard, open **Authentication → Email Templates** for the exact project. [Official template documentation](https://supabase.com/docs/guides/auth/auth-email-templates)

| Dashboard section and template | HTML source | Subject | Proposed scope |
| --- | --- | --- | --- |
| Authentication emails · Confirm sign up | [confirmation.html](confirmation.html) | Selamat datang di JobTrail — konfirmasi email kamu | First rollout, includes signup resend |
| Authentication emails · Reset password | [recovery.html](recovery.html) | JobTrail — reset kata sandi kamu | First rollout |
| Authentication emails · Change email address | [email_change.html](email_change.html) | JobTrail — konfirmasi perubahan email | Optional |
| Authentication emails · Magic link or OTP | [magic_link.html](magic_link.html) | JobTrail — tautan masuk akun | Optional, standard link variant only |
| Authentication emails · Invite user | [invite.html](invite.html) | Undangan untuk bergabung dengan JobTrail | Optional |
| Authentication emails · Reauthentication | [reauthentication.html](reauthentication.html) | JobTrail — kode verifikasi akun | Optional, code in body |
| Security notifications · Password changed | [password_changed.html](password_changed.html) | JobTrail — kata sandi telah diubah | Optional |
| Security notifications · Email address changed | [email_changed.html](email_changed.html) | JobTrail — alamat email telah diubah | Optional |
| Security notifications · Sign-in method linked | [identity_linked.html](identity_linked.html) | JobTrail — metode masuk baru terhubung | Optional |
| Security notifications · Sign-in method removed | [identity_unlinked.html](identity_unlinked.html) | JobTrail — metode masuk dilepas | Optional |
| Security notifications · Phone number changed | [phone_changed.html](phone_changed.html) | JobTrail — nomor telepon telah diubah | Optional |
| Security notifications · Verification method added | [mfa_factor_enrolled.html](mfa_factor_enrolled.html) | JobTrail — metode verifikasi ditambahkan | Optional |
| Security notifications · Verification method removed | [mfa_factor_unenrolled.html](mfa_factor_unenrolled.html) | JobTrail — metode verifikasi dilepas | Optional |

[Machine-readable subject and dashboard mapping](subjects.json)

Optional candidates require evidence of an existing compatible project flow and separate approval of the exact template edit. The Flutter routes reviewed cover email/password signup, confirmation/resend, recovery and gated Google OAuth. The optional templates do not add screens or handlers. A normal Google sign-in has no separate notification. Account identity linking and unlinking are distinct provider events, and their notification switches are outside the proposed change. [Flutter auth contract](../../docs/AUTH_UI.md) · [Supabase notification types](https://supabase.com/docs/guides/auth/auth-email-templates)

## Template and brand contracts

- The supplied kit provides the table structure and HTML. The email palette uses the five owner-specified brand values from the released GSM and Flutter `AppColors`. The frozen V2 in-app semantic colors are separate. The app uses the local official PNG. No approved stable HTTPS image was established, so email uses the JobTrail text wordmark and the existing tagline. Poppins and Plus Jakarta Sans are local font preferences with Arial fallback. Templates include no external assets or trackers. [Released GSM](../../docs/GSM.md) · [Flutter tokens](../../lib/core/constants/app_tokens.dart) · [Auth brand](../../lib/screens/auth/auth_brand.dart)
- The standard link candidates use the Supabase-generated `{{ .ConfirmationURL }}` verbatim for the primary action and fallback. The app starts PKCE and accepts a callback `code` at the configured route before exchanging it for a session. The Batch 12A Web origin is `http://localhost:3000`, with `/?auth=confirm` and `/?auth=recovery`. Android expects `com.example.jobtrail://auth/confirm` and `com.example.jobtrail://auth/recovery`. On Web, finish the flow in the same browser profile and origin that requested the email. Recovery specifically requires a recovery session before it accepts a new password. [Auth configuration](../../lib/screens/auth/auth_configuration.dart) · [PKCE handler](../../lib/screens/auth/supabase_auth_provider.dart) · [Redirect URL documentation](https://supabase.com/docs/guides/auth/redirect-urls)
- The standalone reauthentication candidate uses `{{ .Token }}` in the body only. The sample code is illustrative. If the live magic-link entry uses OTP or doubles as another flow, keep that exact behavior. Preserve any existing change-email secure confirmation on old and new addresses and each generated link's role. The identity notifications use `{{ .Provider }}`. [Supabase template variables](https://supabase.com/docs/guides/auth/auth-email-templates)

## Local preview

To reproduce the local previews in the recovered worktree, run `python -B .dart_tool/batch12b-email-preview-generator.py .dart_tool/batch12b-email-preview` and open `.dart_tool/batch12b-email-preview/index.html` in a browser. The script checks the HTML structure, subjects, approved placeholders and links and renders local stand-ins. Preview links only point to a local fragment, and sample codes and addresses are fictitious. Use the actual HTML files from this folder when reviewing the proposed Supabase edits.

## Hosted application and rollback

The owner approved the two core subject/body pairs for project `ehzdmsdhdlqmicmwbnwh`. The live comparison and rollback snapshot are prerequisites to applying that approval. Leave the other entries and settings unchanged.

1. In the [project’s Email Templates dashboard](https://supabase.com/dashboard/project/ehzdmsdhdlqmicmwbnwh/auth/templates), verify the project reference. Before saving either entry, privately back up the exact subject, raw HTML, and default/custom state for **Confirm sign up** and **Reset password**. Confirm that each backup is readable and that you can restore both. Keep it outside Git. Record the current Site URL, relevant callback allowlist entries, confirmation policy, SMTP status, notification switches, and Google OAuth status without copying credentials.
2. Compare each live template with its approved HTML. Both approved files use `{{ .ConfirmationURL }}` for the button and fallback. If either live template depends on a custom `TokenHash` route, pasted OTP, different callback, or special verification logic, stop before saving either entry. A revised body would need review and approval. Check that the test environment's callback is already allowed. Leave SMTP, redirects, email confirmation, security notifications, and Google OAuth unchanged.
3. Paste the raw [confirmation.html](confirmation.html) and [recovery.html](recovery.html) and their exact subjects from the table into the two corresponding dashboard entries. Save each, then reload both entries and compare the saved subject, raw body and link variables with the source files. Treat this readback as evidence of the saved configuration only. If either save or readback fails, stop and revert any edit made during the attempt.
4. Run one signup with a fresh owner-controlled synthetic alias and one password recovery with an approved confirmed synthetic account. For each flow record request acceptance or a sanitized error, inbox or spam delivery, rendered subject/button/branding, and callback outcome as four separate results. Open the links in the same Web origin and browser profile that requested them, or return through the corresponding Android app callback. Confirmation should establish the expected session. Recovery should reach the recovery form and allow the synthetic account’s password to be updated. Omit passwords, full links and codes from notes. Avoid repeated requests or sending to real users. [Batch 10 delivery investigation](../../design/redesign/FLUTTER_BATCH_10_CHECKPOINT.md)
5. To roll back, restore the saved subject and raw body for each changed entry. Use the dashboard's default restore option if that was its recorded original state and verify the resulting subject and body against the private backup. Reload and read both entries back. Check that unrelated auth settings match the snapshot. If authorized, use one fresh synthetic request for the affected flow to verify future messages. Previously delivered messages retain their earlier content.
