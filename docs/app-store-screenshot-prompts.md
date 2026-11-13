# SafeZone AR — App Store Screenshot Prompts (white set)

**Text-only prompts.** Each prompt generates a whole screenshot on its own, with no
screenshots or reference images attached. The UI described in each one is taken from
the real app.

**Size:** 1179 × 2556 px portrait. This is Apple's *required* iPhone size
("Dynamic Island, medium"). Apple's rules for it:
- up to 10 images
- PNG or JPEG
- no alpha channel

**Reference family:** *AI Home Design: Decor Interior* (21APP). Its set uses:
- a pure white background
- a two-line headline with the key word in a heavy brand colour and the rest in black
- two opening images that are full-bleed photos without a phone (a before/after split,
  and a large result with an inset "before" photo and an arrow)
- after those, phones with a soft coloured halo and one card popping out past the
  phone's edges
- "Before"/"After" label pills

Here the brand colour is safety orange `#ED6B2B` (`brandOrange`, the same orange as the
icon's mat), instead of violet.

The earlier blue-background set is kept in `app-store-screenshot-prompts-blue.md`.

Translated versions of this set are in [`store-art-prompts/`](store-art-prompts/README.md), one file
per App Store language. That folder also has the iOS 27 product page header and search results
images. They are generated from `store-art-prompts/build_prompts.py`, which checks that its English
output still matches the prompts below word for word.

## The set

| # | Headline (orange part in **bold**) | What the image shows | Real app feature behind it |
|---|---|---|---|
| 1 | **SafeZone** AR + two-line caption | Full-bleed room photo split by a divider: your room / the safety view, plus three legend cards | Review's photo-vs-3D divider, the AR zone view, and the map legend (Protection / Verify first / Avoid) |
| 2 | **Shake Test** / your own room | Large 3D cut-away bedroom mid-shake, with an inset photo of the real room and an arrow | Earthquake simulator on the scanned room |
| 3 | **Scan** Your / Room | Phone: RoomPlan scan over a real room | Guided RoomPlan scan |
| 4 | **Where** to / Take Cover | Phone: safety-map verdict; the verdict card pops out | "You have a protection spot" screen |
| 5 | **Fix** What / Falls First | Phone: Fix-it Plan; the Now → With the plan done row pops out | Fix-it Plan with re-scoring |
| 6 | **Earthquake** Mode / Works Offline | Phone: black Earthquake Mode screen | Earthquake Mode |
| 7 *(optional)* | **Private** by / Design | Phone: home screen | No backend, no account |

## How these prompts avoid the "AI-slop" look

1. **Every word is listed.** Each prompt quotes every string that may appear and
   forbids any other text, so no garbled filler copy.
2. **The UI matches the real app.** The prompts give its real labels, layout,
   colours and badge style (tinted capsule, coloured text).
3. **The photos are ordinary rooms**: lived-in, daylight, phone-camera realism.
   They are not glossy showroom renders with glowing shelves, which is the
   reference's own weak spot.
4. **The style block is identical every time.** The same type, colours, phone size,
   position and halo appear word for word in every prompt.
5. **At most one breakout card per image**, and it is always a real UI card.
6. **This category's clichés are banned by name:** cracks, rubble, collapsing
   buildings, sirens, sparkles, confetti, 3D emoji.

---

## 01 — Hero (no phone): "SafeZone AR"

```
Tall portrait App Store screenshot, 1179 x 2556 px. Background: plain pure white (#FFFFFF), edge to edge, no texture, no gradient.

Headline, centred near the top in a clean geometric grotesk like SF Pro Display, one line: "SafeZone" in heavy weight safety orange (#ED6B2B), followed by "AR" in heavy weight near-black (#141414). Cap height about 5% of the canvas height. Top margin about 6% of the canvas height. Under it, a two-line caption in medium weight near-black, about a third of the headline's size, centred: "Scan a room, see where to take cover" and "and what could fall in an earthquake." Spell everything exactly as written.

Below the caption, from about 22% of the canvas height down to about 80%, a full-width photograph that fades softly into the white background along its top edge. It shows an ordinary, tidy, lived-in living room in soft daylight, shot at standing eye height with a phone's main camera: a grey fabric sofa on the left, a sturdy rectangular oak dining table with four chairs in the middle, a tall, narrow wooden bookcase full of books against the right wall, and a window with a plain curtain at the back. Natural colours, a little everyday clutter, no dramatic lighting, no LED strips, not a showroom.

A thin vertical white line splits the photo exactly down the middle, with a small round white handle at its centre carrying a left-right arrow icon. The left half is the plain photo. The right half is the same photo with the app's safety view drawn on top, flat and translucent, like an AR layer:
- the floor under the dining table is filled with translucent green (#058759 at 40%) with a thin solid green edge, and above the table floats a solid green circle with a thin white ring and a white "1";
- the bookcase is wrapped in a translucent red (#C7261F at 30%) box with a thin red edge, with a small red circle badge holding a white bookshelf icon above it;
- the bottom of the window frame is traced with a thin cyan (#2BC4E8) line.
At the top of each half, a small rounded label pill: on the left, dark grey (#3A3A3C) with white text "Your room"; on the right, safety orange (#ED6B2B) with white text "Safety view".

Along the bottom of the canvas, overlapping the lower edge of the photo, three rounded-square thumbnail cards side by side. Each has a thick white border and a soft, short shadow, and each is a close crop of the same room. Each has a small white pill label at its bottom with a coloured dot and near-black text:
- left card: the oak dining table with its green floor patch, label "Protection" with a green dot;
- middle card: a low wooden side cabinet with an amber (#B36B00 at 35%) floor patch, label "Verify first" with an amber dot;
- right card: the tall bookcase in its red box, label "Avoid" with a red dot.

Only the words in quotes appear in the image. Leave out: phones, hands, people, cracks, rubble, collapsing walls, sparkles, glow, lens flare, confetti, 3D emoji, logos, watermarks, App Store badges, misspelled or invented words.
```

---

## 02 — Full-bleed (no phone): "Shake Test your own room"

```
Tall portrait App Store screenshot, 1179 x 2556 px. Background: plain pure white (#FFFFFF), edge to edge, no texture, no gradient.

Headline, centred near the top in a clean geometric grotesk like SF Pro Display, two lines of equal size. Line 1: "Shake Test" in heavy weight safety orange (#ED6B2B). Line 2: "your own room" in regular weight near-black (#141414). Cap height about 4.5% of the canvas height. Top margin about 6% of the canvas height. Spell everything exactly as written.

The lower 75% of the canvas is filled by a large 3D model of a bedroom, as the app draws it: a cut-away dollhouse view from above at a 45-degree angle, softly modelled, matte, simplified, on a square light-oak floor (#E9D3B0), with translucent off-white walls. The top of the model fades softly into the white background. The room holds a double bed with a white duvet, a chest of drawers with a small TV on it, and a wardrobe. Beside the bed, a tall, narrow oak bookcase, tinted soft red (#C7261F at 35%), is caught mid-fall, tipped about 20 degrees toward the bed, with two or three books sliding off. A very light motion blur appears on the moving pieces only.

In the upper right, overlapping the top of the model, a rounded-square inset card with a thick white border and a soft, short shadow. It holds an ordinary daylight phone photo of the same real bedroom: the bed, the bookcase beside it, the chest of drawers with the TV. A small dark grey (#3A3A3C) pill with white text "Your room" sits on its top edge. A smooth, hand-drawn-looking white arrow with a soft shadow curves from the inset card down into the 3D model.

Lower left, a small white rounded chip with a soft shadow, near-black bold text "Intensity VIII · Severe", and a small red seismograph icon before it.

Only the words in quotes appear in the image. Leave out: phones, hands, people, cracks in the walls, rubble, dust clouds, fire, shake lines, sparkles, glow, confetti, logos, watermarks, App Store badges, misspelled or invented words.
```

---

## 03 — Phone: "Scan Your Room"

```
Tall portrait App Store screenshot, 1179 x 2556 px. Background: plain pure white (#FFFFFF), edge to edge, no texture, no gradient.

Headline, centred near the top in a clean geometric grotesk like SF Pro Display, two lines of equal size. Line 1: "Scan" in heavy weight safety orange (#ED6B2B), then "Your" in regular weight near-black (#141414). Line 2: "Room" in regular weight near-black. Cap height about 4.5% of the canvas height. Top margin about 6% of the canvas height. Spell everything exactly as written.

Phone: a modern iPhone with a thin black bezel, a dark graphite frame and a Dynamic Island, seen perfectly straight-on, with no tilt, no perspective, and no reflection or glare on the screen. It is centred and about 80% of the canvas width. Its top edge is at about 22% of the canvas height, and its lower part runs off the bottom edge of the canvas. Around the phone's outline, a very soft, wide, faint orange (#ED6B2B at about 15%) halo, like a coloured shadow, with no rays and no sparkle. Status bar: "9:41", full signal, full battery.

On the screen: a live camera view of an ordinary, tidy, lived-in living room in soft daylight, from standing eye height: a grey fabric sofa, a low wooden coffee table, a tall wooden bookcase with books, and a window with a plain curtain. Natural colours, nothing staged. Drawn over the camera image, Apple RoomPlan style: crisp, thin white lines trace where the walls meet the floor and the ceiling, and clean white 3D outline boxes hug the sofa, the coffee table and the bookcase.

App interface over the camera view:
- Top left, a frosted dark capsule button with white text "Cancel".
- Near the top, a frosted dark rounded panel with three counters side by side, each a white number over a small white label: "4" over "Walls", "1" over "Windows", "6" over "Objects".
- At the bottom, a wide white capsule button with near-black text "Finish Scan".

Only the words in quotes appear in the image. Leave out: hands holding the phone, a second phone, people, glowing scan beams, laser grids, point clouds, sparkles, lens flare, confetti, logos, watermarks, App Store badges, misspelled or invented words.
```

---

## 04 — Phone: "Where to Take Cover"

```
Tall portrait App Store screenshot, 1179 x 2556 px. Background: plain pure white (#FFFFFF), edge to edge, no texture, no gradient.

Headline, centred near the top in a clean geometric grotesk like SF Pro Display, two lines of equal size. Line 1: "Where" in heavy weight safety orange (#ED6B2B), then "to" in regular weight near-black (#141414). Line 2: "Take Cover" in regular weight near-black. Cap height about 4.5% of the canvas height. Top margin about 6% of the canvas height. Spell everything exactly as written.

Phone: a modern iPhone with a thin black bezel, a dark graphite frame and a Dynamic Island, seen perfectly straight-on, with no tilt, no perspective, and no reflection or glare on the screen. It is centred and about 80% of the canvas width. Its top edge is at about 22% of the canvas height, and its lower part runs off the bottom edge of the canvas. Around the phone's outline, a very soft, wide, faint orange (#ED6B2B at about 15%) halo, like a coloured shadow, with no rays and no sparkle. Status bar: "9:41", full signal, full battery.

On the screen, a flat, light iOS interface on a warm off-white background (#F4F2EE), with white cards with large rounded corners and near-black text (#141414) in SF Pro:
- Top bar: a round white back-chevron button on the left, a round white "•••" button on the right, and centred between them the title "Living Room" with the grey subtitle "Safety map".
- A card whose top half is tinted pale mint green, fading to white. In it: a pale green capsule with a small green shield-check icon and green text "You have a protection spot"; then a solid green (#058759) circle with a white "1" beside the large bold text "Under the sturdy table"; then a rounded light-grey tile with a simple flat pictogram of a blue figure on hands and knees under a brown table, next to grey text "Drop to your hands and knees, crawl under the table, and hold on to a leg with one hand."
- Below it, a white card with a red circle holding a white seismograph icon and the bold text "Earthquake Test", a thin red seismograph line, flat on the left and spiking on the right, and a wide deep-red (#B3221C) capsule button with a white play icon and white text "Simulate an Earthquake".

Breakout: the green protection-spot card is shown enlarged, floating in front of the phone at its own height and reaching a little past both sides of the phone, with a soft drop shadow. The content is the same as on screen.

Only the words in quotes appear in the image. Leave out: people other than the small pictogram figure, hands, cracks, rubble, sparkles, glow, confetti, extra cards, logos, watermarks, App Store badges, misspelled or invented words.
```

---

## 05 — Phone: "Fix What Falls First"

```
Tall portrait App Store screenshot, 1179 x 2556 px. Background: plain pure white (#FFFFFF), edge to edge, no texture, no gradient.

Headline, centred near the top in a clean geometric grotesk like SF Pro Display, two lines of equal size. Line 1: "Fix" in heavy weight safety orange (#ED6B2B), then "What" in regular weight near-black (#141414). Line 2: "Falls First" in regular weight near-black. Cap height about 4.5% of the canvas height. Top margin about 6% of the canvas height. Spell everything exactly as written.

Phone: a modern iPhone with a thin black bezel, a dark graphite frame and a Dynamic Island, seen perfectly straight-on, with no tilt, no perspective, and no reflection or glare on the screen. It is centred and about 80% of the canvas width. Its top edge is at about 22% of the canvas height, and its lower part runs off the bottom edge of the canvas. Around the phone's outline, a very soft, wide, faint orange (#ED6B2B at about 15%) halo, like a coloured shadow, with no rays and no sparkle. Status bar: "9:41", full signal, full battery.

On the screen, a flat, light iOS interface on a warm off-white background (#F4F2EE), with white cards with large rounded corners and near-black text (#141414) in SF Pro:
- Centred title "Fix-it Plan" with the grey subtitle "Secure what would fall first".
- A white card with a green (#058759) progress ring a quarter full, "25%" in its centre, next to the bold text "1 of 4 fixes done" and the grey text "About 35 minutes left".
- A small grey section label "Bedroom".
- A white card with two small columns joined by a grey right-arrow. Left: grey "Now" over a pale red capsule badge with a red icon and red text "Severe". Right: grey "With the plan done" over a pale green capsule badge with a green icon and green text "Low".
- Three white rounded task rows, each with a circle checkbox on the left:
  1. empty circle, bold "Anchor it to the wall", grey bookshelf icon with grey "Bookcase", then two small grey chips "15 min" and "Low cost";
  2. empty circle, bold "Strap the TV down", grey TV icon with grey "TV", then chips "10 min" and "Low cost";
  3. filled green check circle, struck-through grey "Put heavy things on the bottom shelves", grey bookshelf icon with grey "Bookcase".

Breakout: the "Now → With the plan done" card is shown enlarged, floating in front of the phone at its own height and reaching a little past both sides of the phone, with a soft drop shadow. A small dark grey (#3A3A3C) pill "Before" sits over its left half, and a small orange (#ED6B2B) pill "After" over its right half, both with white text.

Only the words in quotes appear in the image. Leave out: people, hands, tools, drills, screws, cracks, rubble, sparkles, glow, confetti, extra rows, logos, watermarks, App Store badges, misspelled or invented words.
```

---

## 06 — Phone: "Earthquake Mode Works Offline"

```
Tall portrait App Store screenshot, 1179 x 2556 px. Background: plain pure white (#FFFFFF), edge to edge, no texture, no gradient.

Headline, centred near the top in a clean geometric grotesk like SF Pro Display, two lines of equal size. Line 1: "Earthquake" in heavy weight safety orange (#ED6B2B), then "Mode" in regular weight near-black (#141414). Line 2: "Works Offline" in regular weight near-black. Cap height about 4.5% of the canvas height. Top margin about 6% of the canvas height. Spell everything exactly as written.

Phone: a modern iPhone with a thin black bezel, a dark graphite frame and a Dynamic Island, seen perfectly straight-on, with no tilt, no perspective, and no reflection or glare on the screen. It is centred and about 80% of the canvas width. Its top edge is at about 22% of the canvas height, and its lower part runs off the bottom edge of the canvas. Around the phone's outline, a very soft, wide, faint orange (#ED6B2B at about 15%) halo, like a coloured shadow, with no rays and no sparkle. Status bar in white: "9:41", full signal, full battery.

On the screen, the app's Earthquake Mode: a pure black, high-contrast interface.
- Top: a round outlined white "×" button on the left, the white semibold title "Earthquake Mode" in the centre, and a round outlined white flashlight button on the right.
- A row of capsule chips: "Indoors" selected as a white capsule with black text, then "In bed", "Wheelchair", "Outdoors" as dark grey capsules with white text.
- Three large stacked rows, each with a simple flat pictogram on the left and a huge, heavy white word on the right:
  1. A person dropping to hands and knees: "DROP".
  2. The person crawling under a sturdy table: "COVER".
  3. The person under the table holding one table leg, the other arm over the head and neck: "HOLD ON".
  The pictograms follow the plain, friendly style of official earthquake-drill posters: a light-blue (#D6E3F5) figure and a warm brown (#B5651D) table, flat shapes, no outlines, no faces.
- Near the bottom, a dark grey rounded card with a small grey all-caps label "YOUR SAVED SPOTS", a small green dot, the white bold text "Under the sturdy table" and the grey text "Living Room".

Only the words in quotes appear in the image. Leave out: red flashing, sirens, alarm icons, cracks, rubble, collapsing buildings, people in panic, sparkles, glow, confetti, logos, watermarks, App Store badges, misspelled or invented words.
```

---

## 07 *(optional)* — Phone: "Private by Design"

```
Tall portrait App Store screenshot, 1179 x 2556 px. Background: plain pure white (#FFFFFF), edge to edge, no texture, no gradient.

Headline, centred near the top in a clean geometric grotesk like SF Pro Display, two lines of equal size. Line 1: "Private" in heavy weight safety orange (#ED6B2B), then "by" in regular weight near-black (#141414). Line 2: "Design" in regular weight near-black. Cap height about 4.5% of the canvas height. Top margin about 6% of the canvas height. Spell everything exactly as written.

Phone: a modern iPhone with a thin black bezel, a dark graphite frame and a Dynamic Island, seen perfectly straight-on, with no tilt, no perspective, and no reflection or glare on the screen. It is centred and about 80% of the canvas width. Its top edge is at about 22% of the canvas height, and its lower part runs off the bottom edge of the canvas. Around the phone's outline, a very soft, wide, faint orange (#ED6B2B at about 15%) halo, like a coloured shadow, with no rays and no sparkle. Status bar: "9:41", full signal, full battery.

On the screen, the app's home screen on a warm off-white background (#F4F2EE), near-black text (#141414) in SF Pro:
- Top: a round white "?" button on the left, a round white gear button on the right, and centred the title "SafeZone AR" with the grey subtitle "Be ready before it shakes".
- A large card with a deep red gradient (#D93A2B to #A3171A) and big rounded corners. Top left, a white warning-triangle icon in a soft circle. Top right, a translucent white capsule "Works offline". Across the middle, a thin white seismograph line, flat on the left and spiking on the right. Bottom left, the bold white title "Earthquake Now" and the white text "Drop, Cover, Hold On guidance in one tap". Bottom right, a white circle with a red diagonal arrow.
- A white card titled "Getting Started" with an orange progress ring showing "1/3" and three grey rounded rows: a black check circle with struck-through "Scan a room"; a "2" circle with "Answer the safety questions"; a "3" circle with "Practice Drop, Cover, Hold On".
- At the bottom of the visible screen, a floating frosted-glass dock with five icons: a house in a black circle, stacked layers, a large orange (#ED6B2B) circle with a white scan-frame icon in the centre, an open book, and a checklist.

Breakout: a small white rounded chip floating over the phone's upper right edge, with a soft drop shadow, a small grey iPhone icon and near-black text "No account. No tracking."

Only the words in quotes appear in the image. Leave out: padlocks, shields, lock icons, sparkles, glow, confetti, people, hands, logos, watermarks, App Store badges, misspelled or invented words.
```

---

## Generating at 1179 × 2556

| Tool | Setting | Add to the prompt |
|---|---|---|
| Midjourney | `--ar 6:13 --style raw --stylize 50` (within 0.05% of 1179:2556) | nothing |
| Gemini / Nano Banana Pro | 9:16 at 4K | "Keep all text, the phone, thumbnail cards and any breakout card inside a centred column 82% of the canvas width; the side margins are plain white." |
| ChatGPT / GPT-image | 1024 × 1536 (2:3) | the same sentence, with **69%**. Results will be soft after upscaling. |

Then crop the sides evenly, resize to the exact size and save as JPEG, which has no
alpha channel:

```bash
for IN in screenshots/generated/*.png; do OUT="${IN%.png}-1179x2556.jpg"; W=$(sips -g pixelWidth "$IN" | tail -1 | awk '{print $2}'); H=$(sips -g pixelHeight "$IN" | tail -1 | awk '{print $2}'); CW=$(python3 -c "print(round($H*1179/2556))"); sips -s format jpeg -s formatOptions 92 --cropToHeightWidth "$H" "$CW" "$IN" --out "$OUT" >/dev/null && sips -z 2556 1179 "$OUT" >/dev/null && sips -g pixelWidth -g pixelHeight "$OUT"; done
```

## Before uploading

Check each image in this order, and regenerate if any check fails:
1. **Spelling.** Every word is spelled right, and no invented words appear.
2. **The phone is straight and correct.** No tilt and no extra phones.
3. **The UI matches the real screen.** Compare against the simulator captures in
   `screenshots/raw/`.
4. **The set looks consistent.** The headline size, orange and phone position match
   when you view the images side by side.

If only the headline is wrong, delete it from the prompt and set the type yourself in
Figma or Keynote: SF Pro Display, the key word Heavy in `#ED6B2B`, the rest Regular in
`#141414`.
