# TenGaku — Animations

Every animation, transition, haptic and sound used in the app, where it appears and how it is built.
Most of them come from a few shared pieces in `Components/Motion.swift` and `Components/Celebration.swift`, so reuse those before writing a new one.

---

## 1. Motion style

| Curve | Used for | Typical duration |
|---|---|---|
| `.snappy` | Most state changes: toggles, selections, answers, list changes | 0.2–0.4 s |
| `.bouncy` | Things that should feel playful: badges, tab bar, banners, card spring-back | 0.35–0.5 s |
| `.spring(bounce:)` | Bars and charts filling, the flashcard flip | 0.5–0.8 s |
| `.smooth` | Scrolling to a spot (reading, conversation follow, next quiz question) | 0.4–0.5 s |
| `.easeOut` / `.easeInOut` | Fades: clearing a drawing, a word flash | 0.15–0.3 s |
| `.linear(0.4)` | Driving the wrong-answer shake | 0.4 s |

Rules we follow:
- Short and springy, never slow. Nothing over 0.8 s except confetti and stroke order.
- Every animation that moves things respects **Reduce Motion** (see section 8).
- Taps that change something give a haptic and, if sounds are on, a sound.

---

## 2. Shared building blocks (`Components/Motion.swift`)

| Name | What it does | Where it's used |
|---|---|---|
| `.buttonStyle(.pressable)` | Card sinks to 97% and dims to 85% while held, springs back on release (`.snappy 0.2`) | Almost every tappable card and tile: Home, lists, Reading, Conversation, Quiz options, Dictionary, Search, Settings, Placement, Onboarding |
| `.riseIn(delay:)` | Fades in and rises 18 pt the first time it appears (`.snappy 0.45`). Increasing delays give a staggered entrance | Home sections, Stats, Achievements, Quiz results, Flashcard summary, Conjugation setup, Sentences, Reading |
| `.popOnChange(isOn, haptics:, strength:)` | Squash-and-bounce keyframes (shrink, overshoot, settle) when something turns on, with a medium haptic on / light haptic off | Bookmark buttons on every card and detail page, tab bar icons, Conjugation and Sentences option pills, correct answers (small strength 0.1) |
| `ShakeEffect` | Side-to-side shake (8 pt, sine wave), driven by a counter | Wrong quiz answers, wrong sentence order, tapping a locked conversation |
| `CountUpText` | Numbers count up from 0 in up to 20 steps over 0.6 s, with `.numericText` rolling digits | Home streak and stats, Stats page, Achievements |
| `GrowingProgressBar` | Thin bar fills from empty on appear (spring 0.8 s, 0.15 s delay) and bounces to new values | Home goal bar and level bar, Level progress rows, Stats, Achievements |
| `.cardScrollTransition()` | Cards fade to 40% and shrink to 94% as they scroll off the edges, settle when on screen | Vocabulary, Grammar, Kanji, Reading and Conversation lists |

---

## 3. Celebrations (`Components/Celebration.swift`)

### Learned check (`LearnedCheckIcon`)
- Marking an item learned: the check pops (0.8 → 1.25 → 1.0 keyframes), a ring expands and **6 sparks** fly outward and fade over 0.5 s.
- Success haptic when marked, light haptic when unmarked.
- Used on every vocabulary, grammar and kanji card and detail page.

### Banners
- Slide down from the top with fade and scale (`.move(edge: .top)` + `.opacity` + `.scale(0.9)`), on a Liquid Glass capsule.
- The icon bounces twice, repeating.
- **Queued**: banners play one after another, 2.8 s each with a 0.35 s gap. Tapping skips to the next.
- Shown for: goal reached, streak extended, conversation unlocked, level test passed, XP level up, new badges (up to 3), and "N5 complete! On to N4".

### Confetti (`ConfettiView`)
- 70 pieces drawn in a single `Canvas` driven by `TimelineView`, so it stays smooth.
- Each piece has its own delay, fall speed, size, spin and sway. It falls with gravity easing, tumbles (flips on one axis), and fades out at the end.
- Lasts about 3.2 s, with a success haptic.
- Shown for goals, unlocks, level ups and the placement result. Skipped with Reduce Motion.

---

## 4. Navigation

| Where | Animation |
|---|---|
| **Bottom tab bar** | Highlight slides between tabs (`matchedGeometryEffect`, `.bouncy 0.4`); selected icon pops; selection haptic and tick sound |
| **List → detail** | Zoom transition: the tapped card grows into its detail page (`navigationTransition(.zoom)`) on Vocabulary, Grammar, Kanji, Reading and Conversation |
| **Onboarding pages** | Pages slide in from the side (asymmetric move + fade), page dots animate (`.snappy 0.25`) |
| **Placement test** | Each question slides in from the right and out to the left; result screen scales in |

---

## 5. Screens

### Home
- Sections rise in one after another (`riseIn` 0 → 0.2 s).
- Streak flame **breathes** (pulse, repeating) until you've studied today, and **bounces up** when the streak grows.
- "Study today" → "Done today" cross-fades (`.bouncy`).
- Today headline digits roll (`.numericText`); goal ticks swap circle → checkmark (`.symbolEffect(.replace)`).
- Reviews tile count badge scales in.
- All tiles use `pressable` with a press sound.

### Quiz (Study, Today's session, level tests)
- Question slides in from the right, old one slides out to the left, with a swish sound.
- Right answer: the option pops slightly, a checkmark scales in from 20% with extra bounce, correct sound.
- Wrong answer: the option shakes, wrong sound.
- Explanation and Next button slide up from the bottom.
- Progress counter rolls.
- Results: trophy or icon bounces (repeating every 2 s when you pass), score card scales in.

### Flashcard reviews
- **3D card flip** around the vertical axis (`rotation3DEffect`, spring 0.5 s, bounce 0.25), with a swish and light haptic.
- After flipping, the card follows your finger and tilts as you drag; past 110 pt it flies off left (Again) or right (Good), otherwise springs back (`.bouncy`).
- The next card scales in from 92%.
- Rating buttons slide up after the flip. Finished screen icon bounces.

### Sentence building
- Word chips **fly** between the tray and the answer line (`matchedGeometryEffect`, `.snappy 0.3`).
- Wrong order: the answer line shakes. Right: the check bounces in.
- Next sentence slides in from the right; feedback slides up from the bottom.
- Particle pills pop when picked.

### Reading
- Tapped word flashes orange (`.easeInOut 0.3`); the word being read aloud gets a soft highlight (`.snappy 0.25`).
- Translation lines expand and collapse (`.snappy 0.3`); space for furigana is reserved, so lines don't jump.
- "Show where it says this" scrolls smoothly to the sentence and flashes it.
- Answers: correct pop and check bounce, as in Quiz. Finished badge scales in with a bounce.
- Word sheet bookmark pops.

### Conversation
- Locked conversations shake when tapped, with a warning haptic and "nuh-uh" sound.
- Unlocked count rolls; the lock icon swaps to unlocked (`.symbolEffect(.replace)`).
- During playback, the current line highlights with a bounce and the page follows it with a smooth scroll.
- Reading and Translation toggles expand and collapse lines.

### Kanji
- **Stroke order**: each stroke draws itself in turn (`trim`, 0.6 s per stroke, 60 fps) with a dot leading the pen.
- **Writing practice**: a correct stroke snaps in place (`.snappy 0.25`); a wrong one shows in red and fades away (`.easeOut 0.25`). Success and error haptics. Clear fades out.

### Kana
- Pressable chart cells and drill buttons; drills reuse the Quiz animations.

### Conjugation
- Option pills pop when turned on; setup sections rise in; drills reuse the Quiz animations (choose and type modes).

### Kanji Match
- Selected card grows to 103% with a green outline (`.snappy 0.2`) and a select tick.
- Right pair: both cards turn green, dim and pop slightly (`popOnChange`, strength 0.15), a check scales in, correct sound and success haptic.
- Mix-up: both cards flash red and shake (`ShakeEffect`), wrong sound and error haptic; the red fades after 0.45 s.
- A cleared board slides out to the left and the next slides in from the right, with a swish.
- Results scale in; stars bounce once; confetti for a perfect game or a new best time.
- Home tile and setup screen use `pressable` and `riseIn`.

### Progress page (Stats)
- Numbers count up; bars fill.
- 7-day review forecast bars **grow one by one** (spring 0.6 s, 0.05 s stagger after 0.5 s).
- Header icon bounces once.

### Calendar and goals
- Days with activity scale in; the goal-reached mark scales in with a bounce.
- Switching month or period animates (`.snappy`).

### Achievements
- Level card and badge grid rise in; XP and level numbers roll.
- Earned badges bounce when you open them.

### Level Completion Report
- Pops up as a sheet 3 s after the "complete" banner and its confetti, so they don't overlap.
- Certificate, "What you learned" and practice rows rise in one after another; the counts count up.

### Dictionary and camera scan
- Bookmark icon swaps with `.symbolEffect(.replace)`.
- Camera scan: the recognised line card slides up from the bottom; picking a word animates the selection (`.snappy`).

### Bookmarks (vocabulary, grammar, kanji)
- Removing a bookmark slides the card out; the list closes the gap (`.snappy 0.25`).

### Settings
- Toggles and sections animate open and closed (`.snappy`).

---

## 6. Haptics (`sensoryFeedback`)

| Haptic | When |
|---|---|
| Success | Marked learned, goal confetti, kanji written correctly |
| Error | Wrong kanji stroke |
| Warning | Tapping a locked conversation |
| Impact (medium) | Bookmark on, pill on |
| Impact (light) | Bookmark off, unmark learned, flashcard flip |
| Selection | Tab change, conversation line, reading word |
| Answer feedback | Right and wrong answers in Quiz, Reading and Placement |

---

## 7. Sounds (`Models/SoundEffects.swift`)

Synthesized, short and soft. Turned off with Settings → Sound effects. Added to buttons with `.tapSound(_:)`.

| Sound | When |
|---|---|
| `learned` | Rising two-note "pi-ping" when marking learned |
| `tap` | Soft "plip" for unmarking and small taps |
| `bookmark` / `unbookmark` | Bouncy "bloop" with a sparkle / falling "bloop" |
| `select` | Tiny wooden tick for tabs and options |
| `toggleOn` / `toggleOff` | Switches and pills |
| `press` | Light "pop" for main buttons and tiles |
| `swish` | Next question, flashcard flip |
| `correct` / `wrong` | Three-note bell / cartoony "bwoop" |
| `locked` | Cute "nuh-uh" |
| `unlock` / `celebrate` | Music-box run for unlocks / celebration sound for goals and level ups |

---

## 8. Reduce Motion

When **Settings → Accessibility → Motion → Reduce Motion** is on:
- `riseIn`, `CountUpText` and the forecast bars show their final state straight away.
- `popOnChange` and the learned-check pop and sparks are skipped (haptics still play).
- Confetti is skipped; banners still show.
- The flashcard flip changes without the 3D turn.
- Repeating bounces in Quiz, Sentences and Placement are turned off.

Files that check it: `Motion.swift`, `Celebration.swift`, `Quiz.swift`, `FlashcardReview.swift`, `SentenceBuilding.swift`, `ReadingPassage.swift`, `PlacementTestView.swift`, `Stats.swift`.

---

## 9. Adding a new animation

1. Use a shared piece first: `.pressable`, `.riseIn`, `.popOnChange`, `ShakeEffect`, `CountUpText`, `GrowingProgressBar`, `.cardScrollTransition()`.
2. Pick the curve from section 1: `.snappy` by default, `.bouncy` for playful moments.
3. Check `@Environment(\.accessibilityReduceMotion)` for anything that moves or repeats.
4. Add a matching haptic and `.tapSound(...)` if it's a tap.
5. For a celebration, call `show(_:sound:confetti:)` in `Celebration.swift` so it joins the banner queue.
6. Add it to this file.
