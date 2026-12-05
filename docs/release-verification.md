# LingoForge Release Verification

How to verify a CI build of LingoForge (current code version: **1.5.0+8**)
before treating its APKs as installable updates. This document contains no
secrets and no secret values.

## What CI produces

The workflow in `.github/workflows/build-apk.yml` (pushes to `main` and
manual dispatch) generates the Android/web scaffold — `android/` is not
checked into the repo by design — patches the manifest (label
**LingoForge**, microphone/notification permissions, speech-recognition
query, scheduled-notification receivers), installs and registers the
home-screen widget from `ci/widget/`, enables Gradle core library
desugaring, then runs `flutter pub get`, launcher-icon generation,
`flutter analyze`, and `flutter test` as hard gates.

It then builds release APKs split per ABI and signs each one, uploading a
single workflow artifact named `lingoforge-release-apks` containing:

| File | ABI |
| --- | --- |
| `app-armeabi-v7a-release-signed.apk` | 32-bit ARM |
| `app-arm64-v8a-release-signed.apk` | 64-bit ARM (most current phones) |
| `app-x86_64-release-signed.apk` | 64-bit x86 (emulators / rare devices) |
| `SHA256SUMS.txt` | SHA-256 checksums of the three signed APKs |

A green workflow run plus this artifact is a **build**, not a published
release. Publishing (for example a GitHub Release or store upload) is a
separate, explicitly authorized step.

## Checks CI already enforces (build fails otherwise)

- Widget sources exist in `ci/widget/` and keep their contract: package
  `com.example.lingoforge_flutter`, shared-preferences key
  `flutter.lf_widget_word`, and opening `MainActivity`.
- Widget files are installed into the generated scaffold byte-identical to
  the checked-in sources, and the `TodaysWordWidget` receiver is registered
  in the manifest with the `APPWIDGET_UPDATE` action and the
  `@xml/todays_word_widget_info` provider meta-data.
- Manifest app label is exactly `LingoForge`; `RECORD_AUDIO`,
  `POST_NOTIFICATIONS`, and `RECEIVE_BOOT_COMPLETED` permissions, the speech
  `RecognitionService` query, and both flutter_local_notifications receivers
  are present.
- `applicationId` is exactly `com.example.lingoforge_flutter`.
- Core library desugaring is present in the app Gradle file.
- `flutter analyze` and `flutter test` pass (no `continue-on-error`).
- All three expected split-per-ABI APKs exist before signing; each signed
  APK exists, is non-empty, and passes `apksigner verify --print-certs`.
- `SHA256SUMS.txt` is generated from the signed APKs, and artifact upload
  fails if any expected file is missing (`if-no-files-found: error`).

## Verifying a downloaded artifact

1. Download the `lingoforge-release-apks` artifact from the workflow run and
   unzip it.
2. Confirm all four files above are present.
3. Verify checksums from inside the unzipped folder:

   ```bash
   sha256sum -c SHA256SUMS.txt
   ```

   Every line must report `OK`. A mismatch means the file was corrupted or
   replaced — do not install it; re-download or rebuild.
4. Verify the signature of the APK you will install (Android SDK
   build-tools required):

   ```bash
   apksigner verify --print-certs app-arm64-v8a-release-signed.apk
   ```

   It must exit successfully and print the signer certificate. Compare the
   certificate SHA-256 digest with the digest printed in the CI run's
   "Sign APKs with release key and verify" step (and with previous known
   builds): it must be identical every time.
5. Optionally confirm identity fields with `aapt2 dump badging <apk>`:
   package name `com.example.lingoforge_flutter`, version name `1.5.0`,
   version code `8`, and application label `LingoForge`.
6. Install the APK matching the device ABI (usually `arm64-v8a`) over the
   existing app. Because the applicationId and signing identity are
   preserved, Android should accept it as an update and keep app data. If
   Android reports a signature conflict, stop — that indicates the signing
   identity changed, which must never happen silently.

## Signing identity preservation

- Signing uses the project's existing release key, supplied to CI only via
  the GitHub Secrets `KEYSTORE_B64` and `KEYSTORE_PASSWORD`. Their values
  must never be printed in logs, committed, or copied into documents
  (including this one).
- The workflow fails clearly if either secret is missing or the decoded
  keystore is empty; it never falls back to a debug or ephemeral key.
- Do not rotate or replace the release key as part of routine work: a
  different key cannot update existing installs. Any signing change needs
  explicit authorization and a migration plan.
- The certificate digest printed by `apksigner verify --print-certs` in CI
  is the public fingerprint to compare across builds; recording that public
  digest is safe, recording key material or passwords is not.

## Limits of local verification

- The remote CI workflow cannot be executed locally: scaffold generation,
  manifest/Gradle patching, widget installation, split-per-ABI release
  build, signing from GitHub Secrets, `apksigner verify`, checksum
  generation, and artifact upload are only proven by an actual GitHub
  Actions run after an authorized push.
- Locally, only static checks are possible without pushing: YAML syntax of
  the workflow, `flutter analyze` / `flutter test` on the Dart code, and
  reviewing the patch/verification scripts. These do not prove the Android
  (Kotlin/widget) build or signing steps succeed.
- A locally generated scaffold (`flutter create`) lacks the CI patches, so a
  local debug build does not verify the widget, notification receivers, app
  label, or desugaring.
- Device behavior (widget rendering/update, notifications, speech
  recognition, install-over-previous-version) still needs a real-device
  check with a CI-built signed APK.
