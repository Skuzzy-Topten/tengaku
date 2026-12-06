# TenGaku — Features

TenGaku is an iOS app for learning Japanese from **JLPT N5 to N1**: vocabulary, grammar, kanji, kana and conversations, with quizzes, spaced review, stroke-order practice, goals, streaks and progress tracking.

---

## 1. Navigation
- **Bottom navbar** (floating glass bar) with five tabs: **Home · Vocabulary · Grammar · Kanji · Conversation**
- Sliding highlight between tabs, icon bounce and a soft tick sound
- **Search** and **Settings** buttons at the top of Home

## 2. Home
- **Streak card**: current day streak with a flame that pulses on days you haven't studied yet, plus a "Study today" / "Done today" status
- **Today's session**: one study session that mixes reviews that are due with new vocabulary, grammar and kanji
- **Review due** button showing how many reviews are waiting
- **Goal card**: Vocabulary, Grammar and Kanji progress against your daily, weekly or monthly goals
- **Quick stats**: learned, saved and due counts, counting up when Home opens
- **Hiragana & Katakana** shortcut (charts, audio and drills)
- **Word of the day**, which opens its detail page
- **Progress** shortcut to the full progress page

## 3. Vocabulary
- Words from **N5 to N1**, each level sorted into **Basic, Intermediate and Advanced**
- **Level** and **Difficulty** filters, plus **search** in English, romaji, kana or kanji
- **Vocabulary cards** with the word, reading, meaning, a speaker button, a bookmark and a learned check
- **Detail page** with the word, reading, meaning, examples and audio
- **Study** button that starts a vocabulary quiz
- **Bookmarks** page with **Remove All**

## 4. Grammar
- Grammar points from **N5 to N1**, with **Level** and **Category** filters and search
- **Grammar cards** with the pattern, category, audio, a bookmark and a learned check
- **Detail page** with **Structure**, **Explanation** and **Examples** (with furigana and audio)
- **Study** button for grammar quizzes, including fill-in-the-blank
- **Bookmarks** page

## 5. Kanji
- Kanji from **N5 to N1**, with a **Level** filter and search
- **Kanji cards** with the character, meanings and readings, a bookmark and a learned check
- **Detail page** with:
  - **Stroke order** animation
  - **Practice writing**: trace the kanji stroke by stroke, with a mistake count and an **Again** button
  - **Readings** (on'yomi and kun'yomi) and **Examples** with furigana
- **Study** button for kanji quizzes, including writing questions
- **Bookmarks** page

## 6. Kana (Hiragana & Katakana)
- **Hiragana / Katakana** switch
- **Basic, Dakuten and Combination** charts
- **Romaji** show/hide toggle
- Tap any character for its **sound, stroke order and writing practice**
- **Kana quiz** drills

## 7. Conversation
- **Everyday dialogues** for each level, loaded from `n5_conversation.json` through `n1_conversation.json`
- **Level** and **Situation** filters (Greetings, Restaurant, Directions and more), plus search through titles and every line
- **Lesson page**:
  - Chat bubbles, with the first speaker on the left and the second on the right, each with an avatar
  - **Tap a line** to hear it
  - **Play conversation** reads the whole dialogue with two different voices, highlights the line being spoken and scrolls along
  - **Follow along** button if you scroll away during playback
  - **Reading** (hiragana and romaji) and **Translation** toggles
  - Notes, a learned check and Report a mistake
- **Unlocking**:
  - The first 3 conversations in each level are always open
  - The rest unlock at **10%, 25%, 50% and 75%** of that level learned (vocabulary + grammar + kanji)
  - Locked cards show exactly how many more items are needed
  - A progress card shows "X of Y unlocked" and when the next unlock comes
  - **Unlock with a quick test**: 10 questions from the level; 8 or more right opens every conversation in it

## 8. Quizzes & study
- **Question types**: Japanese → English, English → Japanese, **listening** (hear and choose the meaning), **fill in the blank** (grammar) and **writing** (kanji)
- Quizzes for vocabulary, grammar, kanji, kana, reviews, today's session and conversation unlock tests
- Progress bar, question counter and instant right/wrong feedback
- **Results screen** with your score; **Study again** retries only the questions you missed
- Confetti for a perfect first try
- Right answers mark the item as learned

## 9. Spaced review
- Every studied item goes into a **review queue**
- Reviews are spaced out at **0, 1, 3, 7, 16 and 30 days**; a wrong answer sends the item back to the start
- The due count appears on Home and the Progress page

## 10. Calendar, goals & streaks
- **Calendar** (open it from Vocabulary, Grammar, Kanji or Conversation) marking the days you learned something
- **Selected-day card** listing what you learned that day
- **Goal section**:
  - **Period**: Daily, Weekly or Monthly
  - Separate **Vocabulary, Grammar and Kanji** targets, each with a stepper, a progress bar and "Goal reached"
- **Streak** and **best streak** tracking
- **Reset** buttons for learning records

## 11. Progress page
- **Day streak, Best streak, Items learned** and **Reviews due** tiles
- **Mastery by level**: N5 → N1 cards with Vocabulary, Grammar and Kanji bars, plus an overall percentage
- **Review queue**: items in each review stage and a **Next 7 days** forecast chart
- Everything animates in when the page opens

## 12. Search
- Search **all levels at once**
- **Scope** filter: All, Vocabulary, Grammar or Kanji

## 13. Celebrations & rewards
- Message at the top of the screen when you:
  - reach a Vocabulary, Grammar or Kanji goal
  - reach **all** your goals ("お疲れ様!")
  - extend your streak
  - unlock a new conversation, or pass a level's unlock test
- **Confetti** for goals, perfect quizzes and unlocks

## 14. Animations & haptics
- Learned check pops with a ring and sparks; bookmarks bounce
- Cards zoom into their detail pages and settle in as you scroll
- Press effect on cards and buttons
- Quiz questions slide in; wrong answers shake
- Numbers count up and progress bars fill
- Vibration feedback on learned, bookmarks, tabs, answers and goals
- Respects iOS **Reduce Motion**

## 15. Sound effects
- Cute sounds generated inside the app (music box, marimba and bubble tones) for:
  - learned / unlearned
  - bookmark / remove bookmark
  - buttons, tabs, pickers, steppers and switches
  - quiz next, right and wrong answers
  - locked taps, unlocks, goals and streaks
- Silent when the ring switch is off, and mixes with your music
- **Sound effects** on/off switch in Settings
- Any sound can be replaced with a custom file (`sfx-<name>`)

## 16. Audio (Japanese voice)
- Text-to-speech for words, example sentences, kana and every conversation line

## 17. Settings
- **Appearance**: System, Light or Dark
- **Furigana** on/off
- **Sound effects** on/off
- **Notifications**: daily reminder on/off, reminder time, and a test notification
- **Backup**: **Export** and **Import** your progress, bookmarks, reviews and settings
- **Reset progress**
- **Contact** and **Credits**

## 18. Onboarding
- Welcome screens for first launch
- Set up your study goals and a daily reminder time

## 19. Feedback
- **Report a mistake** on detail pages; it opens an email with the item details filled in
- App Store **rating prompt** at learning milestones

---

### Data files
| Content | Location |
|---|---|
| Vocabulary | `Data/Vocabulary/n5_vocabulary.json` … `n1_vocabulary.json` |
| Grammar | `Data/Grammar/n5_grammar.json` … `n1_grammar.json` |
| Kanji | `Data/Kanji/n5_kanji.json` … `n1_kanji.json` |
| Kanji stroke data | `Data/KanjiVG/` |
| Conversations | `Data/Conversation/n5_conversation.json` … `n1_conversation.json` (format in `FORMAT.txt`) |
