# Flutter Batch 12B | Academic Vercel deployment preparation

**Closed for the academic release.** Feature freeze is active. The preparation and deployment sections retain their historical context.

## Target and source

| Item | Verified or proposed |
| --- | --- |
| Source | Clean at entry on `recovery/flutter-v2-baseline`, `89d30221d0516f6ec4b9771078609109a0fff599`. The subsequent working tree changes are checkpoint documentation only. |
| V1 | `https://jobtrail-its.vercel.app/` responded HTTP 200 with the Flutter JobTrail entry point. The existing locally linked project is `jobtrail-its` in `bem-f`. Leave it untouched. |
| Original proposal | `https://jobtrail-v2.vercel.app/` responded HTTP 200 and already serves a different site. A preliminary local compile for that hostname is explicitly marked DO NOT DEPLOY. |
| Proposed V2 | Scope `bem-f`, new project `jobtrail-v2-its`, production domain `https://jobtrail-v2-its.vercel.app`. Public probe returned 404 with `DEPLOYMENT_NOT_FOUND`, and the authenticated team project listing had no project of that name. The domain has not yet been assigned to this team. Confirm the exact assigned domain before deploying or adding redirects. |
| Vercel access | Existing signed-in CLI 68.0.0 worked for read-only checks in `bem-f`. The candidate folder is unlinked. |
| Supabase | Public Auth settings verified on `ehzdmsdhdlqmicmwbnwh`: email and Google are enabled, signup is enabled, and email auto-confirm is off. Current hosted allowlist and Google Console settings were unavailable through authenticated configuration tooling. |

## Authentication evidence and proposed redirects

The owner reports both branded email templates were saved manually. Gmail displayed recovery email as expected. Signup confirmation was delivered to Gmail Spam and its link worked, followed by successful login. Recovery callback completion remains unverified. The owner enabled Google locally with the explicit build flag and reports successful localhost authentication. These outcomes were not independently replayed. Batch 09B persisted CRUD evidence was reused. [Email checkpoint](FLUTTER_BATCH_12B_AUTH_EMAIL_CHECKPOINT.md) · [Batch 10](FLUTTER_BATCH_10_CHECKPOINT.md) · [Batch 09](FLUTTER_BATCH_09_CHECKPOINT.md)

After approval and exact hostname assignment, review the current allowlist in the Supabase dashboard. Add only these exact entries that are absent, leaving the existing Site URL, redirects, providers, templates, and SMTP untouched.

- `https://jobtrail-v2-its.vercel.app/?auth=confirm`
- `https://jobtrail-v2-its.vercel.app/?auth=recovery`
- `https://jobtrail-v2-its.vercel.app/?auth=google`

Flutter uses the Supabase-mediated Google redirect, so Google's OAuth client continues to receive `https://ehzdmsdhdlqmicmwbnwh.supabase.co/auth/v1/callback`. The return URL to JobTrail belongs on the Supabase allowlist. No Google Cloud changes are proposed for this flow. The app does not load Google's JavaScript sign-in SDK, so its SDK origin configuration is outside this deployment. If the approved synthetic Google account encounters a consent or audience restriction, record the exact failure before proposing any Google settings change. [Flutter auth contract](../../docs/AUTH_UI.md) · [Supabase Google provider](https://supabase.com/docs/guides/auth/social-sign-in/auth-google) · [Supabase redirects](https://supabase.com/docs/guides/auth/redirect-urls)

Android Google sign-in is gated off by the Flutter code even when the flag is true. The Batch 12A APK registers only email confirmation and recovery deep links and was not rebuilt. Keep email/password for the Android demo. [Auth configuration](../../lib/screens/auth/auth_configuration.dart) · [Batch 12A](FLUTTER_BATCH_12A_CHECKPOINT.md)

## Exact local build and Vercel package

Run from the recovered V2 worktree. The ignored JSON supplies the authorized public credentials. The explicit flags override its localhost origin and Google flag. No private config or signing material is packaged.

```powershell
$release = 'C:/JobTrail/.build/jobtrail-v2-its-academic-12b-20261208'
flutter --suppress-analytics build web --release --no-pub --base-href / --no-web-resources-cdn --no-wasm-dry-run --target=lib/main.dart --dart-define-from-file=C:/JobTrail/.env.jobtrail.json --dart-define=JOBTRAIL_AUTH_MODE=supabase --dart-define=JOBTRAIL_GOOGLE_OAUTH_ENABLED=true --dart-define=JOBTRAIL_WEB_ORIGIN=https://jobtrail-v2-its.vercel.app --dart-define=JOBTRAIL_ENABLE_CONNECTED_AGENDA_ACTIONS=true --dart-define=JOBTRAIL_EXPERIMENTAL_CLOUD_PDF=false --dart-define=JOBTRAIL_V2_MONTH_CALENDAR=true --output="$release/.vercel/output/static"
```

Build passed. The prebuilt package is `C:/JobTrail/.build/jobtrail-v2-its-academic-12b-20261208`. The checked-in app source was unchanged. The compiled bundle contains the exact proposed HTTPS origin, existing Supabase public configuration and Google action. SHA-256 for `main.dart.js` is `7c1641fae7eb00d3775a6a2dd76060ac9a1ae031d1ec5932d2f8aa612b620611`. The package manifest covers 74 deployable files.

`.vercel/output/config.json` uses the existing V1 static routing structure in Build Output API v3 format. Root serves `index.html`, static assets resolve through the filesystem, and headers specify cache revalidation and `Referrer-Policy: no-referrer`. Loopback static delivery returned 200 for root, the three inert callback query paths, and Flutter bootstrap. Hosted routing, browser login and the real callback exchange remain pending. [Vercel Build Output configuration](https://vercel.com/docs/build-output-api/configuration)

## Deploy, smoke and rollback after approval

1. Confirm that `bem-f` can create the separate `jobtrail-v2-its` project under its current approved plan. Add it without a Git integration for this prebuilt upload. Confirm the exact HTTPS domain allocation. If Vercel assigns a different domain, stop for approval and build again for that origin before touching Supabase.
2. Add only the approved missing exact Supabase redirect entries. Do not change the existing V1 project or its redirects.
3. Link and deploy the prepared local directory. Verify the generated link shows the new project before running deploy. The `--prod` target is the new V2 project's primary domain.

```powershell
$release = 'C:/JobTrail/.build/jobtrail-v2-its-academic-12b-20261208'
$vercel = 'C:/JobTrail/.build/vercel-cli/node_modules/vercel/dist/vc.js'
Set-Location -LiteralPath $release
node $vercel link --project jobtrail-v2-its --scope bem-f
node $vercel deploy --prebuilt --prod --scope bem-f
```

4. Record the V2 deployment ID and the assigned domain. At the exact HTTPS origin, verify launch, a confirmed synthetic password login, Google sign-in and callback, connected Home, and the five tabs. Create one uniquely labeled synthetic application, reload and confirm it persisted, then remove only that record. Do not replay the full CRUD suite. Read-only root/callback and asset checks should verify Vercel's response headers. Recovery completion is a separate open auth check.
5. If a later V2 deployment fails, roll back to the previous known-good deployment of the **same V2 project** using Vercel's rollback control, then verify its hostname and startup. On the first deployment there is no previous V2 artifact. Stop distributing its URL and replace that V2 project’s active deployment with a static maintenance page if needed under the rollback approval. If retiring the V2 demo, remove only the exact redirect entries added for it under separate authorization. Leave V1 and shared settings in place. [Vercel prebuilt deployment](https://vercel.com/docs/cli/deploy) · [Vercel rollback](https://vercel.com/docs/deployments/rollback-production-deployment)

**Approval requested:** Create and deploy only `bem-f/jobtrail-v2-its` at `https://jobtrail-v2-its.vercel.app` from the exact SHA above, and permit up to the three exact missing Supabase redirect entries. No Google Cloud change is requested.


## Approved deployment | 8 December 2026

**Deployed to the approved academic hostname.** Vercel verified the exact domain assignment and the owner `bem-f` before upload. The first V2 deployment is `dpl_2xm3Uwt6ZD3XRBuXLxqM17syZXiD`, READY, on project `prj_7AA5aUfChjhOxi78YLdBzwOBwkpV`. Vercel deployment metadata matched `recovery/flutter-v2-baseline` and `89d30221d0516f6ec4b9771078609109a0fff599`. The upload used the approved locally compiled artifact. [Hosted V2](https://jobtrail-v2-its.vercel.app/) · [Vercel deployment](https://vercel.com/bem-f/jobtrail-v2-its/2xm3Uwt6ZD3XRBuXLxqM17syZXiD)

### Security and configuration

- Preflight matched all 74 SHA-256 manifest entries. The scan identified only the expected Supabase publishable client key. It found no service-role or other private JWT, recognized credential pattern, private key file, source map, or private configured environment value in the deployable tree. This was a scoped artifact scan.
- Served `main.dart.js` matched SHA-256 `7c1641fae7eb00d3775a6a2dd76060ac9a1ae031d1ec5932d2f8aa612b620611`. Served root and callback page responses, manifest version, and bootstrap were also byte-compared with the local build. The complete manifest and signed-out evidence are under `C:/JobTrail/.build/jobtrail-v2-its-academic-12b-20261208`.
- Created only the approved V2 Vercel project and deployed to its verified default domain. The linked artifact folder is ignored and separate from tracked source. No V1 or unrelated Vercel project was changed.
- **Supabase redirect configuration PASS (owner-verified dashboard).** The owner added and verified all three approved V2 entries and reports 11 total redirects. The existing Site URL, V1 and localhost redirects, and Android deep links remain in place. No Google Cloud change was made. The agent did not access the authenticated dashboard or change Supabase configuration.

### Hosted QA matrix

| Check | Result | Evidence or blocker |
| --- | --- | --- |
| V2 HTTPS availability and launch | PASS | Public 200, actual Flutter sign-in rendered. |
| Hosted root, callback query delivery, and headers | PASS | Root and three inert callback URLs returned the exact packaged index without a redirect. Cache revalidation and no-referrer headers were present. This validates transport and routing. |
| Public signup and recovery entry navigation | PASS | Opened both forms from hosted sign-in at 393 × 852. No requests were submitted. |
| Synthetic email/password login | PASS | The owner entered credentials in the dedicated hosted browser. The agent observed authenticated Home and a successful snapshot on refresh. |
| Signup and email confirmation on V2 HTTPS | PASS (owner-confirmed) | Owner manually verified the flow. Previous Spam placement remains a limitation. Current inbox placement was not separately reported. |
| Forgot Password and recovery on V2 HTTPS | PASS (owner-confirmed) | Owner manually confirmed the hosted recovery flow passed. No repeat test at closure. |
| Google OAuth return on hosted HTTPS | PASS (owner-confirmed) | Owner manually verified hosted Google Sign-In. The agent previously observed the control on mobile and desktop. |
| Connected Home and five-tab navigation | PASS | Observed Home, Board, Schedule, Documents, and Statistics on hosted V2. |
| Session persistence after refresh | PASS | Reload returned to authenticated Home and the app re-fetched an HTTP 200 database snapshot. |
| Create, reload, retrieve and delete exact synthetic record | PASS | Created `PT QA JobTrail 12B D3F9` through Flutter, retrieved it after reload at revision 1 with status Applied, and opened Detail. Fixture ID: 3952c1db-2f20-4f91-974d-9242223e0d95. Deleted only that fixture. A second authenticated HTTP 200 snapshot excluded the fixture and the total returned from 20 to the prior 19. |
| Responsive layout, desktop and mobile sign-in | PASS | Reviewed screenshots at 1440 × 900 and 393 × 852 with no horizontal document overflow. |
| Responsive layout, authenticated screens | PASS | Connected Home at 1440 x 900 and all five tab destinations at 393 x 852. No horizontal document overflow in the measured connected mobile shell. |
| V1 availability and signed-out regression smoke | PASS | Existing public V1 responded 200 and opened its original sign-in UI after splash. The unrelated original V2 hostname also remained available. |
| V1 authenticated regression | NOT TESTED | The protected existing V1 deployment was left untouched. No authenticated V1 flow was exercised. |

## Final engineering closure | 8 December 2026

The owner confirmed the remaining three hosted authentication journeys. These results are independent of the agent's observed login and reload checks. Public availability was rechecked on V1 and V2, and the 74 local Web output checksums matched again. The Batch 12A APK hash and signature match the recorded build. Flutter, Android, Web, assets and dependency files have no later changes requiring a rebuild.

Batch 12B and the academic engineering roadmap are closed under feature freeze. Hosted two-account isolation, connected Android acceptance on the exact APK, physical-device QA, native Windows and authenticated V1 regression remain outside verified coverage. The initial deployment has no prior V2 rollback target. Preserve V1 and follow the handoff for V2 rollback.

GitHub V2 was read directly and matched the local tracking ref at 0b39bb994addcbb84f83482a766621934342dfdc. Synchronize the local closure commit to the academic V2 branch only after owner approval using a normal fast-forward push. [Academic release handoff](JOBTRAIL_V2_ACADEMIC_RELEASE_NOTES.md)
