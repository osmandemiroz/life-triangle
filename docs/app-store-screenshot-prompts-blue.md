# SafeZone AR — App Store Screenshot Prompts

**Text-only prompts.** Each prompt generates a whole screenshot on its own, with no
screenshots or reference images attached. The UI described in each one is taken from
the real app (iPhone 17 Pro simulator, sample room). The generated phone screens should
therefore match what users will actually see.

**Target size:** 1179 × 2556 px portrait. This is Apple's *required* iPhone size
("Dynamic Island, medium": iPhone 14 Pro – 18 Pro, 15, 16, 17). Apple's rules for it:
- up to 10 images
- PNG or JPEG
- **no alpha channel**

**Reference family:** *Room Scanner 3D – LiDAR App* (PaoApps). Its set uses:
- one bold background colour
- a large white two-line headline (heavy first line, lighter second line)
- a phone running off the bottom edge
- real AR UI on the screen
- an illustrated 3D room as the opening image

## The set

| # | Headline (line 1 / line 2) | What the image shows |
|---|---|---|
| 1 | **Find Your Cover Spot** / before the ground shakes | Hero: 3D cut-away room with the protection spot and hazards, no phone |
| 2 | **Scan Your Room** / with your iPhone's LiDAR | RoomPlan scan in progress over a real room |
| 3 | **Map Every Hazard** / and the best place to take cover | Safety map floor plan, with the top cover spot card popping out |
| 4 | **Shake Your Room** / see what topples, in 3D | Earthquake simulator mid-shake |
| 5 | **Secure What Falls** / worst first, with the fix | Ranked results list |
| 6 | **Drop, Cover, Hold On** / one tap, even offline | Earthquake Mode (black screen) |
| 7 *(optional)* | **Private by Design** / no account, no tracking | Home screen |

**Background colour:** `#2E5B76`, a deep steel blue.
- It matches the blue in icon Prompt A (`docs/app-icon-prompts.md`).
- It makes the app's warm off-white UI and orange accents stand out.
- It doesn't fight the app's red and green safety colours.
- If you pick the orange icon, swap every `#2E5B76` below for `#C2521A` (`actionOrange`).

---

## How these prompts avoid the "AI-slop" look

1. **Every word is listed.** Each prompt quotes every string that may appear and
   forbids any other text. Garbled filler text is the most obvious AI tell, so lines
   that would have been small body copy are left out rather than invented.
2. **The UI matches the real app.** The prompts give the real labels, layout order,
   colours (`#F4F2EE` canvas, `#141414` ink, green `#058759`, amber `#B36B00`,
   red `#C7261F`, window cyan) and numbers.
3. **The phone is flat and front-on.** There is no tilt, perspective or glare, so
   the screen content can't warp.
4. **The style block is identical every time.** The same background, type, phone
   size and position appear word for word in each prompt, so the seven images read
   as one set.
5. **At most one breakout element per image**, and it is always a real UI card,
   never decoration.
6. **This category's clichés are banned by name:** sparkles, glow, confetti, 3D
   emoji, cracked earth, collapsing buildings, shields.
7. **Photo areas are kept plain.** The camera view in #2 is an ordinary, tidy,
   lived-in room in daylight, not a showroom render.

---

## 01 — Hero: "Find Your Cover Spot"

```
Tall portrait App Store screenshot, 1179 x 2556 px. Background: one flat, solid deep steel blue (#2E5B76), edge to edge. No gradient, no glow, no texture, no shapes.

Headline, centred at the top, white, in a heavy geometric sans-serif like SF Pro Display Heavy. Line 1, large: "Find Your Cover Spot". Line 2, the same typeface at regular weight, about 60% of line 1's size, white at 85% opacity: "before the ground shakes". Top margin about 7% of the canvas height. Spell both lines exactly as written.

Below the headline, filling the lower 72% of the canvas and running off the left, right and bottom edges: a cut-away 3D living room seen from above at a 45-degree isometric angle, like an architect's dollhouse model with the two front walls removed. Softly modelled, matte, simplified like a clean 3D illustration, not a photograph. Warm light-oak floor (#E9D3B0). Matte off-white plaster walls (#F4F2EE). The back wall has a wide window with a thin pale-blue glass pane and a cyan (#2BC4E8) sill line. Furniture: a grey three-seat sofa against the left wall; in the centre, a sturdy rectangular oak dining table with four plain oak chairs; a tall, narrow oak bookcase against the right wall; a flat TV on a low oak cabinet against the back wall.

Safety overlays, flat and clean like an app's AR layer:
- On the floor directly under the dining table, a translucent green (#058759 at 35%) rounded rectangle with a thin solid green edge. Above the table floats a solid green circle with a thin white ring and a white number "1".
- The floor in front of the bookcase and along the window wall is tinted translucent red (#C7261F at 22%) with thin dashed red edges.
- Two floating white rounded label chips with soft, short shadows, set in SF Pro semibold, near-black text (#141414). Above the table: a small green shield-with-checkmark icon and "Under the sturdy table". Above the bookcase: a small red warning-triangle icon and "May topple".

Light: soft, even daylight from the upper left, gentle contact shadows under every piece of furniture.

Only the words in quotes appear in the image. Leave out: phones, hands, people, sparkles, glow, lens flare, confetti, 3D emoji, cracks, rubble, collapsing walls, shields other than the small icon, extra labels, logos, watermarks, App Store badges, misspelled or invented words.
```

---

## 02 — "Scan Your Room"

```
Tall portrait App Store screenshot, 1179 x 2556 px. Background: one flat, solid deep steel blue (#2E5B76), edge to edge. No gradient, no glow, no texture, no shapes.

Headline, centred at the top, white, in a heavy geometric sans-serif like SF Pro Display Heavy. Line 1, large: "Scan Your Room". Line 2, the same typeface at regular weight, about 60% of line 1's size, white at 85% opacity: "with your iPhone's LiDAR". Top margin about 7% of the canvas height. Spell both lines exactly as written.

Phone: a modern iPhone with a thin black bezel, rounded corners and a Dynamic Island, seen perfectly straight-on, with no tilt, no perspective, and no reflection or glare on the screen. It is centred and about 80% of the canvas width. Its top edge sits just under the headline at about 23% of the canvas height, and its lower part runs off the bottom edge of the canvas. Soft, short shadow behind it. Status bar: "9:41", full signal, full battery.

On the screen: a live camera view of an ordinary, tidy, lived-in living room in soft daylight, photographed from standing eye height with an iPhone's main camera. Visible: a grey fabric sofa, a low wooden coffee table, a tall wooden bookcase with a few books, and a window with a plain curtain. Natural colours, nothing staged. Drawn over the camera image, Apple RoomPlan style: crisp, thin white lines trace where the walls meet the floor and the ceiling, and clean white 3D outline boxes hug the sofa, the coffee table and the bookcase.

App interface on top of the camera view:
- Top left, a frosted dark capsule button with white text "Cancel".
- Near the top, three small frosted dark rounded counters side by side with white text: "4 Walls", "1 Window", "6 Objects".
- At the bottom, a wide white capsule button with near-black text "Finish Scan".

Only the words in quotes appear in the image. Leave out: hands holding the phone, a second phone, people, glowing scan beams, laser grids, point clouds, sparkles, lens flare, confetti, logos, watermarks, App Store badges, misspelled or invented words.
```

---

## 03 — "Map Every Hazard"

```
Tall portrait App Store screenshot, 1179 x 2556 px. Background: one flat, solid deep steel blue (#2E5B76), edge to edge. No gradient, no glow, no texture, no shapes.

Headline, centred at the top, white, in a heavy geometric sans-serif like SF Pro Display Heavy. Line 1, large: "Map Every Hazard". Line 2, the same typeface at regular weight, about 60% of line 1's size, white at 85% opacity: "and the best place to take cover". Top margin about 7% of the canvas height. Spell both lines exactly as written.

Phone: a modern iPhone with a thin black bezel, rounded corners and a Dynamic Island, seen perfectly straight-on, with no tilt, no perspective, and no reflection or glare on the screen. It is centred and about 80% of the canvas width. Its top edge sits just under the headline at about 23% of the canvas height, and its lower part runs off the bottom edge of the canvas. Soft, short shadow behind it. Status bar: "9:41", full signal, full battery.

On the screen, a flat, light iOS interface on a warm off-white background (#F4F2EE), white cards with large rounded corners, near-black text (#141414) in SF Pro:
- Top bar: a round white back-chevron button on the left, a round white "•••" button on the right, and centred between them the title "Living Room" with the grey subtitle "Safety map".
- A white card holding a segmented control with three labels, "Protection", "Hazards", "All", where "All" is selected as a black pill with white text.
- Under it, a top-down floor plan of a rectangular room on a light grey floor, drawn with thick near-black walls. In the centre, a green (#058759) rectangle with a white-ringed green circle and a white "1". Lower left, an amber (#B36B00) rectangle with a white-ringed amber circle and a white "2". Translucent red areas with dashed red borders: one along the top-left wall with a small red circle badge holding a white TV icon, one along the right wall with a red badge holding a white bookshelf icon, and one along the bottom wall, where two cyan (#2BC4E8) wall segments mark windows, each with a red badge holding a white window icon. A grey scale bar labelled "2 m" in the lower left.
- A legend row with small coloured squares: green "Protection", amber "Verify first", red "Avoid", cyan "Window".
- A bold section title "Where to take cover".

Breakout: the first cover card is shown enlarged, floating in front of the lower part of the phone and reaching a little past both sides of the phone, with a soft drop shadow. It is a white rounded card with a green circle holding a white "1", the bold text "Under the sturdy table", and below it a small green shield-check icon with green text "Recommended Protection Zone".

Only the words in quotes appear in the image. Leave out: hands, people, sparkles, glow, confetti, 3D emoji, extra cards, logos, watermarks, App Store badges, misspelled or invented words.
```

---

## 04 — "Shake Your Room"

```
Tall portrait App Store screenshot, 1179 x 2556 px. Background: one flat, solid deep steel blue (#2E5B76), edge to edge. No gradient, no glow, no texture, no shapes.

Headline, centred at the top, white, in a heavy geometric sans-serif like SF Pro Display Heavy. Line 1, large: "Shake Your Room". Line 2, the same typeface at regular weight, about 60% of line 1's size, white at 85% opacity: "see what topples, in 3D". Top margin about 7% of the canvas height. Spell both lines exactly as written.

Phone: a modern iPhone with a thin black bezel, rounded corners and a Dynamic Island, seen perfectly straight-on, with no tilt, no perspective, and no reflection or glare on the screen. It is centred and about 80% of the canvas width. Its top edge sits just under the headline at about 23% of the canvas height, and its lower part runs off the bottom edge of the canvas. Soft, short shadow behind it. Status bar: "9:41", full signal, full battery.

On the screen, the app's earthquake simulator, on a warm off-white background (#F4F2EE):
- Top: a round white "×" button on the left, a round white "?" button on the right, and between them a frosted white capsule with the bold title "Bedroom" and the grey subtitle "Drag to turn, pinch to zoom".
- Upper 60% of the screen: a cut-away 3D bedroom on a square light-oak floor, seen from above at a 45-degree angle, with translucent white walls like a dollhouse. Softly modelled, matte, simplified. A double bed with a white duvet. Beside the bed, a tall, narrow oak bookcase, tinted soft red, caught mid-fall: tipped about 20 degrees toward the bed, with two or three books sliding off. A small TV on a chest of drawers, shifted slightly. A very light motion blur on the moving pieces only.
- On the right edge, a tall, narrow white rounded meter card with "0.38 g" at the top and a vertical bar filled red (#C7261F) in its lower half.
- Bottom: a white rounded panel. The bold text "Intensity VIII · Severe". A thin progress bar, red for its first third, with a small red dot, grey "6.2 s" under its left end and grey "18.9 s" under its right end. A row with a black circular pause button, a grey capsule with "0.5×" and "1×", where "1×" is selected as a black pill with white text, and on the right a white capsule button "Skip" with a small skip icon.

Only the words in quotes appear in the image. Leave out: people, hands, cracks in the walls, rubble, dust clouds, fire, sparkles, glow, confetti, shake lines drawn around the phone, logos, watermarks, App Store badges, misspelled or invented words.
```

---

## 05 — "Secure What Falls"

```
Tall portrait App Store screenshot, 1179 x 2556 px. Background: one flat, solid deep steel blue (#2E5B76), edge to edge. No gradient, no glow, no texture, no shapes.

Headline, centred at the top, white, in a heavy geometric sans-serif like SF Pro Display Heavy. Line 1, large: "Secure What Falls". Line 2, the same typeface at regular weight, about 60% of line 1's size, white at 85% opacity: "worst first, with the fix". Top margin about 7% of the canvas height. Spell both lines exactly as written.

Phone: a modern iPhone with a thin black bezel, rounded corners and a Dynamic Island, seen perfectly straight-on, with no tilt, no perspective, and no reflection or glare on the screen. It is centred and about 80% of the canvas width. Its top edge sits just under the headline at about 23% of the canvas height, and its lower part runs off the bottom edge of the canvas. Soft, short shadow behind it. Status bar: "9:41", full signal, full battery.

On the screen, on a warm off-white background (#F4F2EE):
- Top third: the same cut-away 3D bedroom as a dollhouse model, seen from above, with the tall bookcase beside the bed tinted soft red and the TV tinted soft orange. Everything is standing still.
- Below it, a white rounded panel with the bold title "Results", the grey subtitle "Intensity VIII · Severe", and two round light buttons on the right, one with an orange share icon and one with an orange down-chevron.
- A small grey all-caps label "WORST FIRST".
- Three white rounded rows, each with a rounded icon tile on the left, a bold name, a grey line under it, a coloured badge on the right and a grey chevron:
  1. Red bookshelf icon on a pale red tile, "Bookcase", "Topples onto the bed", red badge "Severe".
  2. Orange TV icon on a pale orange tile, "TV", "Topples over", orange badge "High".
  3. Amber drawer-chest icon on a pale amber tile, "Chest of drawers", "Could topple over", amber badge "Moderate".
- Under the rows, a wide black capsule button with white text "Make a Fix-it Plan".

Breakout: the "Bookcase" row is shown enlarged, floating in front of the phone at its own height and reaching a little past both sides of the phone, with a soft drop shadow. The content is the same as on screen.

Only the words in quotes appear in the image. Leave out: people, hands, tools, screws, cracks, rubble, sparkles, glow, confetti, extra rows, logos, watermarks, App Store badges, misspelled or invented words.
```

---

## 06 — "Drop, Cover, Hold On"

```
Tall portrait App Store screenshot, 1179 x 2556 px. Background: one flat, solid deep steel blue (#2E5B76), edge to edge. No gradient, no glow, no texture, no shapes.

Headline, centred at the top, white, in a heavy geometric sans-serif like SF Pro Display Heavy. Line 1, large: "Drop, Cover, Hold On". Line 2, the same typeface at regular weight, about 60% of line 1's size, white at 85% opacity: "one tap, even offline". Top margin about 7% of the canvas height. Spell both lines exactly as written.

Phone: a modern iPhone with a thin black bezel, rounded corners and a Dynamic Island, seen perfectly straight-on, with no tilt, no perspective, and no reflection or glare on the screen. It is centred and about 80% of the canvas width. Its top edge sits just under the headline at about 23% of the canvas height, and its lower part runs off the bottom edge of the canvas. Soft, short shadow behind it. Status bar in white: "9:41", full signal, full battery.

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

## 07 *(optional)* — "Private by Design"

```
Tall portrait App Store screenshot, 1179 x 2556 px. Background: one flat, solid deep steel blue (#2E5B76), edge to edge. No gradient, no glow, no texture, no shapes.

Headline, centred at the top, white, in a heavy geometric sans-serif like SF Pro Display Heavy. Line 1, large: "Private by Design". Line 2, the same typeface at regular weight, about 60% of line 1's size, white at 85% opacity: "no account, no tracking". Top margin about 7% of the canvas height. Spell both lines exactly as written.

Phone: a modern iPhone with a thin black bezel, rounded corners and a Dynamic Island, seen perfectly straight-on, with no tilt, no perspective, and no reflection or glare on the screen. It is centred and about 80% of the canvas width. Its top edge sits just under the headline at about 23% of the canvas height, and its lower part runs off the bottom edge of the canvas. Soft, short shadow behind it. Status bar: "9:41", full signal, full battery.

On the screen, the app's home screen on a warm off-white background (#F4F2EE), near-black text (#141414) in SF Pro:
- Top: a round white "?" button on the left, a round white gear button on the right, and centred the title "SafeZone AR" with the grey subtitle "Be ready before it shakes".
- A large card with a deep red gradient (#D93A2B to #A3171A) and big rounded corners. Top left, a white warning-triangle icon in a soft circle. Top right, a translucent white capsule "Works offline". Across the middle, a thin white seismograph line, flat on the left and spiking on the right. Bottom left, the bold white title "Earthquake Now" and the white text "Drop, Cover, Hold On guidance in one tap". Bottom right, a white circle with a red diagonal arrow.
- A white card titled "Getting Started" with an orange progress ring showing "1/3" and three grey rounded rows: a black check circle with struck-through "Scan a room"; a "2" circle with "Answer the safety questions"; a "3" circle with "Practice Drop, Cover, Hold On".
- At the bottom of the visible screen, a floating frosted-glass dock with five icons: a house in a black circle, stacked layers, a large orange (#ED6B2B) circle with a white scan-frame icon in the centre, an open book, and a checklist.

Only the words in quotes appear in the image. Leave out: lock icons, shields, padlocks, sparkles, glow, confetti, people, hands, logos, watermarks, App Store badges, misspelled or invented words.
```

---

## Generating at 1179 × 2556

Most generators can't output 1179 × 2556 directly. Generate at the closest tall ratio,
then crop and resize.

| Tool | Setting | Add to the prompt |
|---|---|---|
| Midjourney | `--ar 6:13 --style raw --stylize 50` (6:13 is within 0.05% of 1179:2556) | nothing |
| Gemini / Nano Banana Pro | 9:16 at 4K | "Keep all text, the phone and any breakout card inside a centred column 82% of the canvas width; the side margins are plain background." |
| ChatGPT / GPT-image | 1024 × 1536 (2:3) | the same sentence, with **69%** instead of 82%. Results will be soft after upscaling, so prefer the other two. |

Then crop the sides evenly and resize to the exact size. The output is JPEG, so it has
no alpha channel (Apple rejects images with transparency):

```bash
for IN in screenshots/generated/*.png; do OUT="${IN%.png}-1179x2556.jpg"; W=$(sips -g pixelWidth "$IN" | tail -1 | awk '{print $2}'); H=$(sips -g pixelHeight "$IN" | tail -1 | awk '{print $2}'); CW=$(python3 -c "print(round($H*1179/2556))"); sips -s format jpeg -s formatOptions 92 --cropToHeightWidth "$H" "$CW" "$IN" --out "$OUT" >/dev/null && sips -z 2556 1179 "$OUT" >/dev/null && sips -g pixelWidth -g pixelHeight "$OUT"; done
```

## Before uploading

Check each image in this order, and regenerate if any check fails:
1. **Spelling.** Every word is spelled right, and no invented words appear.
2. **The phone is straight and correct.** No tilt and no extra phones.
3. **The UI matches the real screen.** Compare against the captures in
   `screenshots/raw/`. Apple can reject screenshots that don't reflect the app.
4. **The set looks consistent.** The headline size and phone position match across
   the images when you view them side by side.

If the headline is the only flaw, delete the headline lines from the prompt and set the
headline yourself in Figma or Keynote (SF Pro Display Heavy, white). That gives a
perfectly crisp result.
