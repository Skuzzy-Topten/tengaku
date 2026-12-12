# TenGaku — Third-party data, libraries and services

Everything TenGaku uses that was made by someone else, with its licence and what that licence asks of us.

---

## 1. Data (bundled in the app)

| What | Used for | Licence | What we must do | Status |
|---|---|---|---|---|
| **KanjiVG** — [kanjivg.tagaini.net](https://kanjivg.tagaini.net) (`Data/KanjiVG/`) | Kanji and kana stroke order, writing practice | CC BY-SA 3.0 | Credit KanjiVG; keep the data under the same licence | ✅ Settings → Credits, website footer |
| **JMdict** — [EDRDG](https://www.edrdg.org/wiki/index.php/JMdict-EDICT_Dictionary_Project) (`Data/Dictionary/dictionary.sqlite`) | Dictionary words (~200,000) | CC BY-SA 4.0 ([EDRDG licence](https://www.edrdg.org/edrdg/licence.html)) | Credit in the app (separate screen) **and** on the website; link to the licence; don't claim copyright; **update regularly** | ✅ credit · ⚠️ rebuild before each release |
| **KANJIDIC2** — [EDRDG](https://www.edrdg.org/wiki/index.php/KANJIDIC_Project) (same file) | Dictionary kanji (~13,000) | CC BY-SA 4.0 (same licence) | Same as JMdict. English meanings only (other languages have other owners) | ✅ credit · ⚠️ rebuild before each release |

**Our own content** (not third-party): vocabulary, grammar, kanji lists, conversations, reading passages and sentences in `Data/`.

## 2. Apple frameworks (part of iOS)

Covered by the Apple Developer Agreement. No credit needed.

| Framework | Used for |
|---|---|
| SwiftUI, UIKit | The whole interface |
| AVFoundation | Japanese text-to-speech, sound effects |
| VisionKit (Live Text) | Camera scan in the dictionary |
| SQLite (built into iOS) | Reading the dictionary file |
| UserNotifications | Daily reminders |
| StoreKit | App Store rating prompt |
| Combine, Foundation, UniformTypeIdentifiers | Data, storage, backup import/export |

**No third-party Swift packages** are used in the app.

## 3. Website (`tengaku-website`)

| What | Used for | Licence |
|---|---|---|
| Next.js, React | The site | MIT |
| Tailwind CSS | Styling | MIT |
| Motion | Animations | MIT |
| TypeScript | Code | Apache 2.0 |
| Inter, Noto Serif JP (Google Fonts) | Fonts | SIL Open Font License |
| Vercel Analytics, Speed Insights | Visit and speed statistics | Vercel service terms |
| Vercel | Hosting | Vercel service terms |

MIT, Apache and OFL only need their licence notice kept with the code, which the npm packages already include. No visible credit needed.

---

## Before each App Store release
1. Re-download `JMdict_e.gz` and `kanjidic2.xml.gz` into `Tools/source/` and run `Tools/BuildDictionary.swift` (steps at the top of that file).
2. Check the credits are still in Settings → Credits, on the dictionary screens and in the website footer.
3. If you add any new data, font, sound or package, add it here.
