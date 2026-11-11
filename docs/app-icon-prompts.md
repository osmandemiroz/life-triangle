# SafeZone AR — App Icon Prompts

Reference family: **Home AI – AI Interior Design** (HUBX).
1024 px icon: `https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/ed/70/d9/ed70d92d-0279-473a-15e0-55ed51038db2/Placeholder.mill/1024x1024bb.png`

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
