# TenGaku

An iOS app for learning Japanese from **JLPT N5 to N1**: vocabulary, grammar, kanji, kana, conversations, reading and sentence building, with spaced review, quizzes, streaks and progress tracking.

Built with SwiftUI for iOS 26, using Liquid Glass.

---

## Features

### Learn
- **Vocabulary, Grammar and Kanji** for every level, N5 → N1, with search, filters, bookmarks, audio and detail pages
- **Kanji stroke order** animation and **writing practice** (trace stroke by stroke)
- **Hiragana & Katakana** charts, sounds, stroke order and drills
- **Conversations**: everyday dialogues read aloud with two voices; they unlock as you learn each level, or all at once with a quick test
- **Offline dictionary**: any word or kanji (JMdict + KANJIDIC2), in English, romaji, kana or kanji, plus a **camera scan** for menus and signs

### Practice (new)
- **Spaced review with FSRS**, the algorithm used by Anki
  - **Flashcards** (rate Again · Hard · Good · Easy, or swipe) or **Quiz** mode
  - Each button shows when the card comes back
  - Adjustable review retention (80–95%)
- **Conjugation drills (活用)**
  - Verbs: ます, ない, て, た, potential, passive, causative, volitional, ば, command and more
  - い- and な-adjectives
  - **Choose** or **Type** answers, a rule explanation after each one, and mistakes go into your reviews
- **Reading practice (読む)**
  - **10 graded passages per level**, N5 → N1, with furigana and an English translation toggle
  - **Tap any word** for its meaning, reading and audio, and to bookmark it
  - **Listen** mode highlights each sentence as it's read
  - JLPT-style comprehension questions with explanations
- **Sentence building (文)**
  - **20 sentences per level**, N5 → N1
  - **Word order**: drag or tap pieces into a sentence; other natural word orders are accepted
  - **Particles**: fill in は / が / を / に / で / へ / と / も, with an explanation of why that particle is used
- **Kanji Match (game)**
  - Tap a kanji, then its meaning: 3 boards of 5 pairs against the clock
  - Stars, best time per level, and mix-ups go into your reviews

### Track
- **Placement test** at onboarding (and in Settings): a short adaptive test that suggests your starting level and opens every tab there
- **Today's session**: due reviews mixed with new items
- **Daily, weekly or monthly goals**, streaks and a learning calendar
- **XP, levels and 111 badges** ("100 kanji learned", "7-day streak", "N5 complete"…), celebrated as you earn them
- **Progress page** with mastery per level and a 7-day review forecast
- **Level Completion Reports**: a shareable certificate and summary of everything you learned when you finish a level

### Feel
- Celebrations and confetti for goals, streaks, perfect quizzes and unlocks
- Animations, haptics and cute synthesized **sound effects** (can be turned off)
- Japanese text-to-speech everywhere

### Settings
- Appearance, furigana, sound effects, review retention and daily reminders
- **Backup**: export and import your progress, reviews, bookmarks and settings

See **[FEATURES.md](FEATURES.md)** for the full feature list and **[ANIMATIONS.md](ANIMATIONS.md)** for every animation, haptic and sound.

---

## Data

All learning content is JSON in `TenGaku/Data/`, one file per level:

| Content | Files |
|---|---|
| Vocabulary | `Vocabulary/n5_vocabulary.json` … `n1_vocabulary.json` |
| Grammar | `Grammar/n5_grammar.json` … `n1_grammar.json` |
| Kanji | `Kanji/n5_kanji.json` … `n1_kanji.json` (stroke data in `KanjiVG/`) |
| Conversations | `Conversation/n5_conversation.json` … `n1_conversation.json` (format in `FORMAT.txt`) |
| Reading passages | `Reading/n5_reading.json` … `n1_reading.json` (format in `READING_FORMAT.txt`) |
| Sentences | `Sentences/n5_sentences.json` … `n1_sentences.json` |

Adding more content means editing these files. No code changes are needed.

### Dictionary

The offline dictionary is `Data/Dictionary/dictionary.sqlite`, built from the EDRDG's
[JMdict](https://www.edrdg.org/wiki/index.php/JMdict-EDICT_Dictionary_Project) and
[KANJIDIC2](https://www.edrdg.org/wiki/index.php/KANJIDIC_Project) files (CC BY-SA 4.0).
To build or refresh it, follow the steps at the top of `Tools/BuildDictionary.swift`.
Rebuild before each release so the data stays current, as the licence asks.

## Credits

- Stroke-order data: [KanjiVG](https://kanjivg.tagaini.net), CC BY-SA 3.0
- Dictionary data: JMdict and KANJIDIC2, property of the
  [Electronic Dictionary Research and Development Group](https://www.edrdg.org/),
  used in conformance with the Group's [licence](https://www.edrdg.org/edrdg/licence.html)

---

## Requirements
- Xcode 26 or later
- iOS 26.5 or later

Open `TenGaku.xcodeproj` and run.
