# LingoForge Flutter

**English-learning app for Arabic speakers (Egyptian dialect friendly), built with Flutter.**

تطبيق تعلّم إنجليزي للناطقين بالعربية، مبني بـ Flutter. الإصدار الحالي في الكود: **v1.5.1+9**.

> Note on levels: LingoForge uses CEFR-style labels (A1–C1) to organize its
> content and estimate a learner's level inside the app. This is an internal
> estimate only — it is **not** an official CEFR assessment or certification.
>
> ملحوظة: مستويات A1–C1 هنا تقدير داخلي لتنظيم المحتوى ومستوى المتعلم داخل
> التطبيق، وليست تقييمًا أو شهادة CEFR رسمية.

## Features | المميزات

- **Placement test (اختبار تحديد مستوى):** a **24-question mixed attempt**
  (multiple choice, type-the-word, and listen-and-choose) sampled each time
  from a bank of **200 multiple-choice questions** plus the other question
  types, easy → hard. Optional on first launch; when retaken it can be
  cancelled without changing your saved level. The result screen reviews the
  questions you got wrong with the correct answers, and options are shuffled
  every attempt.
- **Built-in vocabulary:** **1,557 words** tagged by level, each with a simple
  English definition, Arabic meaning, example sentence, and category — plus
  **120 phrases** and **90 expressions** with Arabic meanings.
- **Word at Your Level (كلمة على مستواك):** a word from the built-in bank at
  your level — reveal the English definition, Arabic meaning, and example,
  hear the pronunciation, and practice saying it yourself with on-device
  speech recognition.
- **Everyday English:** three bilingual A1/A2 units, with a dialogue, device audio, a practical exercise and spaced review. First launch lets you choose Arabic or English and try a lesson without taking the optional placement test.
- **7 visible games:** Guess the Word, Word Scramble, Meaning Match, Hangman, Listen & Type, Sentence Builder and True/False. Speed Round stays hidden pending a phone check.
- **SRS review (مراجعة متباعدة):** learned words come back for spaced
  repetition review so they stick, alongside XP, points, day streak, badges,
  favorites, and history — all saved locally on the device.
- **Dictionary (القاموس):** look up any English word — phonetics, recorded
  pronunciation when available, definitions, examples, related words, and a
  best-effort Arabic translation. If the online lookup fails and the word is
  in the built-in bank, the local entry is shown instead.
- **Backup & restore (نسخة احتياطية):** export your progress to a backup and
  restore it later, so progress is not lost when switching or resetting a
  device.
- The Android home-screen widget is deferred. Today’s word still appears inside the app.
- **Daily reminders:** optional local notifications (no server involved).
- **Dark & light mode:** light → dark → system, persisted on the device.

## Offline / online حدود الاتصال

- **Works offline:** the full built-in content (1,557 words, 120 phrases, 90
  expressions), placement test, the 7 visible games, SRS review, progress, backup,
  and device speech where an appropriate voice or recognition engine is available. Recognition may depend on the device and network. No account and no server are required for the core app.
- **Needs internet:** dictionary lookups for words outside the built-in bank
  (definitions, recorded audio, related words, and best-effort Arabic
  translation) use free public APIs. If you are offline or an API fails, the
  app falls back to the built-in entry when one exists and otherwise reports
  the lookup as unavailable instead of breaking.

## APIs used (all free, no keys)

| API | Used for |
| --- | --- |
| [Free Dictionary API](https://dictionaryapi.dev) | Definitions, phonetics, and recorded audio pronunciation for dictionary lookups |
| [Datamuse](https://www.datamuse.com/api/) | Related words and synonyms shown in the dictionary |
| [MyMemory](https://mymemory.translated.net) | Arabic translation in the dictionary — best-effort only; failures are treated as "translation unavailable" |

Pronunciation falls back to on-device text-to-speech (`flutter_tts`) whenever
no recorded audio is available.

## Meet Lingo, the mascot | التميمة "لينجو"

LingoForge's mascot is **Lingo the owl** 🦉 (`lib/widgets/mascot.dart`), drawn
with simple vector shapes via `CustomPainter`. Its only animations are a
subtle idle bob and an occasional blink, inside a `RepaintBoundary` — no
heavy full-screen animation. Lingo reacts to learning moments with quick mood
changes (sleepy, happy, celebrating, sad, normal).

## Bilingual UI | واجهة بلغتين

- The UI language is **English by default** on first launch.
- Switch the whole UI to **Arabic** (and back) any time; the choice is saved
  on the device, and Arabic flips the UI to **RTL** automatically.
- Learning content (words, definitions, examples, test questions) stays in
  English, with Arabic meanings visible as learning aids in both languages.

## Run it locally

Platform folders (`android/`, `web/`) are **not committed** — they are
generated by CI, and you can generate them the same way locally:

```bash
flutter create --platforms=android,web --project-name lingoforge_flutter .
flutter pub get
flutter run
```

Note: a plain local scaffold does not include the CI patches (manifest
permissions/receivers, app label, Gradle desugaring), so
reminders, pronunciation practice permissions, are only fully
wired in CI builds — see `.github/workflows/build-apk.yml`.

## Building the APK

GitHub Actions uses Flutter 3.24.5 and Java 17. Run **Build APK** manually on the candidate branch. It generates the Android scaffold, installs the release permissions/receivers, runs `flutter analyze` and `flutter test`, and builds split APKs. Existing repository secrets sign them. CI compares the signing certificate with the published v1.4.1 and runs `apkanalyzer` on each signed APK before uploading the APKs and checksums. See `docs/release-verification.md` for the phone checks. An Actions artifact is not a published release.
