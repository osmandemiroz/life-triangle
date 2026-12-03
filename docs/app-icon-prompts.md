# SafeZone AR — App Icon Prompts

Reference family: **Home AI – AI Interior Design** (HUBX).
1024 px icon: `https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/ed/70/d9/ed70d92d-0279-473a-15e0-55ed51038db2/Placeholder.mill/1024x1024bb.png`

---

# v3 (2026-11-24): "Safe Corner" (recommended)

v2 ("Swinging Lamp") was tried and rejected on 2026-11-24, for three reasons:
- A lone table still reads as a stool or bench.
- The lamp looked like it was floating on a cut cord.
- The user wants the whole icon to feel like the Home AI icon: a styled, lived-in
  room corner, not a single object.

v3 keeps that genre and builds the room from SafeZone AR's own story.

| Element | Job |
|---|---|
| Teal-blue stage room, matte clay materials | The familiar Home AI look, without its plastic shine or the wood grain that gives AI away |
| Leafy plant, left | Makes it feel like a home, adds a green accent (Home AI's plant role) |
| Sturdy table, centre, at real dining height | "Take cover under a sturdy table" (Drop, Cover, Hold On) |
| Orange mat under the table with a thin white inset line | The protective spot the app marks. The inset line is the AR cue |
| Tall bookshelf, far right, strapped to the wall in orange | The fix-it plan: anchor tall furniture. It stands well away from the safe spot, so the scene follows the app's own rules |
| One picture frame hanging slightly crooked | The only hint that the room has just shaken |

To avoid a copycat look, the objects that identify Home AI (the armchair, the arc
floor lamp, the round side table) are banned. Only the genre and the rendering style
carry over.

## Prompt v3

```
A square iOS app icon, full-bleed: the artwork runs edge to edge into all four corners. Do not draw rounded corners, a frame around the icon, a border, a vignette or an outer shadow (iOS applies its own mask).

Style: a premium, softly rendered 3D illustration of a cozy, styled living-room corner, the kind of scene used as the icon of a top interior-design app. Simplified, slightly chunky forms with softly rounded edges. Matte, clay-like satin materials with no surface texture. Soft diffuse studio light with gentle ambient occlusion. Calm, warm, inviting and tidy. Not a photograph, not a cartoon, not a flat vector.

Room: a stage-like corner of a home seen straight-on. A flat back wall in muted teal-blue (#548293), slightly lighter towards the top-left (#6094A7). A matte floor in pale powder blue (#A3C7D3) with no reflections. The wall-floor seam is a clean horizontal line at 76% of the image height. Camera at the height of the tabletop, one-point perspective, every vertical edge perfectly vertical.

Furniture, left to right, every piece standing on the floor with a soft contact shadow:

Left, from about 8% to 26% of the width: a tall leafy houseplant in a round cream ceramic pot. Seven broad, simple, smooth olive-green (#6E8B3D) leaves on clean stems, clearly separated, no tiny leaves. The top of the plant reaches about 38% of the image height.

Centre, the hero, from about 30% to 70% of the width: one sturdy dining table at normal dining height, its tabletop at about 50% of the image height. A thick tabletop with softly rounded edges in warm cream (#F4EDE5). Four straight, square legs in light honey oak (#D9A066): exactly four. On the tabletop, towards the right, one small terracotta pot with a round succulent.

Under the table, the safe spot: a flat orange (#ED6B2B) rounded-rectangle floor mat lies exactly beneath the tabletop and is as wide as it, with a crisp thin white line inset along its edge, like a spot marked in an AR scan. Matte and flat, no glow. Clear empty space between the mat and the underside of the table.

Far right, from about 78% to 92% of the width, well away from the table: a tall, slim, open bookshelf in honey oak with three shelves. It holds a few chunky books in cream, orange and teal with blank spines, and one round cream vase. A short orange (#ED6B2B) strap fixes the top of the bookshelf to the wall, so it is anchored. Its top reaches about 30% of the image height.

On the wall, centred above the table: one square picture frame in thin honey oak with a cream mount and a single orange circle as the artwork. It hangs from one small nail and is tilted about 8 degrees. This is the only sign that the room has just shaken.

Lighting: one soft key light from the upper left, soft shadows falling down and to the right.

Palette, nothing outside it: muted teal-blue, powder blue, warm cream, honey oak, safety orange, olive green, terracotta, white for the thin inset line.

Composition: balanced like a styled interior shot. The cream table over the orange mat is the strongest shape, in the centre, and the plant and bookshelf frame it on either side. Keep every object inside the central 86% of the canvas so nothing reaches the corners. Big, simple shapes that still read at 60 x 60 pixels.

Do not include: text, letters, numbers, logos, people, hands, pets, armchairs, sofas, chairs, stools, floor lamps, ceiling lamps, pendant lamps, cords, side tables, windows, curtains, any rug other than the orange mat, cracks, rubble, falling objects, debris, shields, check marks, house outlines, warning triangles, seismograph lines, motion lines, glow, light rays, bloom, neon, holograms, sparkles, lens flare, depth-of-field blur, film grain, visible wood grain, glossy plastic shine, floor reflections, bevel or emboss effects, rounded icon corners, borders, edge shadows.
```

## Variants: swap one paragraph

- **Orange room (brand match).** Replace the Room colours with: wall warm
  terracotta-orange (#E0703A), lighter towards the top-left (#EA8A55), floor pale
  peach (#F3B48A). Then make three more swaps:
  - The mat becomes warm cream (#F4EDE5) with a thin orange (#ED6B2B) inset line.
  - The strap and the frame's circle become teal (#548293).
  - The palette line changes to match.
- **Night (iOS dark icon).** Replace the Room colours with: wall deep navy
  (#1E2A35), floor (#2B3B48). The tabletop becomes slightly dimmed cream (#D9D2C8).
  The mat stays orange, so it is the brightest thing in the frame. Add "no glow" to
  the lighting paragraph.
  - Put this file in the **Dark** slot of `AppIcon.appiconset`.

## If a generation goes wrong

- **The table still looks like a bench.** Add: "the table is taller than it is
  deep, with long legs, like a real dining table; each leg is at least five
  times as long as the tabletop is thick".
- **Books get gibberish on their spines.** Replace the books with "three plain
  cream and orange boxes and one vase".
- **Too busy at 60 px.** Delete the succulent first, then the vase.
- **The frame isn't tilted.** Add: "the frame is visibly crooked".
- **Picking:** check each candidate at 60 px, in this order:
  1. Exactly four table legs.
  2. The mat is centred under the table.
  3. Nothing in the corners.
  4. The strap is visible.
  5. Only then, judge the overall look.
- **Midjourney:**
  - Delete the first paragraph and the "Do not include" paragraph.
  - Append: `--ar 1:1 --style raw --no text, letters, people, armchair, sofa, floor lamp, window, glow, cracks, motion lines, border, rounded corners`
- **Export:**
  - A 1024 × 1024 PNG, sRGB, with **no alpha channel**.
  - Replace `life-triangle/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`.
  - Testing icons with Product Page Optimization requires the alternate icons to
    ship in the app binary first.

---

# v1 (2026-11-10): the current shipped icon

## What makes the reference read as an app icon

- **Stylized 3D illustration, not a photograph.** It uses simplified, slightly chunky
  forms, satin surfaces and soft gradients.
- **Bold colored set.** The wall and floor are the same dusty blue, so the whole
  square is one strong color at small sizes.
- **Front-on stage view.** The wall–floor seam sits at about ¾ of the height, and
  the objects stand in a row on it.
- **A warm accent against a cool field:** orange on blue.
- **A big hero object in the centre**, with a few props around it.

## What went wrong in the first attempt

The first Prompt A gave a furniture product photo:
- photoreal wood grain
- beige on beige
- a high three-quarter angle
- an empty room
- floor tiles

The cause was its wording: "product photographer", "Muji catalogue", "nothing else in
the room". It had none of the traits above.

## What stays from the reference, and what doesn't

**Keep:** the stage set, the blue field with an orange accent, the soft 3D
illustration style.

**Drop:** its AI tells:
- mushy plant leaves
- a lamp arm that couldn't exist
- a shiny plastic pillow
- the rounded mask drawn into the image, so iOS masks it twice

**Swap the story.** The interior props become SafeZone AR's own signs:

| Sign in the icon | What it says about the app |
|---|---|
| Sturdy table | "Take cover under a sturdy table" (Drop, Cover, Hold On) |
| Orange mat under the table | The protective spot the app finds |
| White corner brackets | AR / LiDAR room scan; carries over from the current icon |
| Tilted picture frame | Earthquake, said quietly |

Never show a person curled up *beside* furniture. That is the triangle-of-life pose
the app argues against.

## Best results: attach the reference icon

Attach the reference icon (the URL above) as image 1 in ChatGPT or Gemini. Keep the
first line of the prompt, which tells the model to copy the style only. Without the
reference, the model guesses at "3D icon style". With it, the model copies the
lighting and color treatment. In Midjourney, use `--sref <url>` instead.

---

## Prompt A: "Safe Spot" (recommended)

```
Image 1 is a style reference only: match its rendering style, lighting softness, colour treatment and stage-like composition, but do not copy any of its objects (no armchair, lamp, plant or side table).

A 3D illustrated iOS app icon, square, full-bleed: the artwork fills the whole canvas to the corners. Do not draw a rounded frame, border or outer drop shadow (iOS rounds the corners itself).

Style: a stylized, softly rendered 3D illustration, not a photograph. Simplified, slightly chunky forms with gently rounded edges, smooth satin surfaces, soft studio light, subtle ambient occlusion where objects meet the floor. Clean and toy-like, never cartoonish.

Scene: a small stage-like room. A flat back wall and a floor, both dusty steel blue: wall #4F7F9C, floor a lighter #8DB1C4. The wall-floor seam sits at about 72% of the height. Camera straight-on from the front, slightly above table height, so the top of the table is just visible.

Hero, centred: one sturdy, low wooden table in warm honey oak (#C98A4B) with a subtle, simplified grain: four thick square legs, a thick top, solid and simple. It fills about 55% of the icon width and stands on the seam line.

The app's idea, under the table: a flat, matte safety-orange (#ED6B2B) rounded-rectangle mat lying on the floor beneath the table, a little wider than the table so it shows on both sides. This is the marked "safe spot".

AR scan cue: four bold white L-shaped corner brackets with rounded ends, floating in front of the scene and framing the table and mat like a camera viewfinder. Flat white, even stroke, evenly placed.

Earthquake cue: one small square picture frame on the wall, upper left, hanging visibly tilted about 12 degrees, thin oak frame, plain orange (#ED6B2B) inside, no picture.

Lighting: one soft key light from the upper left, soft shadows falling to the right, a gentle gradient on the wall from lighter top-left to slightly deeper bottom-right.

Palette, nothing outside it: dusty blue, honey oak, safety orange, white.

Composition: centred, bold simple silhouettes, reads clearly at 60 x 60 pixels. Only these objects.

Leave out: text, letters, logos, people, plants, lamps, sofas, chairs, patterned rugs, cracks, rubble, debris, glow, neon, holograms, sparkles, lens flare, bokeh, photographic wood texture, rounded icon frame, border, outer drop shadow.
```

### Variations: swap one paragraph of Prompt A

- **Warmer, more on-brand backdrop.** Replace the Scene colours with: wall warm
  terracotta-orange `#E07A45`, floor lighter `#F0A578`. Make the mat warm off-white
  `#F4F2EE` and the frame's inside off-white.
  - *Why:* the icon then matches the app's orange brand, not the reference's blue.
- **Calmer.** Delete the "Earthquake cue" paragraph.
  - *Why:* the table, mat and brackets alone are the strongest at 60 px.
- **More "scan".** Replace the brackets paragraph with: "Thin white hairlines trace
  the outline of the table and the floor seam, like a clean room scan, flat white,
  no glow."
- **Dark icon (iOS dark appearance).** Add: "Night version: wall #1F2C36, floor
  #2C3D49, table slightly darker walnut, mat and brackets unchanged so they are the
  brightest things in the frame, no glow."

---

## Rules that keep it from looking like AI slop

1. Use few objects with simple, closed shapes. Clutter is where generators make mush.
2. Lock the palette with hex values: four colors plus white.
3. Use one light from a set direction, and have every object touch the floor with a
   shadow.
4. Say "stylized 3D illustration" and "satin", never "hyperrealistic, 8k,
   masterpiece".
5. Ban this category's clichés by name: shields, check marks, house outlines,
   holograms, cracks, rubble.
6. Ask for full-bleed square art. iOS applies the mask.

## Tool notes

- **ChatGPT / GPT-image, Gemini / Nano Banana:** attach the reference, then paste
  the prompt as it is.
- **Midjourney:**
  - Delete the first line and the "Leave out" paragraph.
  - Append: `--sref <reference icon url> --sw 150 --ar 1:1 --style raw --no text, letters, people, plant, lamp, chair, glow, neon, cracks, border, rounded corners`
- **Picking:** generate four at a time and keep the image that still reads at 60 px.
  Check it in this order:
  1. All four legs present.
  2. The mat sits centred under the table.
  3. The brackets are even.
  4. Only then, judge the look.
- **Finishing:**
  - Fix small artifacts by hand instead of re-rolling.
  - Export a 1024 × 1024 PNG with **no alpha channel**.
  - Replace `life-triangle/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`.
  - The app targets iOS 26, so you can also put the art in Icon Composer. Use the
    scene as the background layer and the brackets as a foreground layer, so they
    pick up the Liquid Glass depth.
