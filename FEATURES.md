# TenGaku — Features

TenGaku is an iOS app for learning Japanese from **JLPT N5 to N1**: vocabulary, grammar, kanji, kana and conversations, with quizzes, spaced review, stroke-order practice, goals, streaks and progress tracking.

---

## 1. Navigation
- **Bottom navbar** (floating glass bar) with five tabs: **Home · Vocabulary · Grammar · Kanji · Conversation**
- Sliding highlight between tabs, icon bounce and a soft tick sound
- **Dictionary**, **Search** and **Settings** buttons at the top of Home

## 2. Home
- **Header**: greeting, today's date and a **streak chip** (flame that pulses on days you haven't studied yet, "Study today" / "Done today")
- **Today card** (soft orange tint), the main thing on the screen:
  - Headline with what's waiting, e.g. "12 to review · 8 new"
  - One goal bar for all three goals, with Words / Grammar / Kanji ticks underneath
  - **Start today's session** button: mixes reviews that are due with new vocabulary, grammar and kanji
    - New items continue in order each day, up to 10 words, 5 kanji and 3 grammar points, sized to what's left of your goal
    - **Moves up a level automatically** when nothing new is left (N5 → N4…), with a "N5 complete! On to N4" message; tabs you set to another level on purpose stay where they are
  - Level / XP row with the badge count, opening Achievements
- **Practice grid**: six tinted tiles in two columns, plus a full-width **Kanji Match** game tile underneath
  - **Reviews** (always shown: "X due now" with a count badge, or when the next review comes)
  - **Reading** (shows "N5 · 3 of 10 read"), **Sentences**, **Conjugation**, **Kana**, **Dictionary**
- **Word of the day**, which opens its detail page
- **Progress card**: mastery bar for your current level, plus learned, saved and best-streak counts; opens the full progress page

## 2b. Widgets (Today)
- **Home Screen**, soft orange tint like the Today card:
  - **Small**: streak with flame, goal %, a goal bar, reviews due and "Keep your streak" / "Done today" / "Goal met 🎉"
  - **Medium**: big streak on the left; Words / Grammar / Kanji goal bars (turn green when met), level, and reviews due or "Next review in 3 hours"
- **Lock Screen**:
  - **Circle**: goal ring with the streak in the middle
  - **Rectangle**: "12-day streak", "8 due · Goal 60%" and the status line
  - **Inline** (above the clock): 🔥 12 · 8 due
- Stays correct without opening the app: it redraws every hour, at midnight (streak and daily goal reset) and when reviews come due
- Follows the daily, weekly or monthly goal setting
- Updates straight away when you learn or review something; works with tinted and clear Home Screen styles
- Data is shared through the App Group `group.com.skuzzy.Tengaku` (`Shared/WidgetSnapshot.swift`, `Models/WidgetBridge.swift`, `TenGakuWidget/`)

## 3. Vocabulary
- Words from **N5 to N1**, each level sorted into **Basic, Intermediate and Advanced**
- **Level** and **Difficulty** filters, plus **search** in English, romaji, kana or kanji
- **Learned in N5 · 120 of 545** progress row (count, percentage and bar) for the selected level, on the Vocabulary, Grammar and Kanji tabs
- **Vocabulary cards** with the word, reading, meaning, a speaker button, a bookmark and a learned check
- **Detail page** with the word, reading, meaning, examples and audio
- **Study** button that starts a 10-question quiz: words not learned yet come first (in list order), then learned ones fill any space; once all are learned it's a random review. Same for Grammar and Kanji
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

## 7b. Conjugation drills
- **活 Conjugation** tile in the Practice grid on Home
- **Verbs**: ます, ない, て, past (た), past negative, potential, passive, causative, volitional, ば-conditional, command
- **Adjectives** (い and な): negative, past, past negative, て-form, adverb — including いい → よくない
- Setup: level, verbs / adjectives / both, which forms to drill, and a live **cheat sheet** (書く, 食べる, する, 来る, 高い, いい, 静か)
- **Choose** mode with realistic wrong options (帰て, 食べって, きれいくない…) or **Type** mode in hiragana (kana and kanji both accepted)
- After each answer: the correct form, its reading, the rule ("う-verb ending in く: く → いて") and audio
- Verb groups detected automatically, with a built-in list of う-verb exceptions (帰る, 入る, 走る, 知る, 切る…) and irregulars (する, 来る, 行く, ある, くださる…)
- Optional `"group"` field in vocabulary data to override a verb's group
- Mistakes go into reviews (each word + form is tracked separately); drills don't count toward learned goals

## 7c. Reading practice
- **読 Reading** tile in the Practice grid on Home, showing how many passages you've read at your level
- Graded passages for every level, N5 → N1 (10 per level), loaded from `n5_reading.json` … `n1_reading.json` (format in `Data/Reading/READING_FORMAT.txt`)
- **Level** and **Topic** filters; cards show length, question count and a ✓ when done
- **Passage page**:
  - Text with **furigana** above each kanji (toggle), flowing as a paragraph
  - **Tap any word** for a lookup card: dictionary form, reading, meaning, level, audio and **bookmark**
  - Words you've already learned get a faint green underline
  - **Translation** toggle shows English under each sentence
  - **Listen** reads the passage aloud, highlighting each sentence
- **Comprehension questions** (JLPT style) with shuffled options, sounds and haptics
  - After answering: an explanation and **"Show where it says this"**, which scrolls up and highlights the sentence
  - Score card, confetti for a perfect score, and **Try again**
- Finishing the questions marks the passage done (counts toward your streak)

## 7d. Sentence building
- **文 Sentences** tile in the Practice grid on Home, with a Level picker inside
- **Word order**: see the English, then **drag or tap** the pieces (私は, 毎朝, コーヒーを, 飲みます。) into order
  - Drag to reorder inside the answer, drag back out or tap to remove
  - Furigana on every piece, Clear / Check, audio after checking
  - Other natural word orders are accepted (毎朝私は… as well as 私は毎朝…)
  - Shake on a wrong answer, the correct sentence shown, score and confetti at the end
- **Particles**: fill the blank in 図書館（　）本を読みます with は / が / を / に / で / へ / と / も
  - Choose which particles to drill, with a cheat sheet of their uses
  - Only one correct option is ever shown (へ and に are never both offered when both fit)
  - After answering: the full sentence, why that particle is used, and audio
  - Explains special uses too: quoting with と (買おうと思う), becoming with に (上手になる), getting used to with に (〜に慣れる)
- Pieces keep their grammar attached (来てから, 大切な, 着いたばかり), so tiles read naturally at N4–N1
- **20 sentences for every level, N5 → N1** (100 total), in `Data/Sentences/n5_sentences.json` … `n1_sentences.json`

## 7e. Kanji Match (game)
- **Kanji Match** tile (full width, green) under the Practice grid on Home; shows your best time
- Tap a kanji on the left, then its meaning on the right (or the other way round); tap again to undo
- **3 boards of 5 pairs** (15 kanji); meanings on a board never look alike, so every pair is clear
- Level picker (N5 → N1) and **Only kanji I've learned** (needs 5 learned at that level)
- Timer and mistake counter; right pairs turn green with a check, mix-ups shake red
- Results: 1–3 stars (3 for no mistakes, 2 for up to 3), time, mistakes, **best time per level** and confetti for a perfect game or a new best
- Kanji you mix up go into your **reviews** and are listed with a link to their page; matching doesn't mark kanji learned
- Best times are included in Backup and cleared by Reset progress

## 8. Quizzes & study
- **Question types**: Japanese → English, English → Japanese, **listening** (hear and choose the meaning), **fill in the blank** (grammar) and **writing** (kanji)
- Quizzes for vocabulary, grammar, kanji, kana, reviews, today's session and conversation unlock tests
- Progress bar, question counter and instant right/wrong feedback
- **Results screen** with your score; **Study again** retries only the questions you missed
- Confetti for a perfect first try
- Right answers mark the item as learned

## 9. Spaced review (FSRS)
- Every studied item goes into a **review queue**, scheduled with **FSRS**, the modern algorithm used by Anki
- **Review screen** with a **Flashcards / Quiz** switch (the choice is remembered)
- **Flashcards**: see the front, tap to flip (with audio), then rate **Again · Hard · Good · Easy**; each button shows when the card comes back
  - Swipe right for Good, left for Again
  - Again cards come back later in the same session
  - Summary of your ratings at the end, with confetti
- Quiz answers count as Good (right) or Again (wrong)
- Intervals grow beyond a month for well-known items, up to years
- **Review retention** setting (80–95%) in Settings
- Existing review progress converts automatically
- **Reviews** tile on Home, always shown: the due count, or when the next review comes; the Progress page has a 7-day forecast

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

## 11b. Level Completion Reports
- When every word, grammar point and kanji in a level is learned, its **report pops up** a few seconds after the "N5 complete! On to N4" banner
- **Certificate card**: the level in a stamp-style circle with 完了, "Level complete", words / grammar / kanji counts and the date finished; each level has its own colour (N5 orange, N4 pink, N3 purple, N2 indigo, N1 teal)
- **What you learned**: words, grammar and kanji totals, plus reading passages, sentences built and conversations at that level ("7 of 10")
- **Share certificate**: shares a light-mode image of the card (Messages, Instagram, Photos…)
- Saved and frozen at completion, so it reads like a certificate; listed under **Level reports** on the Progress page
- Levels finished before this update get their reports quietly at launch (dated the day the last item was learned)
- Included in Backup; cleared by Reset progress

## 12. Search
- Search **all levels at once**
- **Scope** filter: All, Vocabulary, Grammar or Kanji
- Nothing found? **Look up "…" in the dictionary** opens the full dictionary

## 12b. Dictionary (offline)
- **Dictionary** tile in the Practice grid on Home, plus a book button at the top (next to Search)
- Every Japanese word in **JMdict** (~200,000 entries) and every kanji in **KANJIDIC2** (~13,000), fully offline
- Search in **English, romaji, kana or kanji**; conjugated forms are found too (食べました → 食べる, 行った → 行く, 高くない → 高い, 勉強しています → 勉強する)
- Results show reading, short meaning, a **Common** tag, and your **N-level** tag if the word is in your lists
- **Word page**: every meaning with part of speech and notes (usually kana, polite, slang…), other spellings, audio, the kanji in the word, and **save to Vocabulary bookmarks**
  - Words in your N5–N1 lists link to their full study page
- **Kanji page**: meanings, on'yomi / kun'yomi / name readings, strokes, school grade, newspaper frequency, and common words using it
  - Kanji in your lists link to stroke order and writing practice
- **Camera scan**: point at a menu, sign or label, tap a highlighted line, and it's split into words (駅前 · で · 待っています); tap any word for its meaning
  - Runs on the phone (Apple's Live Text); nothing is recorded or uploaded
- Data built by `Tools/BuildDictionary.swift` into `Data/Dictionary/dictionary.sqlite`; EDRDG credit on every dictionary screen and in Settings

## 13. Celebrations & rewards
- Message at the top of the screen when you:
  - reach a Vocabulary, Grammar or Kanji goal
  - reach **all** your goals ("お疲れ様!")
  - extend your streak
  - unlock a new conversation, or pass a level's unlock test
- **Confetti** for goals, perfect quizzes and unlocks
- Messages queue up and show one after another (tap one to skip to the next)

## 13b. XP, levels & badges
- **Level row** in the Today card on Home and a **level card** on the Progress page: level, XP, a bar to the next level and the badge count
- **XP** for everything you learn: word +10, kanji +15, grammar +20, conversation +25, reading passage +40, sentence +10, kana +5, each review +2, each study day +20
- **Levels** need 50 more XP each time (100, 250, 450, 700…), with a title every few levels: Beginner 初心者, Learner 学習者, Student 学生, Scholar 学者, Expert 達人, Master 名人
- **111 badges** in nine groups:
  - Words (10): 1, 10, 50, 100, 250, 500, 1,000, 1,500, 2,000, 2,500
  - Grammar (8): 1, 10, 25, 50, 100, 150, 200, 250
  - Kanji & kana (11): kanji 1, 10, 25, 50, 100, 200, 300, 400; kana 10, 46, 92
  - Streaks (12): 3, 7, 14, 30, 50, 100, 200, 365 days in a row; 10, 30, 100, 365 study days in total
  - Reviews (9): 10, 100, 500, 1,000, 5,000, 10,000 reviews; 10, 100, 500 cards remembered 3+ weeks apart
  - Reading, sentences & conversations (14): passages 1, 5, 10, 25, 50; sentences 1, 20, 50, 100; conversations 1, 5, 10, 25, 50
  - JLPT levels (30): for each of N5 → N1, a quarter, half and all of the level, plus every word, every grammar point and every kanji of it
  - Milestones (9): 100, 500, 1,000, 3,000 items in total; XP level 5, 10, 15, 20, 30
  - Habits (8): 25, 50, 100 items in one day; early bird (before 7 am, once and 10 days); night owl (after 11 pm, once and 10 days); 10 weekend days
- **Achievements page**: locked badges show a progress bar; tap any badge for details, progress or the date it was earned
- **"Level 5!"** and **"Badge earned"** banners with confetti, after any goal or streak message
- Worked out from your existing progress, so updating the app gives credit for what you've already done (quietly, without a flood of banners)
- Included in backups; **Reset progress** starts badges over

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
- **Placement test** or pick your level yourself
- Set up your study goals and a daily reminder time

## 18b. Placement test
- Short adaptive test: 4 multiple-choice questions per level (2 words, 1 grammar, 1 kanji), starting at N5
- 3 of 4 right moves up a level; it stops at the first level not passed (or as soon as that level can't be passed), so it takes 4–20 questions, about 1–3 minutes
- **"I don't know"** button instead of guessing; the right answer is shown after each question
- Result screen: suggested level, a score bar for each level, and **Start at N3** / **I'll choose my level** / **Take the test again**
- Starting at a level opens **every** tab and practice screen there (Vocabulary, Grammar, Kanji, Conversation, Reading, Sentences, Conjugation); earlier levels stay available
- Doesn't change learned items, reviews, goals or streaks
- Retake any time from **Settings → Placement test** (shows the last result and date; included in backups)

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
| Reading passages | `Data/Reading/n5_reading.json` … `n1_reading.json` (10 per level; format in `READING_FORMAT.txt`) |
| Sentences | `Data/Sentences/n5_sentences.json` … `n1_sentences.json` (20 per level) |
