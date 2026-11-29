# LingoForge Flutter

**English-learning app for Arabic speakers (Egyptian dialect friendly), built with Flutter for Android & iOS.**

تطبيق تعلّم إنجليزي للناطقين بالعربية، مبني بـ Flutter وبيشتغل على أندرويد وآيفون من نفس الكود.

<!-- TODO: add screenshot -->

## Features | المميزات

- **Placement test (اختبار تحديد مستوى):** 18 questions sampled at random each attempt from a 40-question bank, with **mixed question types** — multiple choice, type-the-word, and listen-and-choose (on-device TTS) — easy → hard. Mandatory on first launch; when retaken from the home screen it can be **cancelled** without changing your saved level. Your CEFR level (A1–C1) is detected automatically and saved on the device, and the result screen includes a **review of the questions you got wrong** with the correct answers. Options are shuffled every attempt.
- **Word at Your Level (كلمة على مستواك):** a random word from the built-in bank **at exactly your level** — tap the card to reveal a simple English definition, the Arabic meaning, an example sentence, and hear the pronunciation. Includes **pronunciation practice**: tap "Say it yourself", speak the word, and on-device speech recognition checks you (a correct pronunciation marks the word learned and earns XP).
- **Guess the Word (خمّن الكلمة):** read a description/clue and guess the word — with a category hint (person / place / job / animal…), a letter-count hint, 4-option mode or type-the-answer mode, rounds, lives, score and XP.
- **Word Scramble (رتّب الحروف):** unscramble the shuffled letters of a word at your level by tapping letter chips in order, with the Arabic meaning as a hint — 10 rounds, score and XP.
- **Meaning Match (المعنى الصح):** see an English word and pick its correct Arabic meaning from 4 options — 10 rounds with streak tracking, score and XP.
- **Dictionary (القاموس):** look up any English word — phonetics, real recorded pronunciation, definitions and examples, related words, and a best-effort Arabic translation. If the lookup fails and the word is in the built-in bank, the local entry is shown instead (offline fallback).
- **Hangman (الرجل المشنوق):** the classic game from the web version, played with words at your level, with an Arabic-meaning hint.
- **Dark & light mode:** a theme toggle on the home screen cycles light → dark → system, persisted on the device; the whole UI (including game feedback colors) adapts.
- **Progress:** XP, points, day streak, and learned words — all saved locally with `shared_preferences`. No account, no server.
- **Built-in word bank:** 200+ words (40+ per CEFR level A1–C1), each with a simple English definition, Arabic meaning, example sentence, category, and two guessing-game clues. The core experience works **fully offline**.

## Meet Lingo, the mascot | التميمة "لينجو"

The web version had a heavy animated canvas dragon background — it looked cool but constantly repainted the whole screen and slowed the app down. It is **gone**.

Instead, LingoForge has its own original lightweight mascot: **Lingo the owl** 🦉 (`lib/widgets/mascot.dart`), drawn with simple vector shapes via `CustomPainter`. Its only animations are a subtle idle bob and an occasional blink, driven by a single `AnimationController` inside the mascot widget and wrapped in a `RepaintBoundary` — no full-screen animations, no particle systems, no constant repaints anywhere. Screens use a static gradient background instead.

Lingo reacts to what happens with instant mood changes (`MascotMood`): **sleepy** on the home screen, **happy** when you answer correctly or learn a word, **celebrating** on your placement-test result and game-over screen, **sad** (with a little shake) when an answer is wrong, and **normal** the rest of the time. Reactions are short, local bounce/shake animations (~300 ms) in a small wrapper widget — nothing runs continuously. You'll find him on the home header, the test, the word card, and the games' feedback.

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

The GitHub Action in `.github/workflows/build-apk.yml` runs on every push to `main`: it generates the Android/web scaffolding with `flutter create`, patches the generated `AndroidManifest.xml` (microphone permission + speech-recognition service query, needed for pronunciation practice), installs dependencies, **generates the launcher icons** from `assets/icon/icon.png` (`dart run flutter_launcher_icons`), runs `flutter test` and `flutter analyze`, builds a release APK, and uploads it as a workflow artifact named `lingoforge-release-apk`.

## Project structure

```
lib/
  main.dart                  app entry, themes, root navigation, UI direction
  app_theme.dart             theme controller (light/dark/system, persisted)
                             + semantic feedback colors
  l10n/app_language.dart     bilingual UI layer (EN default, AR + RTL, persisted)
  models/                    WordEntry, UserProgress (shared_preferences)
  data/word_bank.dart        200+ level-tagged words with Arabic meanings & clues
  data/placement_test.dart   40-question bank; randomized mixed-type attempts
                             (choice / type-the-word / listen) + scoring
  services/                  dictionary/Datamuse/translation service, TTS + audio
  utils/pronunciation.dart   pure speech-text matching for pronunciation practice
  widgets/                   Lingo the owl mascot (cheap bob + blink only),
                             mascot reactions, static gradient background
  screens/                   home, placement test, word of day (+ pronunciation
                             practice), guess game, word scramble, meaning
                             match, dictionary, hangman
```
