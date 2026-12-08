# Flutter Batch 12A | Academic release packaging

**Source.** Recovered V2 worktree on `recovery/flutter-v2-baseline`, clean at entry on `24db9774943acc26bfd89d8ef113b9feb90b7de4`. This includes the Batch 11 UI implementation `730f99c`. The local remote-tracking reference `origin/redesign/flutter-v2` resolved to `0b39bb994addcbb84f83482a766621934342dfdc`. The stable release tag and candidate both use `1.2.0+3`. The academic V2 name identifies the package separately. No version/tag change was made.

## Release preflight

- The connected entry point is `lib/main.dart`. Both builds use the existing public client configuration for the authorized Supabase project `ehzdmsdhdlqmicmwbnwh`, with connected agenda actions and the existing V2 month calendar enabled. Experimental hosted PDF and Google OAuth are disabled. The local config file and signing-key material stay outside the package.
- Android uses the existing `JobTrail` display name, `com.example.jobtrail` application ID, mipmap launcher icon, launch theme, Internet permission, and confirmation and recovery deep-link declarations. Release configuration uses the existing debug signer for the sideloadable academic demo.
- Web uses the root base path, bundled CanvasKit, and the existing icon and manifest assets. Its compiled callback origin is `http://localhost:3000` with `/?auth=confirm` and `/?auth=recovery`. Android uses `com.example.jobtrail://auth/confirm` and `com.example.jobtrail://auth/recovery`.
- Flutter 3.47.9 and Dart 3.13.7 used locked dependencies with the existing package cache. Android uses the installed SDK, Android Studio JBR 25.0.4 and Gradle 9.3.1. The first Android build hit an NDK 28 linker failure in `jni`. The local Gradle init script at `.dart_tool/batch12a-android-ndk.gradle` selects installed NDK 30.0.16248370. This build-only override avoids changes to the app ID, source Gradle configuration and signing configuration. The subsequent all-ABI build reached Dart AOT, where the 32-bit ARM snapshot write failed. The next attempt targets ARM64 and x86-64.

## Existing evidence and limits

Batch 09B verified the actual connected CRUD path with an approved synthetic account. Batch 10 left signup confirmation delivery unresolved. Batch 11 recorded zero analyzer errors, zero warnings and four informational lints, and a successful offline Web build. These results were carried forward without rerunning database tests, Figma inspection or the analyzer. Hosted two-account isolation, Windows native tests with MSVC, full local PDF preview and contextual theme switching remain outside the verification completed here. Hosted private PDF stays disabled. [Batch 08](FLUTTER_BATCH_08_CHECKPOINT.md) · [Batch 09](FLUTTER_BATCH_09_CHECKPOINT.md) · [Batch 10](FLUTTER_BATCH_10_CHECKPOINT.md) · [Batch 11](FLUTTER_BATCH_11_CHECKPOINT.md)


## Connected Web release

`flutter --suppress-analytics build web --release --no-pub --no-web-resources-cdn --no-wasm-dry-run --target=lib/main.dart --dart-define-from-file=C:/JobTrail/.env.jobtrail.json --dart-define=JOBTRAIL_ENABLE_CONNECTED_AGENDA_ACTIONS=true --dart-define=JOBTRAIL_EXPERIMENTAL_CLOUD_PDF=false --dart-define=JOBTRAIL_V2_MONTH_CALENDAR=true` completed with exit code 0. Output `build/web`. The academic package contains the `web/` directory and `JobTrail-V2-academic-web-1.2.0-build3.zip`. ZIP integrity and byte-for-byte correspondence with all 73 packaged files passed. The ZIP is 17,470,969 bytes. SHA-256 `a994ad47484f334792cddbb4ef3aa72239d8caebb8a0e00ab1251a72ff1d5120`.

The static server at `http://localhost:3000/` returned HTTP 200. Fresh headless Chrome rendered JobTrail sign-in and opened the registration form from the sign-in link at 393 × 852. Evidence is in `evidence/web-sign-in.png` and `evidence/web-registration.png` in the package. The compiled bundle contained the expected Supabase host and localhost callback origin. No live auth action was submitted.


## Connected Android release

Gradle `assembleRelease` passed after the installed NDK and ABI filters were set through the ignored init script. The final invocation used `-Ptarget-platform=android-arm64,android-x64`, `-Pdisable-abi-filtering=true`, `-Ptarget=lib/main.dart`, and the same dart-defines as Web, UTF-8/Base64-encoded individually for Gradle. The init script limits APK native packaging to `arm64-v8a` and `x86_64`. Both packaged architectures contain the Flutter engine and compiled application and were checked against the expected Supabase URL and public client key without printing the key. The APK has min SDK 24 and target SDK 36.

The first install exposed an account-service startup failure. The ignored Android plugin registrant was missing, including SharedPreferences and App Links. Running `flutter --suppress-analytics pub get --offline` with `FLUTTER_WINDOWS=false` in that shell restored native registration from the locked dependencies. The final APK was then rebuilt, installed, and cold-launched on the read-only Android API 37.0 x86-64 emulator. It rendered the signed-out screen. Only generated files required recovery. No tracked implementation, dependency, or signing changes were needed. Package evidence includes `evidence/android-package.txt`, `evidence/android-signature.txt`, and `evidence/android-sign-in.png`.

- Build output `build/app/outputs/apk/release/app-release.apk`.
- Packaged file `JobTrail-V2-academic-android-1.2.0-build3.apk`, 56,302,066 bytes, version name 1.2.0, version code 3.
- `apksigner verify` confirmed APK Signature Scheme v2 with one Android Debug certificate. This is suitable for sideloading on a compatible test device. An existing install signed by a different certificate needs a separate test device or profile.
- SHA-256 `a85928a6a71d88ebe0c15fb4e3a0e48610187cfb3f76f3a0104be350eeb53fc2`.

## Package and Batch 12B gate

**Batch 12A packaging complete.** The package is at `C:/JobTrail/.build/jobtrail-v2-academic-12a-20261208`, outside the tracked source tree. It contains the APK, connected Web directory and ZIP, `SHA256SUMS.txt`, installation instructions, release notes, and startup evidence. Signed-out startup passed on both packaged targets. The exact artifacts still need confirmed-account login, connected Home loading, the five-tab and Account theme smoke, and, if part of the demo, local synthetic PDF preview. Physical Android, current email delivery and callbacks, and hosted two-account isolation remain unverified. Prior Batch 09B CRUD evidence is separate.

Batch 12B can prepare the academic Web deployment after approval of the exact HTTPS hostname. Rebuild for that origin, verify its existing auth redirect compatibility with the project owner, then smoke the resulting artifact with the approved confirmed synthetic account. Neither the localhost ZIP nor the debug-signed APK carries production release approval. No hosting, Supabase configuration, production signing or Git remote changes were made. [Existing release procedure](../../docs/FRONTEND_RELEASE.md)

