# LingoForge Flutter

**English-learning app for Arabic speakers (Egyptian dialect friendly), built with Flutter for Android & iOS.**

تطبيق تعلّم إنجليزي للناطقين بالعربية، مبني بـ Flutter وبيشتغل على أندرويد وآيفون من نفس الكود.

<!-- TODO: add screenshot -->

## Features | المميزات

- **Placement test (اختبار تحديد مستوى):** 18 questions (vocabulary + grammar), easy → hard, shown on first launch. Your CEFR level (A1–C1) is detected automatically, saved on the device, and can be retaken any time.
- **Word at Your Level (كلمة على مستواك):** a random word from the built-in bank **at exactly your level** — tap the card to reveal a simple English definition, the Arabic meaning, an example sentence, and hear the pronunciation.
- **Guess the Word (خمّن الكلمة):** read a description/clue and guess the word — with a category hint (person / place / job / animal…), a letter-count hint, 4-option mode or type-the-answer mode, rounds, lives, score and XP.
- **Dictionary (القاموس):** look up any English word — phonetics, real recorded pronunciation, definitions and examples, related words, and a best-effort Arabic translation.
- **Hangman (الرجل المشنوق):** the classic game from the web version, played with words at your level, with an Arabic-meaning hint.
- **Progress:** XP, points, day streak, and learned words — all saved locally with `shared_preferences`. No account, no server.
- **Built-in word bank:** 200+ words (40+ per CEFR level A1–C1), each with a simple English definition, Arabic meaning, example sentence, category, and two guessing-game clues. The core experience works **fully offline**.

## Meet Lingo, the mascot | التميمة "لينجو"

The web version had a heavy animated canvas dragon background — it looked cool but constantly repainted the whole screen and slowed the app down. It is **gone**.

Instead, LingoForge has its own original lightweight mascot: **Lingo the owl** 🦉 (`lib/widgets/mascot.dart`), drawn with simple vector shapes via `CustomPainter`. Its only animations are a subtle idle bob and an occasional blink, driven by a single `AnimationController` inside the mascot widget and wrapped in a `RepaintBoundary` — no full-screen animations, no particle systems, no constant repaints anywhere. Screens use a static gradient background instead.

Lingo reacts to what happens with instant mood changes (`MascotMood`): **sleepy** on the home screen, **happy** when you answer correctly or learn a word, **celebrating** on your placement-test result and game-over screen, and **normal** the rest of the time. You'll find him on the home header, the test result, the word card, and the guessing-game feedback.

## Bilingual UI | واجهة بلغتين

- The UI language is **English by default** on first launch.
- Switch the whole UI to **Arabic** (and back) any time with the **عربي / EN** toggle on the home screen. The choice is saved on the device.
- In Arabic, the UI flips to **RTL** automatically; in English it is LTR.
- Learning content (words, definitions, examples, test questions) is always English — Arabic word meanings stay visible in both languages as learning aids.

## APIs used (all free, no keys)

| API | Used for |
| --- | --- |
| [Free Dictionary API](https://dictionaryapi.dev) | Definitions, phonetics, and **real audio (MP3)** pronunciation for dictionary lookups and game/word audio |
| [Datamuse](https://www.datamuse.com/api/) | Related words and synonyms (`ml=`, `rel_syn=`) shown in the dictionary |
| [MyMemory](https://mymemory.translated.net) | Arabic translation in the dictionary — **best-effort only**: its free daily quota is often exhausted, so the app treats any failure as "translation unavailable" and never breaks or blocks |

Pronunciation falls back to on-device text-to-speech (`flutter_tts`) whenever no recorded audio is available.

### Why the old web-version APIs were dropped

- `random-words-api.kushcreates.com` — obscure and unreliable, and random words have **no CEFR level**, so they can't be matched to the learner. Replaced by the built-in level-tagged word bank.
- `translate.googleapis.com` (unofficial endpoint) — frequently blocked/rate-limited. Replaced by MyMemory as a best-effort extra, with the word bank carrying the core Arabic meanings offline.
- MyMemory alone was not enough for the same quota reason — hence the bundled Arabic glossary in the word bank.

## Run it locally

Platform folders (`android/`, `ios/`, `web/`) are **not committed** — generate them once:

```bash
flutter create --platforms=android,ios,web .
flutter pub get
flutter run
```

## Building the APK

The GitHub Action in `.github/workflows/build-apk.yml` runs on every push to `main`: it generates the Android/web scaffolding with `flutter create`, runs `flutter analyze`, builds a release APK, and uploads it as a workflow artifact named `lingoforge-release-apk`.

## Project structure

```
lib/
  main.dart                  app entry, theme, root navigation, UI direction
  l10n/app_language.dart     bilingual UI layer (EN default, AR + RTL, persisted)
  models/                    WordEntry, UserProgress (shared_preferences)
  data/word_bank.dart        200+ level-tagged words with Arabic meanings & clues
  data/placement_test.dart   18-question placement test + scoring
  services/                  dictionary/Datamuse/translation service, TTS + audio
  widgets/                   Lingo the owl mascot (cheap bob + blink only),
                             static gradient background
  screens/                   home, placement test, word of day, guess game,
                             dictionary, hangman
```
