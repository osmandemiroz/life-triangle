# SafeZone AR: App Store art prompts in every language

Text-only image prompts in the same white style as `../app-store-screenshot-prompts.md`, for every
language the listing ships in, plus French and Brazilian Portuguese. Each language file holds:

- the **7 screenshots** (1179 × 2556);
- a **product page header** (3840 × 1646, 21:9) and a **search results** image (3840 × 2560, 3:2).
  These are the two creative-asset slots App Store Connect added for iOS 27;
- an optional **universal** image (5244 × 2950, PNG) that fills both slots. It has no text, so it is
  the same in every language.

Every prompt stands alone: paste it into the generator with no reference images.

## Files

| File | App Store Connect localization | Text drawn in the art | Text on the phone screens |
|---|---|---|---|
| [en.md](en.md) | en-US, en-GB, en-AU | English | English |
| [tr.md](tr.md) | tr | Turkish | **Turkish** |
| [ja.md](ja.md) | ja | Japanese | English |
| [zh-Hant.md](zh-Hant.md) | zh-Hant | Traditional Chinese | English |
| [ko.md](ko.md) | ko | Korean | English |
| [es-MX.md](es-MX.md) | es-MX | Spanish (Mexico) | English |
| [fr-FR.md](fr-FR.md) | fr-FR | French | English |
| [pt-BR.md](pt-BR.md) | pt-BR | Portuguese (Brazil) | English |
| [it.md](it.md) | it | Italian | English |
| [el.md](el.md) | el | Greek | English |
| [id.md](id.md) | id | Indonesian | English |
| [th.md](th.md) | th | Thai | English |
| [he.md](he.md) | he | Hebrew (right to left, layout mirrored) | English |
| [ar-SA.md](ar-SA.md) | ar-SA | Arabic (right to left, layout mirrored) | English |
| [ro.md](ro.md) | ro | Romanian | English |
| [hr.md](hr.md) | hr | Croatian | English |

The English screenshot prompts are word for word the ones in `../app-store-screenshot-prompts.md`,
and `build_prompts.py` refuses to write anything if they drift.

### What is translated, and what is not

- **Translated:** headlines, the hero caption, and every marketing label drawn *outside* the
  phone: the "Your room" / "Safety view" pills, the three legend cards, the intensity chip, the
  Before/After pills and the privacy chip. Wording follows each locale's App Store description, so
  the art and the listing use the same terms.
- **Not translated:** text *on* the phone screen, and on cards enlarged from it. That is the app's
  real interface, which ships in English and Turkish only. A Japanese screen would promise a Japanese
  interface the app doesn't have, which misleads buyers and invites low ratings and review
  questions. Turkish screens use the shipping Turkish strings from `Localizable.xcstrings`. If the app
  is localized into another language later, add a `UI_xx` table in `build_prompts.py` and point that
  locale at it.
- **Right-to-left (he, ar-SA):** the headline and caption are set right to left, and the before/after
  split, the legend cards, the inset photo and the search-result card are mirrored. The phone itself
  is not mirrored, because its interface is English.

The translations were drafted to match the listing copy, but have a native speaker read each headline
before uploading, especially Hebrew, Arabic, Thai and Greek.

## Sizes and Apple's rules

| Slot | Size | Format | Safe area (key content must be inside) |
|---|---|---|---|
| Screenshot | 1179 × 2556 | JPEG or PNG, no alpha | n/a |
| Product page header | 3840 × 1646 (21:9) | JPEG or PNG, no alpha | 1646 × 661 at (1097, 493): 29–71% of the width, 30–70% of the height |
| Search results | 3840 × 2560 or 1920 × 1280 (3:2) | JPEG or PNG, no alpha | 2168 × 1030 at (836, 765): 22–78% of the width, 30–70% of the height |
| Universal (both slots) | 5244 × 2950 (16:9) | **PNG only**, no alpha | 1402 × 962 at (1921, 660): 37–63% of the width, 22–55% of the height |

Safe areas are from Apple's
[Creative assets specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/creative-assets-specifications).
Each prompt states its safe area in percentages, and the composition keeps everything important inside it.

Apple's [asset best practices](https://developer.apple.com/app-store/asset-best-practices/) for the
header and search results images, all of which the prompts follow:
- one clear idea, with the focal point centred;
- short text that adds to the picture rather than describing it;
- art suitable for a 4+ age rating;
- no prices, website addresses, © symbols, unverifiable claims, other platforms' logos, or Apple
  awards;
- localize for the languages the app supports. For SafeZone AR that is English and Turkish. The
  other languages are optional; without a search results image, the App Store shows the localized
  screenshots in search instead.

## Generating

Text in non-Latin scripts (ja, zh-Hant, ko, th, he, ar-SA, el) comes out best in **GPT-image** or
**Gemini / Nano Banana Pro**. Midjourney garbles these scripts, so use it only for Latin-script
languages, or for the text-free universal image.

| Slot | Midjourney | Gemini / Nano Banana Pro | ChatGPT / GPT-image |
|---|---|---|---|
| Screenshot | `--ar 6:13 --style raw --stylize 50` | 9:16 at 4K, and add: "Keep all text, the phone, thumbnail cards and any breakout card inside a centred column 82% of the canvas width; the side margins are plain white." | 1024 × 1536, and add the same sentence with **69%** |
| Header | `--ar 21:9 --style raw --stylize 50`, then upscale | 21:9 at 4K | No 21:9 option, and a crop of 1536 × 1024 is too small for 3840 px; use another tool |
| Search results | `--ar 3:2 --style raw --stylize 50`, then upscale | 3:2 at 4K | 1536 × 1024, then export at **1920 × 1280**, the smallest accepted size, which stays sharp |
| Universal | `--ar 16:9 --style raw --stylize 50`, then upscale | 16:9 at 4K | Too small for 5244 px; use another tool |

If a headline keeps coming out wrong, delete the headline paragraph and the Language paragraph from
the prompt, generate the image without text, and set the headline yourself in Figma or Keynote:
- **Latin and Greek:** SF Pro Display;
- **Japanese:** Hiragino Sans;
- **Traditional Chinese:** PingFang TC;
- **Korean:** Apple SD Gothic Neo;
- **Thai:** Noto Sans Thai;
- **Hebrew:** SF Hebrew;
- **Arabic:** SF Arabic.

In every script, the key word is Heavy in `#ED6B2B` and the rest is Regular in `#141414`.

## Resizing to the exact size

`fit-image.sh` centre-crops to the right aspect ratio, resizes to the exact pixel size, and strips the
alpha channel. App Store Connect rejects images that have one.

```bash
docs/store-art-prompts/fit-image.sh 1179 2556 jpeg in.png ja-03.jpg
```

```bash
docs/store-art-prompts/fit-image.sh 3840 1646 jpeg in.png header-ja.jpg
```

```bash
docs/store-art-prompts/fit-image.sh 3840 2560 jpeg in.png search-ja.jpg
```

```bash
docs/store-art-prompts/fit-image.sh 5244 2950 png in.png universal.png
```

## Before uploading

Regenerate the image if any of these checks fails:
1. **Spelling.** Every word matches the prompt character for character. In right-to-left and Thai
   text, also check letter order, joining and tone marks.
2. **Phone screens.** They are English (Turkish in `tr`), match the simulator captures in
   `screenshots/raw/`, and the phone is straight, with no extra phones.
3. **Safe areas.** Check the header and search results images in App Store Connect's Preview on
   iPhone and iPad, in light and dark mode.
4. **Consistency.** The headline size, orange and phone position match the English set side by
   side.
5. **Size and alpha.** `fit-image.sh` prints both; the size must be exact and alpha `no`.

Where each image goes:
- The English set serves en-US, en-GB and en-AU.
- The header and search results images can be set per localization.

## Editing

Change `build_prompts.py`, never the generated `.md` files, then run:

```bash
python3 docs/store-art-prompts/build_prompts.py
```

It rewrites every language file. It stops with an error if the English screenshot prompts no longer
match `../app-store-screenshot-prompts.md`. It also warns when a translated headline line is long
enough that the prompt has to ask the generator to shrink it.
