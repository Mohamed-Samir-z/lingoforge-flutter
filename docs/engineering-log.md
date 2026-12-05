# LingoForge v1.5 Engineering Log

## Baseline audit — 2026-12-05

- Local project: `~/workspace/lingoforge-flutter-src`; it is **not** a local Git repository, so branch/commit cannot be read locally. Parent-verified GitHub `main` head: `68c1b410e8b92f87ac7764dd4b8ac4e3b2016313`.
- Starting version: `1.4.1+7`; target: `1.5.0+8`.
- Pre-work baseline copy: `~/workspace/lingoforge-v141-baseline-2026-12-05`. Verified clean `diff -qr` excluding `build/` and `.dart_tool/` before edits.
- Toolchain: Flutter 3.24.5, Dart 3.5.4, DevTools 2.37.3 (`~/workspace/flutter-sdk/bin/flutter`).
- Baseline verification run locally on 2026-12-05:
  - `flutter pub get`: succeeded; 64 packages have newer versions incompatible with current constraints.
  - `flutter analyze`: `No issues found!`
  - `flutter test`: **31/31 passed**.
  - Prior diagnostic widget test (review copy only) reproduced Dictionary `Null check operator used on a null value`.
- Structure: `lib/` data/models/services/screens/widgets/l10n, one existing test file, Cairo fonts, sound assets, icon asset, `ci/widget/` Android widget sources, one GitHub Actions workflow. No checked-in `android/` or `web/` scaffold by design; CI generates them.
- Direct dependencies from `pubspec.yaml`: http ^1.2.2, shared_preferences ^2.3.2, flutter_tts 3.8.5, audioplayers 5.2.1, speech_to_text 6.6.0, flutter_local_notifications 17.2.4, timezone 0.9.4, share_plus 10.1.4; dev: flutter_lints ^4.0.0, flutter_launcher_icons ^0.14.1. Lockfile is present and retained.
- Application ID to preserve: `com.example.lingoforge_flutter` (widget package and generated scaffold identity). Signing identity must not change; no secrets are recorded here.
- Android permissions patched by local workflow: `RECORD_AUDIO`, `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, plus speech-recognition `<queries>` and scheduled-notification receivers.
- Widget: `ci/widget/TodaysWordWidget.kt` reads `flutter.lf_widget_word`, opens `MainActivity`, update period 30 minutes. Local workflow at baseline does not install it; parent verified the remote workflow does. Local workflow will be synchronized without pushing.
- Storage: SharedPreferences keys spread across progress, SRS, dictionary library, badges, settings, reminders, widget. Baseline has no explicit storage schema/migration layer.
- Preservation constraints: all 8 games, 1,557 vocabulary entries, 120 phrases, 90 expressions, progress/XP/Points/badges/SRS/favorites/history, Lingo identity, Cairo/Material 3, English default with Arabic, 24-question placement, four tabs, offline core, widget, application ID and signing identity. No new games/accounts/cloud/subscriptions/paid iOS work. No push, release, or APK publication authorized.

## Phase log

### Phase 0 — audit

- Read the complete v1.4.1 evaluation report and verified baseline source/toolchain/test state above.
- No application code changed in this phase.
- Next: Priority 1 Dictionary, backup/restore, and storage safety.

### Priority 1 — Dictionary, backup/restore, storage safety

- Dictionary rebuilt around explicit mutually exclusive states: initial, favorites, history, loading, local result, online result, empty, error. Result widgets receive non-null data; the reproduced null-check crash is covered by regression tests.
- Dictionary service: injectable HTTP client for tests, defensive JSON parsing, UTF-8 body decoding, bounded LRU caches (50) and bounded negative cache. Favorites/history and built-in offline lookup preserved.
- Backup format v2 with validated import of valid v1.4.1/v1 backups. Full validation before writes: app/appId, supported version, field types/ranges/dates/nested JSON; unknown fields rejected. Settings preview/confirmation, recovery copy, rollback on write failure, reversible recovery restore. Failed validation does not touch progress or write recovery. Reminder preference intentionally excluded from backup to avoid implying scheduling; language/theme/sound/onboarded, dictionary library, seen badges, SRS, weekly goal and progress included in v2.
- Storage: defensive per-key UserProgress reads, stale nullable level/day removal, schema version/migration marker, non-throwing save result. SRS repairs individual corrupt cards instead of all-or-nothing loss. Dictionary library, weekly goal and badges read defensively. Startup language/theme/progress failures no longer prevent launch; recovery UI offers retry, recovery restore, or explicitly confirmed fresh start. Badge dialog deferred until Home is stable and seen state is marked only after presentation.
- Tests: `test/dictionary_backup_storage_test.dart` covers dictionary states/parsing/caches, backup validation/import/recovery, storage corruption/migration/SRS/badges.

### Priority 2 — Games, progress sync, notifications, speech

- Added pure `lib/utils/game_logic.dart` for unique meaning/word options: normalized text, target-meaning and shared-alternative exclusion, duplicate distractor removal, category/POS/CEFR preference with safe fallback. Applied to Speed, Daily, Meaning, Guess, Sentence and True/False.
- Guess no longer fetches network audio automatically; audio is requested only from the listen action, with loading/failure feedback and stale-result token.
- Sentence hides the complete inflected token (no `______s`) and accepts the displayed/base form appropriately. Scramble displayed text always differs from the answer, including repeated letters; reward decreases with wrong attempts.
- Hangman touch targets are 48dp and best score is now a session score rather than cumulative wins. True/False reward reduced and no longer marks a word learned from a 50/50 answer. Guess free-typing earns more than multiple choice. Rapid-tap/double-submit guards and stale-async tokens added across games.
- My Words review: double-tap guard, forgotten word returns once later in the same session, 20-card session cap with remaining cards still due, `ListView.builder`, cached index/memoization.
- Pronunciation: session token + word identity rejects stale speech results/errors; recording stops on transition/dispose; one correct attempt still marks learned; listen remains disabled while recording; UI states this is a simple recognition check, not professional assessment.
- Notifications: explicit `ReminderStatus`/`ReminderResult`; permission denial is not saved as enabled; temporary scheduling failure preserves preference and Settings explains actual state. Timezone inference improved for Egypt and fractional offsets; documented limitation remains because current packages do not expose the device IANA zone name without a new dependency.
- TTS returns explicit results, checks English availability/voice where possible, prevents overlap with generation tokens, stops on dispose, and falls back from audio URL to device speech. Sound errors are recorded instead of silently swallowed.
- Tests: `test/games_logic_test.dart` and notification/TTS logic tests in `test/accessibility_notifications_test.dart`.

### Priority 3 — Vocabulary, placement, SRS/XP/badges

- Preserved 1,557 words, 120 phrases and 90 expressions. Duplicate Arabic meaning groups reduced from 31 groups/63 words to zero through contextual Egyptian qualifiers, including tired/snake, cup/glass, office/desk, bicycle/bike/wheel, apologise/apologize and hardly/scarcely. No entries merged/deleted and no CEFR levels changed without external evidence. `bed` now has two clues; every word has two clues. Content changes are detailed in the final report.
- Placement remains 24 mixed questions with retake cancel and no Arabic translation above type-the-word questions. Added explicit “I don't know”: no points, same denominator as a wrong answer, no extra penalty and no answer reveal. Result/share copy calls the level an internal estimate, not an official CEFR certificate. Listening distractors prefer same POS/category and phonetic similarity while excluding the same Arabic meaning. Cancel/double-submit races guarded.
- Home word/review cards are fully tappable; level-card contrast improved; Settings moved out of the Learn section. Word of the day is now stable for a date+level all day even after learning it.
- Stats weekly goal refreshes on rebuild/resume instead of only `initState`; expired streak displays as zero; best scores use fixed game order with units instead of misleading cross-game ranking; XP vs Points purpose is explained without deleting balances or adding a shop.
- Tests: `test/content_placement_test.dart`; existing todaysWord test updated to the stability contract.

### Priority 4 — Accessibility, UX, privacy, performance

- Reduced-motion support via `MediaQuery.disableAnimations` for mascot, floating/entrance motion, feedback, confetti, hangman figure and onboarding.
- Semantics/labels/tooltips and 48dp targets added in owned screens/widgets, including mascot mood, hangman mistakes, feature tiles, onboarding position, phrases/expressions listen actions and placement unknown action. RTL/LTR and large text scaling covered by widget tests.
- Privacy: dictionary screen explains typed words are sent to online dictionary/translation services while the built-in bank works offline; Settings explains backup privacy and notification permission state. Guess audio is on-demand only. Dictionary caches are bounded.
- Performance: lazy tab construction with `TickerMode` for hidden tabs, builder lists in Learn/Games/My Words, cached word-level lists and bank lookup map, bounded dictionary caches, reduced repeated Stats calculations. No before/after device benchmark was measured, so no performance percentage is claimed.

### Priority 5 — CI, version, documentation, verification

- Version updated to `1.5.0+8`; stale version/game-count/README text updated.
- Local workflow synchronized with the parent-verified remote workflow: scaffold generation, widget installation/registration, manifest label/permissions/receivers, Gradle desugaring, pub get/icons/analyze/test, split-per-ABI release build, signing from existing secret names, signed artifacts and SHA256 checksums. Added hard verification for widget sources/installation, label, permissions, receivers, applicationId `com.example.lingoforge_flutter`, desugaring, expected APKs and `apksigner verify`. No secrets printed or changed.
- Added `docs/release-verification.md`. Remote CI was **NOT RUN** because pushing is not authorized.
- Final local verification:
  - `flutter pub get`: succeeded; 64 packages have newer incompatible versions.
  - `flutter analyze`: **No issues found!**
  - `flutter test`: **108/108 passed** (31 original + 77 new/expanded regression tests; one original todaysWord expectation updated for stability).
- Android build attempt in separate copy `~/workspace/lingoforge-v150-build-check`: widget-source verification, scaffold generation, widget installation, manifest patch, Gradle desugaring patch, manifest/widget/applicationId verification, pub get and icon generation passed. `flutter build apk --release --split-per-abi` then failed before Kotlin compilation: Gradle wrapper download hit `SSLException: Unsupported or unrecognized SSL message` through the sandbox proxy; retry with cached Gradle reached daemon communication failure (`Could not receive a message from the daemon`). Therefore Kotlin compilation, APK build, signing verification and device behavior are **BLOCKED/NOT RUN**, not passed.
- No push, release, APK publication, signing-identity change, application-ID change, data deletion, content deletion or game removal occurred.
