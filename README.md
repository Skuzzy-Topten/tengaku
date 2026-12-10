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

### Track
- **Placement test** at onboarding (and in Settings): a short adaptive test that suggests your starting level and opens every tab there
- **Today's session**: due reviews mixed with new items
- **Daily, weekly or monthly goals**, streaks and a learning calendar
- **Progress page** with mastery per level and a 7-day review forecast

### Feel
- Celebrations and confetti for goals, streaks, perfect quizzes and unlocks
- Animations, haptics and cute synthesized **sound effects** (can be turned off)
- Japanese text-to-speech everywhere

### Settings
- Appearance, furigana, sound effects, review retention and daily reminders
- **Backup**: export and import your progress, reviews, bookmarks and settings

See **[FEATURES.md](FEATURES.md)** for the full feature list.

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

---

## Requirements
- Xcode 26 or later
- iOS 26.5 or later

Open `TenGaku.xcodeproj` and run.
