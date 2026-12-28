# Picture prompts for Groove Line

Every picture the game needs, as prompts for an image generator with one text box. Read ART.md for the why.

## How to use this list

The smelter is done and in the game. It is the style reference: attach it (at a low to middle strength, for style)
to every later first picture.

1. For each piece paste the text in the box. This is the view with the front to the lower right (`SE`). Ask for a
   square picture, 1:1, as large as offered. No prompt here is longer than 1600 characters.
2. For another view attach the finished `SE` picture as the reference and paste its line. "Mirrored for you" views
   need no picture. Copy only what is between the backquotes.
3. Name the files after the piece and the side: `smelter_SE.png`, or `smelter_lower_right.png`. Put them in one folder.
4. Look first, then bring them in:

```text
python3 tools/import_art.py FOLDER --preview look.png
python3 tools/import_art.py FOLDER
```

What the prompts insist on, and why:

- **One object on a flat green screen.** The tool takes the green away cleanly, also around pale enamel, glass and soft
  edges, which a white background cannot do. Six pieces with green on them ask for magenta instead.
- **No shadow and no base plate.** The tool lays a soft shadow under the piece, and foundations are pictures of their own.
- **Sharp focus, neutral light.** A blurred back edge or a green glow on the piece cannot be repaired afterwards.
- **No words about games, sprites or sheets, and nothing named after a building** (a "church bell" gave churches). They
  turn the result into pixel art, several objects or scenery.

If a picture comes back with a shadow, a plate, a second object or a blurred part, make it again.

### A machine that moves

A machine that should move while it works needs three or four more pictures of its front. Attach the finished `SE`
picture and ask for "the same machine as the reference image, identical design, size and position, working:" followed by
what changes (flames in the door, a wheel turned a little further, a lit lamp). Ask for no smoke or steam; the game draws
those. One more with the fire out or the lamps dark is shown while the machine stands idle. Name them
`smelter_w1_SE.png` to `smelter_w4_SE.png` and `smelter_off_SE.png`, and bring them in together with the still picture.
A back view that does not change can be copied under those names.

The tool fits the base to its tiles, makes the mirrored views, enters the piece in `art/map.json` and
builds the atlas. A building appears in the game when all its views are there; until then the placeholder stays.
A piece with a round base comes out too large: give it `"round": true` in `art/offsets.json`.
"In the game" sizes are at zoom 1, in the pixels of the 512x512 frame, where one tile is 130 px wide and 65 px deep.

Views: `SE` lower right, `SW` lower left, `NW` upper left, `NE` upper right: the side of the screen the front faces.
"Left" and "right" in the port lists are as seen by someone looking at the front.

### A machine that uses power

Every piece that draws power shows where its wire goes in. Add this sentence to its prompt, for the front and the
back picture alike, so the socket looks the same on every machine:

> On the left side wall, halfway up, one small round power socket: a dark iron ring with a cream ceramic insulator
> knob in the middle and a brass rim.

The game runs the wire to that side of the machine and draws the lit point on it.

## Priority 1: the first 15 minutes

Twelve kinds of piece set the look. Do these before anything else, in this order.

| | Piece | Pictures to make |
| --- | --- | --- |
| 1 | `smelter` | done (style reference) |
| 2 | `habitat` | 2 |
| 3 | `hub` | 2 |
| 4 | `astronautA`, `astronautB` | 2 each, standing |
| 5 | `miner` | 2 |
| 6 | `constructor` | 2 |
| 7 | `dig_site` | 2 |
| 8 | `pallet`, `crate` | 2 each |
| 9 | `water_pump` | 2 |
| 10 | `still` | 2 |
| 11 | `canteen` | 4 |
| 12 | `landing_pad` | 1 |

Priority 2 is what tiers 1 to 4 bring, priority 3 the rest.

# Buildings

## Base

The first things a player sees. Cream roofs, so that they stand out on red ground.

### `hub` Hub

Priority 1. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, in: back (left half), back (right half), right (front part), left (rear part). Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A small colony headquarters shaped like an upright concert piano turned into a house: a wide low walnut cabinet with a smooth cream enamel roof that curves down at the back like a piano lid, a row of chunky cream and dark piano-key panels across the front above a rounded cream double door in the middle of the front, two stubby brass pedal-shaped handles beside the door, and brass corner fittings. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same colony hub as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same colony hub as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the plain curved cream roof and a walnut back wall with two f-shaped vents. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same colony hub as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the plain curved cream roof and a walnut back wall with two f-shaped vents. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `dish` Satellite dish

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 104 px wide, whole piece at most about 126 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A small satellite dish made like a crash cymbal: one shallow hammered brass disc tilted up towards the front on a short thick walnut cymbal stand with a brass wing nut, cream hub in the middle of the disc. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same satellite dish as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same satellite dish as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the dark back of the disc and the walnut stand. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same satellite dish as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the dark back of the disc and the walnut stand. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `radar` Radar tower

Priority 2. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 211 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A stout radar tower built like a kettledrum stand: a large copper-brass kettledrum bowl facing up and to the front, with a cream drum skin, held in a chunky walnut three-legged frame with brass tuning lugs around the rim. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same radar tower as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same radar tower as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the round brass underside of the bowl in its walnut frame. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same radar tower as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the round brass underside of the bowl in its walnut frame. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `deep_radar` Deep radar

Priority 3. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A heavy ground-listening station shaped like a huge gramophone: a broad cream and brass horn with a wide flared mouth pointing up and to the front, on a round walnut drum-shaped base with thick brass bands and teal patina rivets. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same deep radar as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same deep radar as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the narrow neck of the horn curving down into the walnut base. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same deep radar as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the narrow neck of the horn curving down into the walnut base. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `elevator` Space elevator

Priority 2. Footprint 3x3. Generate 2048x2048, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 390 px wide, whole piece at most about 119 px from its lowest to its highest point. Belt and pipe sides, in: back (middle), right (middle), left (middle), front (middle). Views: make SE only; the same picture serves all four.

```text
A large empty building site platform made like the open sound box of a grand instrument: a low square cream concrete slab with a raised walnut rim, a big round brass-ringed opening in the middle like a guitar sound hole, and one brass anchor bolt shaped like a tuning peg at each corner. Very low and flat. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- Other views: none needed.

## Extraction

Machines that dig or pump. All share the metronome: a leaning, ticking shape.

### `dig_site` Dig site

Priority 1. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 80 px from its lowest to its highest point. Belt and pipe sides, out: front. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A tiny hand-dug pit: a shallow square hole with reddish-brown rubble, framed by four short chunky walnut beams joined with brass corner brackets like a drum frame, one big cream-handled shovel leaning on the frame and a small brass bucket at the front. Very low, no taller than a crate. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same dig site as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same dig site as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the same frame, the handle of the shovel and the back of the bucket. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same dig site as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the same frame, the handle of the shovel and the back of the bucket. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `miner` Miner

Priority 1. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 130 px from its lowest to its highest point. Belt and pipe sides, out: front. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A small mining machine shaped like a wind-up metronome: a chunky four-sided walnut pyramid body with a flat cream enamel top, a rounded cream front panel with a short brass slot, a thick brass collar around a stubby drill socket at the bottom, and a low brass-lipped chute opening at the front. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same mining machine as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same mining machine as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see a plain walnut slope with one brass winding key. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same mining machine as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see a plain walnut slope with one brass winding key. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `miner_2` Miner Mk2

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 130 px from its lowest to its highest point. Belt and pipe sides, out: front. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A sturdier mining machine shaped like a double metronome: two chunky walnut pyramid bodies side by side under one flat cream enamel cap, a wide brass collar around the base, silver-steel corner guards, a rounded cream front panel with two short slots, and a low brass chute opening at the front. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same larger mining machine as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same larger mining machine as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see two walnut slopes with two brass winding keys and the steel corner guards. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same larger mining machine as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see two walnut slopes with two brass winding keys and the steel corner guards. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `miner_3` Miner Mk3

Priority 3. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, out: front (right half). Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A heavy drilling rig shaped like a grand metronome the size of a house: one massive walnut pyramid tower with cream enamel shoulders, a thick brass ring half way up, black lacquer feet at the four corners, a big round teal patina gear housing on the front and a wide brass chute opening below it. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same heavy drilling rig as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same heavy drilling rig as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the plain walnut tower, the brass ring and two large winding keys. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same heavy drilling rig as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the plain walnut tower, the brass ring and two large winding keys. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `water_pump` Water pump

Priority 1. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 130 px from its lowest to its highest point. Belt and pipe sides, out: front pipe. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A small water pump shaped like a tuba standing upright: fat brass tubing coiled once around a cream enamel barrel, a wide flared brass bell opening upwards on top, a round teal patina valve cap on the front, and one short brass pipe stub leaving at the bottom of the front. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same water pump as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same water pump as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the cream barrel with the brass coil around it and no pipe stub. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same water pump as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the cream barrel with the brass coil around it and no pipe stub. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `big_pump` Deep water pump

Priority 2. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, out: front (right half) pipe. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A big water pump shaped like a sousaphone: one very fat brass tube looped in a full circle around a tall cream enamel tank, a huge flared brass bell on top, three round teal valve caps in a row on the front, and one thick brass pipe stub leaving low at the front. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same deep water pump as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same deep water pump as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the round loop of the tube and the cream tank. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same deep water pump as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the round loop of the tube and the cream tank. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `oil_well` Oil well

Priority 2. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, out: front (right half) pipe. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
An oil well built like a harp: a tall chunky curved walnut harp frame with a thick brass foot standing on a round dark tank, five thick brass rods instead of strings running down into the tank, a cream enamel collar, and one thick brass pipe stub leaving low at the front. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same oil well as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same oil well as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the harp frame from the other side and the plain dark tank. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same oil well as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the harp frame from the other side and the plain dark tank. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

## Smelting

Everything hot wears a bell. The bigger the bell, the better the furnace.

### `smelter` Smelter

Priority 1. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 130 px from its lowest to its highest point. Belt and pipe sides, in: back; out: front. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A small furnace with a hood shaped like a bell: a squat cream enamel furnace body, a big smooth brass bell sitting on it as the hood, a thick teal patina ring between them, and a rounded furnace door at the front with a warm orange glow behind it. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same smelter as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same smelter as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the plain cream body and the back of the brass bell. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same smelter as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the plain cream body and the back of the brass bell. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `foundry` Foundry

Priority 2. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, in: back (right half), back (left half); out: front (right half). Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A steel foundry shaped like a pair of hand bells: a wide cream enamel furnace body with two big brass bell hoods side by side on top, walnut buttresses at the corners, thick steel bands, and one wide rounded furnace door at the front with a warm orange glow behind it. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same foundry as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same foundry as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the cream body with two small round feeding hatches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same foundry as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the cream body with two small round feeding hatches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `alloy_furnace` Alloy furnace

Priority 3. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, in: back (right half), back (left half); out: front (right half). Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A grand furnace shaped like a carillon: one very large polished brass bell hood in the middle with three small bells around its shoulder, on an eight-sided black-lacquered body with cream enamel panels and thick brass ribs, and a tall rounded furnace door at the front with a bright orange glow. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same alloy furnace as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same alloy furnace as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the black and cream body with two round feeding hatches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same alloy furnace as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the black and cream body with two round feeding hatches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

## Production

Workshops that shape parts. Piano hammers, music boxes and organ bellows.

### `workbench` Workbench

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 100 px from its lowest to its highest point. Belt and pipe sides, in: back; out: front. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
An instrument repairer's workbench: a chunky walnut table with thick legs, a cream work mat, a small brass vice, one large wooden mallet lying on it, and a low back board with three big round brass knobs. Low and open. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same workbench as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same workbench as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the walnut back board and the edge of the table. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same workbench as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the walnut back board and the edge of the table. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `constructor` Constructor

Priority 1. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 130 px from its lowest to its highest point. Belt and pipe sides, in: back; out: front. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A small workshop machine built like the inside of a piano: a chunky walnut cabinet, open at the front as a wide low arch, a cream enamel roof with a gentle piano-lid curve, a row of four thick cream felt piano hammers resting above the opening, and brass side plates. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same constructor as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same constructor as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the back of the cabinet with a second wide low arch and no hammers. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same constructor as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the back of the cabinet with a second wide low arch and no hammers. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `assembler` Assembler

Priority 2. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, in: back (right half), back (left half); out: front (right half). Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A machine hall shaped like a big music box: a wide walnut box with a raised cream enamel lid, a thick brass pin drum with chunky round pins lying across the opening behind the front, and a low wide exit arch in the front. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same assembler as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same assembler as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the closed walnut back with two low square entry arches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same assembler as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the closed walnut back with two low square entry arches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `refinery` Refinery

Priority 2. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 236 px from its lowest to its highest point. Belt and pipe sides, in: back (right half) pipe, back (left half); out: front (right half), front (left half) pipe. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A small refinery shaped like a pipe organ: five thick upright cylinders of different heights in a row, brass with cream enamel collars and the tallest in the middle, standing in a walnut organ case with a round teal gauge on the front and one square and one round opening low at the front. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same refinery as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same refinery as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the walnut back of the organ case with one round and one square opening. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same refinery as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the walnut back of the organ case with one round and one square opening. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `manufacturer` Manufacturer

Priority 3. Footprint 3x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 306 px wide, whole piece at most about 246 px from its lowest to its highest point. Belt and pipe sides, in: back (right half), back (left half), right (middle), left (middle); out: front (right half). Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A long factory hall shaped like a grand piano seen as a building: a long walnut body with softly rounded corners, a large cream enamel lid as the roof, a thick brass band around the middle, piano-key panels in cream and black above a wide low exit arch at the narrow front, and one entry arch in each long side. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same manufacturer as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same manufacturer as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the walnut end wall with two low square entry arches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same manufacturer as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the walnut end wall with two low square entry arches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `sawmill` Sawmill

Priority 3. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 130 px from its lowest to its highest point. Belt and pipe sides, in: back; out: front. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A small sawmill shaped like a double bass lying in a frame: a chunky walnut frame with a cream enamel canopy curved like the back of a string instrument, two f-shaped vents in it, a half-hidden round steel saw blade in the middle, and a low open passage from back to front. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same sawmill as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same sawmill as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the open back of the passage and the curved canopy. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same sawmill as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the open back of the passage and the curved canopy. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `wire_drawer` Wire drawer

Priority 3. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 130 px from its lowest to its highest point. Belt and pipe sides, in: back; out: front. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A wire-drawing machine shaped like the head of a giant violin: a thick walnut scroll curling over the top, two fat reels wound with copper-coloured wire on its sides like tuning pegs, a cream enamel front plate with one round brass-lipped opening. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same wire drawer as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same wire drawer as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the back of the scroll and a small square entry opening. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same wire drawer as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the back of the scroll and a small square entry opening. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `tube_bender` Tube bender

Priority 3. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 130 px from its lowest to its highest point. Belt and pipe sides, in: back; out: front. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A tube-bending machine shaped like a French horn lying on its side: one thick brass tube coiled in a flat spiral on top of a cream enamel box, its flared end facing the front as the exit, three round teal valve buttons on the edge. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same tube bender as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same tube bender as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the cream box with one square entry opening under the brass coil. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same tube bender as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the cream box with one square entry opening under the brass coil. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `circuit_printer` Circuit printer

Priority 3. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 130 px from its lowest to its highest point. Belt and pipe sides, in: back, right; out: front. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A circuit-printing machine shaped like a small upright synthesizer: a cream enamel cabinet with walnut side cheeks, a sloping front panel with six big round coloured knobs and a short row of thick keys, and a wide flat exit slot below them with a soft green glow. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same circuit printer as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same circuit printer as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the plain cream back with one low square entry arch. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same circuit printer as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the plain cream back with one low square entry arch. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.`

## Food and water

Where things grow and boil: glass bells and brass kettles.

### `crop_dome` Crop dome

Priority 2. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, in: back (right half) pipe; out: front (right half). Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A small farm dome like a glass bell jar from an instrument maker's shop: a smooth round dome of milky pale-green glass with four thick curved brass ribs, big simple rounded green leaves inside, on a low cream enamel ring with a small rounded hatch at the front. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same crop dome as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same crop dome as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the same dome with a round pipe socket in the ring. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same crop dome as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the same dome with a round pipe socket in the ring. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.`

### `greenhouse` Greenhouse

Priority 3. Footprint 3x3. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 367 px wide, whole piece at most about 291 px from its lowest to its highest point. Belt and pipe sides, in: back (middle) pipe; out: front (middle). Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A large greenhouse shaped like an accordion: three wide pleats of milky pale-green glass between thick walnut frames, swelling to a rounded roof, brass corner buttons, simple round tree crowns inside, and a low wide exit arch in the middle of the front. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same greenhouse as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same greenhouse as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the pleated glass and one round pipe socket. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same greenhouse as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the pleated glass and one round pipe socket. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.`

### `kitchen` Kitchen

Priority 2. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, in: back (right half), back (left half) pipe, right (rear part); out: front (right half). Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A round kitchen house shaped like a steel drum turned upside down on a pot: a low cream enamel drum body, a shallow hammered brass roof with a few big round dents like a steel pan, a thick walnut band around the middle, and a wide serving hatch at the front with a warm glow. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same kitchen as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same kitchen as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the round cream wall with one square and one round socket. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same kitchen as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the round cream wall with one square and one round socket. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `still` Water still

Priority 1. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 130 px from its lowest to its highest point. Belt and pipe sides, in: back pipe; out: front. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A small copper water still shaped like a French horn: a round shiny copper-brass kettle with a cream enamel belly band, one thick brass tube rising from the top and coiling once down the side like horn tubing into a small walnut cabinet with a rounded opening at the front holding one pale-blue bottle. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same water still as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same water still as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the round kettle, the coil and one round pipe socket. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same water still as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the round kettle, the coil and one round pipe socket. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `purifier` Water purifier

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 130 px from its lowest to its highest point. Belt and pipe sides, in: back pipe; out: front. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A water purifier shaped like a set of panpipes: four thick upright cream enamel cylinders side by side, stepped from tall to short, bound together by a wide brass band, each with a round milky-blue window, in a walnut cradle with a low exit arch at the front. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same water purifier as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same water purifier as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the plain backs of the cylinders and one round pipe socket. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same water purifier as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the plain backs of the cylinders and one round pipe socket. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

## Instrument workshops

Each looks like the instrument it makes and wears its family colour as one large area.

### `bell_foundry` Bell foundry

Priority 2. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, in: back (right half), back (left half); out: front (right half). Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A bell foundry that is one giant golden bell: a huge smooth brass bell, slightly lifted so that a warm orange glow shows under its rim, on a round cream enamel ring with a wide low exit arch at the front, a thick soft-yellow band around the bell and a chunky walnut yoke on top. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same bell foundry as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same bell foundry as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the plain back of the bell and two low entry arches in the ring. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same bell foundry as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the plain back of the bell and two low entry arches in the ring. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `drum_workshop` Drum workshop

Priority 2. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, in: back (right half), back (left half), right (rear part); out: front (right half). Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A round workshop that is one big drum: a wide coral-red drum shell with a taut cream drum skin as its flat roof, thick brass rims at top and bottom, eight chunky brass tuning lugs around the side, two giant walnut drumsticks lying crossed on the skin, and a rounded exit door at the front. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same drum workshop as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same drum workshop as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the red shell with its lugs and two low entry arches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same drum workshop as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the red shell with its lugs and two low entry arches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `luthier_bench` Luthier bench

Priority 3. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, in: back (right half), back (left half), right (rear part), left (rear part); out: front (right half). Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A string-instrument maker's house shaped like the body of a violin lying flat: warm varnished walnut walls with a pinched waist, a gently arched cream spruce roof with two large dark f-holes, a thick brass bridge arching over the middle of the roof, a leaf-green band around the wall and a rounded exit door at the front. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same luthier workshop as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same luthier workshop as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the rounded shoulder of the violin body with two low entry arches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same luthier workshop as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the rounded shoulder of the violin body with two low entry arches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.`

### `brass_workshop` Brass workshop

Priority 3. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, in: back (right half), back (left half), right (rear part); out: front (right half). Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A workshop for trumpets shaped like a trumpet bell: a round cream enamel building whose roof is a wide flared brass horn mouth opening upwards, three fat round brass valve caps in a row above the door, an orange enamel band around the wall and a rounded exit door at the front. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same brass workshop as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same brass workshop as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the round wall under the flare and two low entry arches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same brass workshop as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the round wall under the flare and two low entry arches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `electronics_studio` Electronics studio

Priority 3. Footprint 3x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 306 px wide, whole piece at most about 246 px from its lowest to its highest point. Belt and pipe sides, in: back (right half), back (left half), right (middle), left (middle); out: front (right half). Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A long recording studio shaped like a stage synthesizer: a low long walnut-sided building with a sloped cream enamel roof carrying big violet round knobs and chunky sliders, a row of large cream and black keys along the narrow front above a wide low exit arch, and one entry arch in each long side. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same electronics studio as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same electronics studio as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the walnut end wall with two low square entry arches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same electronics studio as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the walnut end wall with two low square entry arches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `packing_station` Packing station

Priority 2. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, in: back (right half), back (left half), right (rear part), left (rear part); out: front (right half). Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A packing hall shaped like an open instrument case: a wide walnut case with a rounded lid standing half open at the back, plush cream lining inside with one big rounded hollow, thick brass latches at the front beside a wide low exit arch. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same packing station as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same packing station as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the outside of the raised walnut lid with brass hinges and two low entry arches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same packing station as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the outside of the raised walnut lid with brass hinges and two low entry arches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

## Belts

**Drawn in code, no pictures needed.** Colours are in `src/view/palette.gd`.

Drawn in code, no picture: `belt` (1x1), `belt_2` (1x1), `belt_3` (1x1), `splitter` (1x1), `merger` (1x1), `smart_splitter` (1x1), `belt_bridge` (1x1), `underground` (1x1), `belt_lift` (1x1).

## Pipes

`pipe` and `valve` are **drawn in code**; the tanks are pictures. The same picture serves all four views, so make only one.

### `water_tank` Water tank

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 130 px from its lowest to its highest point. Belt and pipe sides, in: back pipe; out: front pipe. Views: make SE only; the same picture serves all four.

```text
A round water tank shaped like a tall conga drum: a slightly barrel-shaped cream enamel body with three thick brass hoops, a flat pale-blue lid with a brass rim, chunky brass lugs evenly around the top hoop. Exactly the same from every side. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- Other views: none needed.

### `fluid_tank` Fluid tank

Priority 2. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, in: back (right half) pipe, back (left half) pipe; out: front (right half) pipe, front (left half) pipe. Views: make SE only; the same picture serves all four.

```text
A large round storage tank shaped like a bass drum lying flat: a wide amber-orange enamel shell with thick walnut hoops at top and bottom, a domed cream lid, and big brass tension lugs evenly around the side. Exactly the same from every side. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- Other views: none needed.

Drawn in code, no picture: `pipe` (1x1), `valve` (1x1).

## Storage

Instrument cases. A player must see at a glance that things are kept here.

### `pallet` Storage pallet

Priority 1. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 114 px wide, whole piece at most about 78 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A low walnut storage pallet with a rim: three chunky walnut slats, a small cream sack, one short round tin and one small walnut box standing on it with free space between them. Very low. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same storage pallet as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same storage pallet as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the same pallet with the box nearest. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same storage pallet as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the same pallet with the box nearest. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `crate` Small crate

Priority 1. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 114 px wide, whole piece at most about 78 px from its lowest to its highest point. Belt and pipe sides, in: back; out: front. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A small open storage crate shaped like a guitar amplifier box: a chunky walnut box with rounded brass corner caps, a cream enamel band, a thick leather-brown strap handle on the front, and an open top showing a dark inside. Very low, no higher than half its width. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same small crate as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same small crate as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the plain back with the brass corner caps. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same small crate as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the plain back with the brass corner caps. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `delivery_port` Delivery port

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 130 px from its lowest to its highest point. Belt and pipe sides, in: back, front. Views: make SE only; the others are made from it by mirroring.

```text
A goods entrance shaped like the bell of a horn set into a small house: a cream enamel cabinet with a rounded brass roof and a wide flared brass mouth at the front, big enough to swallow a crate, dark inside, with the same flared mouth at the back. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same delivery port as the reference image, identical design, materials and colours, rotated so the front faces the lower left; it is exactly the same house. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left (mirrored for you, only if you want it exact): `The same delivery port as the reference image, identical design, materials and colours, rotated so the front faces the upper left; it is exactly the same house. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same delivery port as the reference image, identical design, materials and colours, rotated so the front faces the upper right; it is exactly the same house. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `container` Storage container

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 130 px from its lowest to its highest point. Belt and pipe sides, in: back; out: front. Views: make SE only; the others are made from it by mirroring.

```text
A storage container shaped like a trombone case: a tall chunky walnut trunk with rounded ends, thick brass corner caps, two brass latches at the front, a cream enamel lid and a wide cream band around the middle. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same storage container as the reference image, identical design, materials and colours, rotated so the front faces the lower left; it is exactly the same trunk. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left (mirrored for you, only if you want it exact): `The same storage container as the reference image, identical design, materials and colours, rotated so the front faces the upper left; it is exactly the same trunk. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same storage container as the reference image, identical design, materials and colours, rotated so the front faces the upper right; it is exactly the same trunk. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`


### `crusher` Crusher

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 130 px from its lowest to its highest point. Belt and pipe sides, in: back. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A small crushing machine shaped like a gramophone turned upside down: a squat cream enamel box with rounded corners on four short brass feet, a wide brass horn opening upwards on top as the hopper, two thick dark teal patina toothed rollers visible deep inside the horn, a brass crank wheel on the right side and a small round brass grille at the front. Plain body only: no chimney, no antenna, no door. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, cream enamel panels with warm brass and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- NW, front to the upper left: `The same crushing machine as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see one low arched opening in the cream box where a belt enters, with a thick brass rim. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- Working pictures (attach the finished SE picture): `The same crushing machine as the reference image, identical design, size and position, working: the two toothed rollers inside the horn turned a little further and a few small grey crumbs in the air just above the horn. No smoke. One single object, centred, on a plain flat pure green background, sharp focus, no shadow.`

### `food_store` Food store

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 130 px from its lowest to its highest point. Belt and pipe sides, in: back; out: front. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A cool food larder shaped like a mandolin case: a rounded cream enamel cupboard with a sage-green lid, a thick brass hinge line, a big round milky window on the front showing round red and green fruit, and walnut feet. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same food store as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same food store as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the plain cream back with the hinge line. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same food store as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the plain cream back with the hinge line. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.`

### `warehouse` Large warehouse

Priority 3. Footprint 3x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 306 px wide, whole piece at most about 246 px from its lowest to its highest point. Belt and pipe sides, in: back (right half), back (left half); out: front (right half), front (left half). Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A long warehouse shaped like a row of cello cases: a long walnut hall with three rounded cream enamel roof humps one behind the other, brass bands between them, and a pair of wide rounded doors in the narrow front. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same large warehouse as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same large warehouse as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the walnut end wall with two wide low entry arches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same large warehouse as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the walnut end wall with two wide low entry arches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `locker` Personal locker

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 78 px wide, whole piece at most about 94 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
One small locker shaped like an upright violin case: a rounded walnut cupboard with a cream enamel door, one brass latch, and a small teal round badge on the door. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same personal locker as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same personal locker as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the plain rounded walnut back. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same personal locker as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the plain rounded walnut back. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

## Power

Bellows and strings. Where power is made something breathes; where it travels something is strung.

### `coal_generator` Coal generator

Priority 2. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, in: back (right half). Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A coal-fired generator shaped like a big concertina: thick dark leather bellows with wide pleats squeezed between two cream enamel six-sided end plates, a brass flywheel housing on one end plate facing the front, and a glowing orange firebox door below it. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same coal generator as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same coal generator as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the other cream end plate with one square coal hatch. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same coal generator as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the other cream end plate with one square coal hatch. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `fuel_generator` Fuel generator

Priority 2. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, in: back (right half) pipe. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A fuel generator shaped like a bagpipe turned into a machine: a fat rounded coral-red enamel tank lying on a walnut cradle, three short thick brass drone cylinders on top, a cream front plate with a round teal gauge. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same fuel generator as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same fuel generator as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the round end of the red tank with one round pipe socket. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same fuel generator as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the round end of the red tank with one round pipe socket. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `solar_panel` Solar panel

Priority 3. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 90 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A solar panel made like a xylophone: six wide deep-blue glass bars of slightly different length lying side by side on a sloping walnut frame that faces the front, with a brass rail along each side. Low and simple. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same solar panel as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same solar panel as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the walnut legs and the dark underside. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same solar panel as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the walnut legs and the dark underside. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `battery_bank` Battery bank

Priority 3. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 110 px wide, whole piece at most about 127 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE only; the same picture serves all four.

```text
A battery bank shaped like a set of four bongo drums packed in a square: four thick cream enamel cylinders with leaf-green glowing round tops and brass hoops, bound by one walnut band. Exactly the same from every side. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure magenta background, with no ground, no scenery, no people, no text and no logo.
```

- Other views: none needed.

### `power_pole` Power pole

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 55 px wide, whole piece at most about 108 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE only; the same picture serves all four.

```text
A power pole made like a cymbal stand: one thick straight walnut post with a brass cap, a short brass crossbar with a round cream insulator knob on each end, and a small round walnut foot. Very chunky, much thicker than a real pole. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- Other views: none needed.

### `power_tower` Power tower

Priority 3. Footprint 1x1. Generate 1024x1024, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 91 px wide, whole piece at most about 180 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE only; the same picture serves all four.

```text
A tall power tower shaped like the neck of a double bass standing upright: a thick tapering walnut column, a brass scroll head at the top with four big cream tuning pegs as insulators, a cream collar half way up and a square brass foot. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- Other views: none needed.

### `power_switch` Power switch

Priority 3. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 65 px wide, whole piece at most about 101 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A big power switch shaped like an organ stop: a short thick walnut post with a cream enamel box on top and one large round coral-red pull knob on the front of the box with a brass stem. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same power switch as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same power switch as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the plain cream back of the box. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same power switch as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the plain cream back of the box. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

## Transport

`track` is **drawn in code**. Trains and rover are under Vehicles. For the two stations the front is a long side, where the train stops; belts and pipes join at the back.

### `station` Cargo station

Priority 2. Footprint 2x1. Generate 2048x2048, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 183 px wide, whole piece at most about 95 px from its lowest to its highest point. Belt and pipe sides, in: right (rear part); out: right (front part). Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A low loading platform shaped like a giant xylophone: a walnut platform with eight wide cream wooden bars side by side as its deck, brass rails along both long edges, and a short round brass post at each end. The long side is the front. Very low and flat. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same cargo station as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same cargo station as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the same deck with two low belt gates in the back edge. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same cargo station as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the same deck with two low belt gates in the back edge. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `tank_station` Tank station

Priority 2. Footprint 2x1. Generate 2048x2048, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 183 px wide, whole piece at most about 100 px from its lowest to its highest point. Belt and pipe sides, in: right (rear part) pipe; out: right (front part) pipe. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A low filling platform shaped like a giant flute lying down: one long thick brass tube with four big round teal keys on a low walnut platform, and two short cream filler necks at the front long side. The long side is the front. Low. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same tank station as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same tank station as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the back of the tube with two round pipe sockets. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same tank station as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the back of the tube with two round pipe sockets. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `rover_bay` Rover bay

Priority 3. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A garage shaped like a big tambourine standing half sunk in the ground: a round-topped cream enamel hall with a wide walnut hoop as its front arch, pairs of round brass jingle discs set in slots around the arch, and a wide dark open gateway in the front. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same rover garage as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same rover garage as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the plain rounded cream back wall with two f-shaped vents. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same rover garage as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the plain rounded cream back wall with two f-shaped vents. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

Drawn in code, no picture: `track` (1x1).

## Structures

Quiet pieces. They repeat a lot, so they must be plainer than machines.

### `foundation` Foundation

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 130 px wide, whole piece at most flat. Belt and pipe sides, none. Views: make SE only; the same picture serves all four.

```text
One flat square floor tile of pale warm concrete, almost no thickness, with a very faint thin joint along its edge and four tiny brass dots near the corners. Exactly the same from every side. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- Other views: none needed.

### `platform` Raised platform

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 130 px wide, whole piece at most flat. Belt and pipe sides, none. Views: make SE only; the same picture serves all four.

```text
One flat square floor tile of walnut planks with a thick brass frame, thin like a table top, no legs. Exactly the same from every side. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- Other views: none needed.

### `walkway` Walkway

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 130 px wide, whole piece at most flat. Belt and pipe sides, none. Views: make SE only; the others are made from it by mirroring.

```text
One flat square path tile like piano keys: five wide cream planks lying side by side across the path between two dark walnut edges that run from back to front, almost no thickness. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same walkway tile as the reference image, identical design, materials and colours, rotated so the front faces the lower left; it is exactly the same tile. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left (mirrored for you, only if you want it exact): `The same walkway tile as the reference image, identical design, materials and colours, rotated so the front faces the upper left; it is exactly the same tile. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same walkway tile as the reference image, identical design, materials and colours, rotated so the front faces the upper right; it is exactly the same tile. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `stairs` Stairs

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 130 px wide, whole piece at most about 92 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A short straight flight of four thick walnut steps with cream treads, each step a wide block, rising from the front to the back, with a low brass side plate on each side. The top step is at the back. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same stairs as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same stairs as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the high upright back of the stairs. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same stairs as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the high upright back of the stairs. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `ramp` Ramp

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 130 px wide, whole piece at most about 92 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A simple solid wedge-shaped ramp of pale warm concrete rising from the front to the back, with a cream surface, three wide low grip ridges and a thin brass edge on each side. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same ramp as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same ramp as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the high upright back wall of the ramp. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same ramp as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the high upright back wall of the ramp. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `wall` Wall

Priority 2. Footprint 0x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 81 px wide, whole piece at most about 90 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE only; the others are made from it by mirroring.

```text
One short straight wall segment, chest high and thick: walnut panels between two brass posts, with a rounded cream enamel cap along the top. The wide face is the front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same wall piece as the reference image, identical design, materials and colours, rotated so the front faces the lower left; it is exactly the same wall. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left (mirrored for you, only if you want it exact): `The same wall piece as the reference image, identical design, materials and colours, rotated so the front faces the upper left; it is exactly the same wall. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same wall piece as the reference image, identical design, materials and colours, rotated so the front faces the upper right; it is exactly the same wall. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `wall_corner` Wall corner

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 130 px wide, whole piece at most about 112 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE, SW and NE; NW is SE mirrored.

```text
One short curved wall segment, chest high and thick, on a thin square walnut plate, bending in a quarter circle from the middle of the lower-left edge of the plate to the middle of its upper-left edge: walnut panels with a rounded cream enamel cap along the top. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left: `The same wall corner as the reference image, identical design, materials and colours, rotated so the front faces the lower left; the wall now bends from the middle of the upper-left edge to the middle of the upper-right edge of the plate. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left (mirrored for you, only if you want it exact): `The same wall corner as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see . Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right: `The same wall corner as the reference image, identical design, materials and colours, rotated so the front faces the upper right; the wall now bends from the middle of the lower-left edge to the middle of the lower-right edge of the plate. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `pillar` Support pillar

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 130 px wide, whole piece at most about 74 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE only; the same picture serves all four.

```text
Four short thick walnut legs like piano legs at the corners of a square, joined by a brass cross brace, open in the middle, flat at the top. Exactly the same from every side. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- Other views: none needed.

### `railing` Railing

Priority 2. Footprint 0x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 74 px wide, whole piece at most about 68 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE only; the others are made from it by mirroring.

```text
One short straight railing: three thick brass posts with round knobs like tuning pegs and one thick walnut hand rail on top. The wide face is the front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same railing as the reference image, identical design, materials and colours, rotated so the front faces the lower left; it is exactly the same railing. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left (mirrored for you, only if you want it exact): `The same railing as the reference image, identical design, materials and colours, rotated so the front faces the upper left; it is exactly the same railing. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same railing as the reference image, identical design, materials and colours, rotated so the front faces the upper right; it is exactly the same railing. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `lamp` Lamp

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 49 px wide, whole piece at most about 99 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE only; the same picture serves all four.

```text
A chunky garden lamp shaped like a clarinet standing upright: a thick dark walnut stem with two brass rings and a round milky warm-white glass globe on top, glowing softly, on a small round brass foot. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- Other views: none needed.

### `sign` Sign

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 78 px wide, whole piece at most about 69 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A low signpost shaped like a music stand: a short thick walnut post with a wide tilted cream enamel board facing the front, showing one simple bold brown arrow, with a brass ledge along the bottom edge. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same signpost as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same signpost as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the plain walnut back of the board. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same signpost as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the plain walnut back of the board. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `arch` Arch

Priority 3. Footprint 1x1. Generate 1024x1024, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 155 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE only; the others are made from it by mirroring.

```text
A proud open gateway shaped like a lyre: two thick curved walnut arms rising from brass feet and meeting in a brass crossbar with a round cream medallion in the middle, wide enough for a person to walk through. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same arch as the reference image, identical design, materials and colours, rotated so the front faces the lower left; it is exactly the same arch. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left (mirrored for you, only if you want it exact): `The same arch as the reference image, identical design, materials and colours, rotated so the front faces the upper left; it is exactly the same arch. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same arch as the reference image, identical design, materials and colours, rotated so the front faces the upper right; it is exactly the same arch. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `memorial` Memorial

Priority 2. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 104 px wide, whole piece at most about 101 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A small quiet memorial: one simple rounded upright stone of pale cream limestone with a single closed instrument, a small walnut violin without strings, resting against its front, and a low round brass bowl with a small warm light beside it. Calm and dignified. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same memorial as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same memorial as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the plain rounded back of the stone. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same memorial as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the plain rounded back of the stone. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

## Crew buildings

Homes are drums: round, soft, warm. Doors stand in the middle of the front, tall enough for an astronaut (about 45 px in the game).

### `habitat` Habitat

Priority 1. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A small round house shaped like a big drum: a wide cream enamel drum shell with thick walnut hoops at the bottom and top, a gently domed cream drum-skin roof, chunky brass tuning lugs around the wall between them, two round warm glowing windows, and one rounded walnut door in the middle of the front. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same habitat as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same habitat as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the round wall with its lugs and one round glowing window. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same habitat as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the round wall with its lugs and one round glowing window. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `bunk_module` Bunk module

Priority 2. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A compact bunkhouse shaped like a giant harmonica: a long low rounded brass-capped building with two rows of large square warm glowing windows in a cream enamel face like the holes of a harmonica, walnut ends, and one rounded walnut door in the middle of the front. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same bunkhouse as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same bunkhouse as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the curved brass back cover with two f-shaped vents. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same bunkhouse as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the curved brass back cover with two f-shaped vents. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `canteen` Canteen

Priority 1. Footprint 1x1. Generate 1024x1024, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 122 px wide, whole piece at most about 130 px from its lowest to its highest point. Belt and pipe sides, in: back, front. Views: make all four, it has a different face on each side.

```text
A small canteen shaped like a street barrel organ: a cream enamel cabinet with a rounded walnut roof with a brass rim, a low open passage right through it from the front to the back, and on its lower-left side a rounded walnut door with a warm glowing round window and one large painted cup symbol above it. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left: `The same canteen as the reference image, identical design, materials and colours, rotated so the front faces the lower left; the open passage faces the lower left, and the closed plain cream side faces the lower right; the side with the door is at the back and cannot be seen. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same canteen as the reference image, identical design, materials and colours, rotated so the front faces the upper left; the other end of the open passage faces the lower right, and the closed plain cream side faces the lower left; the side with the door is at the back and cannot be seen. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right: `The same canteen as the reference image, identical design, materials and colours, rotated so the front faces the upper right; the other end of the open passage faces the lower left, and the side with the rounded walnut door, the glowing round window and the cup symbol faces the lower right. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `mess_hall` Mess hall

Priority 2. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, in: back (right half), back (left half). Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A dining hall shaped like a large accordion: cream enamel end walls with walnut trim, a wide roof of three thick rounded pleats in dusty apricot leather, brass corner fittings, warm glowing windows and one wide rounded walnut door in the middle of the front. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same mess hall as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same mess hall as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the cream back wall with two low entry arches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same mess hall as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the cream back wall with two low entry arches. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `medbay` Medical bay

Priority 2. Footprint 2x2. Generate 2048x2048, base about 50% of the picture width, everything at least 8% away from the edges. In the game: base 244 px wide, whole piece at most about 221 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A gentle little hospital shaped like a bass drum lying flat: a round clean cream enamel shell with soft rose hoops, a domed cream drum-skin roof with one large simple rose-coloured cross on it, pale-blue round windows, and one rounded walnut door in the middle of the front. Plain body only: no chimney, no antenna, no moving parts. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same medical bay as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same medical bay as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the round wall with one pale-blue window. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same medical bay as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the round wall with one pale-blue window. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `landing_pad` Landing pad

Priority 1. Footprint 2x2. Generate 2048x2048, base about 65% of the picture width, everything at least 8% away from the edges. In the game: base 255 px wide, whole piece at most about 81 px from its lowest to its highest point. Belt and pipe sides, none. Views: make SE only; the same picture serves all four.

```text
A low round landing pad shaped like a vinyl record on a turntable: a flat dark walnut-brown disc with three wide soft grooves and a cream centre circle with a big simple brass ring, lying on a very low square cream enamel base with one small round lamp at each corner. Very flat. Exactly the same from every side. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- Other views: none needed.

# Kit of parts

Small pieces the game puts on the plain machine bodies and moves in code. One set serves every machine. All priority 2.
Each is one picture, saved without a side in its name (`kit_gear.png`). Parts that **turn** are made straight from the
front: the code tilts the flat picture onto a wall or a roof and spins it, which works for every view. The others are in
the usual view. "Hold" is the point the code places and turns the part by.

### `kit_chimney` chimney

Priority 2. Generate 1024x1024. In the game: 26 px wide; hold: middle of the bottom. Smoke rises from the top. Views: one picture, file name without a side.

```text
A short thick chimney shaped like an organ pipe: a cream enamel cylinder with a brass collar and a wide open dark mouth on top. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `kit_tank` small tank

Priority 2. Generate 1024x1024. In the game: 40 px wide; hold: middle of the bottom. Views: one picture, file name without a side.

```text
A small round upright tank shaped like a bongo drum: cream enamel with two brass hoops and a flat teal lid. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `kit_gear` gear

Priority 2. Generate 1024x1024. In the game: 40 px wide; hold: the middle; it turns. Views: one picture, file name without a side.

```text
One thick brass gear wheel with eight wide rounded teeth, a cream enamel face and a round walnut hub in the middle. Seen exactly straight from the front, perfectly flat view with no perspective and no tilt. Stylised 3D render, game asset, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `kit_piston` piston arm

Priority 2. Generate 1024x1024. In the game: 20 px wide; hold: middle of the bottom; it moves up and down. Views: one picture, file name without a side.

```text
One upright piston arm like a piano hammer: a thick walnut shaft with a big rounded cream felt head on top and a brass ring at the bottom. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `kit_fan` fan

Priority 2. Generate 1024x1024. In the game: 40 px wide; hold: the middle; it turns. Generate the blades without a cage in front of them. Views: one picture, file name without a side.

```text
One round fan with four wide rounded cream blades like a flower, in a thick brass ring, with a walnut hub. Seen exactly straight from the front, perfectly flat view with no perspective and no tilt. Stylised 3D render, game asset, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `kit_lamp` machine lamp

Priority 2. Generate 1024x1024. In the game: 14 px wide; hold: middle of the bottom; the code lays green, amber or red light over it. Views: one picture, file name without a side.

```text
One small round signal lamp: a milky white glass ball in a short thick brass cup. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `kit_antenna` antenna

Priority 2. Generate 1024x1024. In the game: 16 px wide; hold: middle of the bottom; it sways. Views: one picture, file name without a side.

```text
One short thick antenna shaped like a conductor's baton standing upright: a cream tapering rod with a round walnut knob at the bottom and a small brass ball on top. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `kit_panel` control panel

Priority 2. Generate 1024x1024. In the game: 46 px wide; hold: the middle; tilted onto a wall by the code. Views: one picture, file name without a side.

```text
One control panel like a strip of piano keys: a wide walnut frame with six thick cream keys and three black ones, a round teal dial above them. Seen exactly straight from the front, perfectly flat view with no perspective and no tilt. Stylised 3D render, game asset, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `kit_pipe_stub` pipe stub

Priority 2. Generate 1024x1024. In the game: 34 px wide; hold: middle of the bottom. Views: one picture, file name without a side.

```text
One short thick brass pipe bend like a piece of a French horn, coming up from below and turning towards the lower right, with a flared rim at its end. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `kit_crate` part crate

Priority 2. Generate 1024x1024. In the game: 34 px wide; hold: middle of the bottom; shows a full output. Views: one picture, file name without a side.

```text
One small walnut box with rounded brass corners and a cream lid. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

# Astronauts

Two bodies, `astronautA` and `astronautB`, about 85 px tall in the game. The standing pictures replace the placeholder as
soon as they are imported. All other poses are packed but only used once the crew code draws them (ART.md, "Still to do in
code"); until then the standing picture hops along as today.

Make `astronautA_SE` first and get it right. Every other picture of that person uses it as the reference. Keep the trim in
one plain amber: it is the colour the game replaces with each person's own. No brass on the suit, or it would be replaced too.
Pictures are always 1024x1024 with the whole figure about 75% of the height.

### `astronautA` standing

Priority 1. Generate 1024x1024. In the game: 76 px tall before the game enlarges it by 1.15. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A friendly small astronaut with a large round head in a clear open-faced helmet with a cream shell, about three heads tall, short thick arms and legs, short tousled red-brown hair, a puffy cream space suit with an amber collar, amber shoulder pads and amber cuffs, big walnut-brown boots and gloves, and a small rounded cream backpack, standing relaxed with both arms down and feet slightly apart. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature figure like a wooden toy, cream fabric suit with dark walnut leather straps, plain flat amber trim, clean matte materials with soft highlights, bright soft studio light from the upper left, clean silhouette, muted warm palette. One single character, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same astronaut as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single character, centred, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`
- NW, front to the upper left: `The same astronaut as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the cream backpack and the back of the helmet. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single character, centred, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same astronaut as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the cream backpack and the back of the helmet. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single character, centred, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`

### `astronautB` standing

Priority 1. Generate 1024x1024. In the game: 76 px tall before the game enlarges it by 1.15. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A friendly small astronaut with a large round head in a clear open-faced helmet with a cream shell, about three heads tall, short thick arms and legs, short black curly hair and a dark beard, a puffy cream space suit with an amber collar, amber shoulder pads and amber cuffs, big walnut-brown boots and gloves, and a small rounded cream backpack, standing relaxed with both arms down and feet slightly apart. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature figure like a wooden toy, cream fabric suit with dark walnut leather straps, plain flat amber trim, clean matte materials with soft highlights, bright soft studio light from the upper left, clean silhouette, muted warm palette. One single character, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same astronaut as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single character, centred, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`
- NW, front to the upper left: `The same astronaut as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the cream backpack and the back of the helmet. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single character, centred, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same astronaut as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the cream backpack and the back of the helmet. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single character, centred, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`

### Further poses

Each is the same person in another pose, so attach the finished standing picture of that body **and that view** as the reference. The line below is for `astronautA`, front to the lower right; for `astronautB` attach the other person and change nothing. For the view from behind (`NW`) attach the `NW` standing picture and replace "lower right" by "upper left, seen from behind". `SW` and `NE` are mirrored for you. A step of the walk is: walk1, standing, walk2, standing.

| File | Pose | Height in the game | Priority |
| --- | --- | --- | --- |
| `astronautA_walk1_SE`, `_NW`, and B | walking, left foot forward | 75 px | 2 |
| `astronautA_walk2_SE`, `_NW`, and B | walking, right foot forward | 75 px | 2 |
| `astronautA_carry_SE`, `_NW`, and B | carrying, standing | 86 px | 2 |
| `astronautA_carry_walk1_SE`, `_NW`, and B | carrying, left foot forward | 85 px | 2 |
| `astronautA_carry_walk2_SE`, `_NW`, and B | carrying, right foot forward | 85 px | 2 |
| `astronautA_work1_SE`, `_NW`, and B | working, hammer up | 80 px | 2 |
| `astronautA_work2_SE`, `_NW`, and B | working, hammer down | 68 px | 2 |
| `astronautA_sit_SE`, `_NW`, and B | sitting | 56 px | 2 |
| `astronautA_cheer_SE`, `_NW`, and B | cheering | 90 px | 2 |
| `astronautA_play_strings_SE`, `_NW`, and B | playing a guitar | 58 px | 3 |
| `astronautA_play_bow_SE`, `_NW`, and B | playing a violin | 78 px | 3 |
| `astronautA_play_wind_SE`, `_NW`, and B | playing a trumpet | 77 px | 3 |
| `astronautA_play_drum_SE`, `_NW`, and B | playing a drum | 58 px | 3 |
| `astronautA_play_keys_SE`, `_NW`, and B | playing an accordion | 77 px | 3 |
| `astronautA_lie`, and B (no side) | lying down | 84 px wide | 2 |

- walk1: `The same astronaut as the reference image, identical face, helmet, suit, colours and proportions, now walking, in the middle of a step with the left leg stretched forward, the right leg back and the right arm forward. Same size of the figure as in the reference image. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. One single character, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`
- walk2: `The same astronaut as the reference image, identical face, helmet, suit, colours and proportions, now walking, in the middle of a step with the right leg stretched forward, the left leg back and the left arm forward. Same size of the figure as in the reference image. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. One single character, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`
- carry: `The same astronaut as the reference image, identical face, helmet, suit, colours and proportions, now standing with both arms stretched straight up and hands flat, as if holding a box above the head, but with empty hands. Same size of the figure as in the reference image. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. One single character, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`
- carry_walk1: `The same astronaut as the reference image, identical face, helmet, suit, colours and proportions, now walking with the left leg forward, both arms stretched straight up and hands flat as if holding a box above the head, but with empty hands. Same size of the figure as in the reference image. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. One single character, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`
- carry_walk2: `The same astronaut as the reference image, identical face, helmet, suit, colours and proportions, now walking with the right leg forward, both arms stretched straight up and hands flat as if holding a box above the head, but with empty hands. Same size of the figure as in the reference image. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. One single character, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`
- work1: `The same astronaut as the reference image, identical face, helmet, suit, colours and proportions, now standing with knees slightly bent, a small wooden mallet raised in the right hand. Same size of the figure as in the reference image. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. One single character, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`
- work2: `The same astronaut as the reference image, identical face, helmet, suit, colours and proportions, now leaning forward with the small wooden mallet swung down in front. Same size of the figure as in the reference image. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. One single character, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`
- sit: `The same astronaut as the reference image, identical face, helmet, suit, colours and proportions, now sitting on the floor with legs stretched out in front and hands on the knees. Same size of the figure as in the reference image. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. One single character, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`
- cheer: `The same astronaut as the reference image, identical face, helmet, suit, colours and proportions, now cheering with both arms thrown up and an open happy mouth, standing on tiptoe. Same size of the figure as in the reference image. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. One single character, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`
- play_strings: `The same astronaut as the reference image, identical face, helmet, suit, colours and proportions, now sitting on the floor playing a small walnut acoustic guitar held across the chest. Same size of the figure as in the reference image. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. One single character, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`
- play_bow: `The same astronaut as the reference image, identical face, helmet, suit, colours and proportions, now standing and playing a small walnut violin under the chin with a bow. Same size of the figure as in the reference image. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. One single character, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`
- play_wind: `The same astronaut as the reference image, identical face, helmet, suit, colours and proportions, now standing and playing a short thick golden trumpet held straight out, cheeks puffed. Same size of the figure as in the reference image. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. One single character, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`
- play_drum: `The same astronaut as the reference image, identical face, helmet, suit, colours and proportions, now sitting on the floor with a small cream hand drum between the knees, both hands raised above it. Same size of the figure as in the reference image. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. One single character, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`
- play_keys: `The same astronaut as the reference image, identical face, helmet, suit, colours and proportions, now standing and playing a small accordion with cream keys and dark pleats held in front of the belly. Same size of the figure as in the reference image. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. One single character, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`
- lie: `The same astronaut as the reference image, identical face, helmet, suit, colours and proportions, now lying flat on the back asleep, eyes closed, arms beside the body, head to the upper left and feet to the lower right. Same size of the figure as in the reference image. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. One single character, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no other people, no text and no logo.`

### Accessories by role

Small single pictures the game can lay over anyone, so that a medic or a scout is known at 60 px. Priority 3, not yet used by code. One picture each, front to the lower right, file name without a side.

- `gear_builder` (builder, 30 px wide): `A small walnut tool belt with one big wooden mallet and a brass spanner. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- `gear_carrier` (carrier, 28 px wide): `A small wooden back frame with two leather straps. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- `gear_scout` (scout, 18 px wide): `A pair of chunky brass binoculars on a short leather strap. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- `gear_medic` (medic, 22 px wide): `A small round cream shoulder bag with one simple rose-coloured cross. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

# Vehicles

The track is a single beam, 27 px wide and 15 px high, drawn in code. Trains hang over it, so nothing may reach below the underside of the car. All cars are one tile long along their way.

### `train_engine` train engine

Priority 2. Generate 1024x1024. In the game: 98 px wide, about 100 px high; also used, turned round, as the last car. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A small monorail engine shaped like a toy trumpet lying down: a rounded cream enamel body with a flared brass nose at the front, a wide dark glass window above it, walnut side panels and a flat underside with no wheels. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same train engine as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same train engine as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the rounded cream back with one small round window. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same train engine as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the rounded cream back with one small round window. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `train_cargo` cargo car

Priority 2. Generate 1024x1024. In the game: 98 px wide, about 85 px high; the code draws the goods on top. Views: make SE only; the others are made from it by mirroring.

```text
A small open monorail cargo car shaped like an open violin case: a walnut box with rounded ends, plush cream lining inside, empty, thick brass corner caps and a flat underside with no wheels. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same cargo car as the reference image, identical design, materials and colours, rotated so the front faces the lower left; it is exactly the same car. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left (mirrored for you, only if you want it exact): `The same cargo car as the reference image, identical design, materials and colours, rotated so the front faces the upper left; it is exactly the same car. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same cargo car as the reference image, identical design, materials and colours, rotated so the front faces the upper right; it is exactly the same car. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `train_tank` tank car

Priority 2. Generate 1024x1024. In the game: 98 px wide, about 95 px high. Not used yet: today the tank car is the tinted `monorail_trainBox`, which the elevator cabin also uses. Views: make SE only; the others are made from it by mirroring.

```text
A small monorail tank car shaped like a drum lying on its side: a fat pale-blue enamel barrel with cream drum-skin ends, two thick brass hoops, on a walnut cradle with a flat underside and no wheels. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same tank car as the reference image, identical design, materials and colours, rotated so the front faces the lower left; it is exactly the same car. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left (mirrored for you, only if you want it exact): `The same tank car as the reference image, identical design, materials and colours, rotated so the front faces the upper left; it is exactly the same car. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same tank car as the reference image, identical design, materials and colours, rotated so the front faces the upper right; it is exactly the same car. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `crew_rover` rover

Priority 3. Generate 1024x1024. In the game: 72 px wide, about 75 px high. It also replaces the old rovers among the discoveries. Views: make SE and NW; SW is SE mirrored, NE is NW mirrored.

```text
A small exploration rover shaped like a bandoneon on wheels: a short cream enamel body with walnut ends, a row of round brass buttons along the side, a big round front window, one brass horn as headlight, and four fat dark-brown round tyres. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same rover as the reference image, identical design, materials and colours, rotated so the front faces the lower left; we still see its front. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left: `The same rover as the reference image, identical design, materials and colours, rotated so the front faces the upper left; from behind we see the cream back with a spare tyre. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same rover as the reference image, identical design, materials and colours, rotated so the front faces the upper right; from behind we see the cream back with a spare tyre. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `elevator_cabin` elevator cabin

Priority 2. Generate 1024x1024. In the game: 62 px wide, about 90 px high. The code lays the family colour over the windows. Views: make SE only; the others are made from it by mirroring.

```text
A cargo cabin of a space elevator shaped like a rounded lantern: a walnut and brass capsule with four tall milky warm glowing windows, a cream enamel dome on top with a thick brass ring, and a small flat brass foot. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

- SW, front to the lower left (mirrored for you, only if you want it exact): `The same elevator cabin as the reference image, identical design, materials and colours, rotated so the front faces the lower left; it is exactly the same cabin. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NW, front to the upper left (mirrored for you, only if you want it exact): `The same elevator cabin as the reference image, identical design, materials and colours, rotated so the front faces the upper left; it is exactly the same cabin. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`
- NE, front to the upper right (mirrored for you, only if you want it exact): `The same elevator cabin as the reference image, identical design, materials and colours, rotated so the front faces the upper right; it is exactly the same cabin. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, same size in the picture, same light, no shadow, sharp focus, one single object, centred, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.`

### `supply_capsule` supply capsule

Priority 2. Generate 1024x1024. In the game: 88 px wide, about 100 px high; for deliveries from orbit and distress beacons. Views: one picture, file name without a side.

```text
A small landed supply capsule shaped like a hand bell: a rounded cream enamel bell-shaped shell with a walnut band, a thick brass rim at the bottom, three short thick landing feet and a coral-red ring at the top. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

# Space elevator

Five stages stand on each other in the middle of the 3x3 site (`elevator` above). They must read as one instrument that
grows: a brass foot, a walnut neck, strings, a horn, a head with tuning pegs. Every stage has a flat round top as wide as the
foot of the next one. The site, the ropes, the lamps, the scaffolding, the crane and the cable stay drawn in code. Each stage
is the same from every side: one picture. The code that stacks them must be changed to use them (ART.md).

### `tower_1` foundation and base

Priority 2. Generate 2048x2048. In the game: 264 px wide at the foot, about 172 px from the ground centre to its top. Views: one picture, file name without a side.

```text
The foot of a giant tower, shaped like the bell of a trumpet standing with its wide mouth on the ground: a very wide flared brass foot curving up to a narrower flat round top, cream enamel ribs, thick walnut buttresses all round and a teal patina ring near the top. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `tower_2_segment` tower frame, one of four equal segments

Priority 2. Generate 2048x2048. In the game: 122 px wide at the foot, about 90 px from the ground centre to its top. Views: one picture, file name without a side.

```text
One short segment of a round tower frame: four thick rounded walnut posts between a flat brass ring at the bottom and an identical flat brass ring at the top, one cream diagonal brace on each side. Straight up, as wide at the top as at the bottom, about as tall as wide. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `tower_3` cable and winch

Priority 3. Generate 2048x2048. In the game: 104 px wide at the foot, about 196 px from the ground centre to its top. Views: one picture, file name without a side.

```text
One tower segment holding a winch, shaped like the peg box of a cello: a round walnut housing with four thick bright strings running straight up through its open middle, two huge cream tuning pegs with brass caps sticking out left and right, and a flat brass ring at the bottom and at the top. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `tower_4` cargo cabin dock

Priority 3. Generate 2048x2048. In the game: 104 px wide at the foot, about 154 px from the ground centre to its top. Views: one picture, file name without a side.

```text
One tower segment that is a docking station, shaped like the valve block of a trumpet: three thick upright brass valve cylinders side by side inside a round cream enamel gallery with an orange band, a wide open dark dock gate at the front, and a flat brass ring at the bottom and at the top. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `tower_5` control station

Priority 3. Generate 2048x2048. In the game: 98 px wide at the foot, about 214 px from the ground centre to its top. Views: one picture, file name without a side.

```text
The top of a tower, shaped like a lighthouse built from a clarinet mouthpiece: a round cream control room with a ring of large warm glowing violet-tinted windows, a brass roof tapering to a thick cable socket, and a flat brass ring at the bottom. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

# Terrain

Rocks stand by the hundred, so they must stay quiet: two or three big shapes, no brass, no walnut. The first group replaces
the placeholder rocks by name and appears at once in every land, because the game tints them to the colour of the ground.
For that they must be **terracotta orange**, whatever land they are for. One picture each, name without a side; every other
one is mirrored so that they repeat less.

### `rock` rock

Priority 2. Generate 1024x1024. In the game: 90 px wide. Views: one picture, file name without a side.

```text
One low rounded boulder with one smaller stone beside it, in one plain terracotta orange stone. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `rock_largeA` large rock A, also cliffs

Priority 2. Generate 1024x1024. In the game: 89 px wide. Views: one picture, file name without a side.

```text
One big blocky rock with a flat top and two broad steps, about as tall as wide, in one plain terracotta orange stone. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `rock_largeB` large rock B, also cliffs

Priority 2. Generate 1024x1024. In the game: 92 px wide. Views: one picture, file name without a side.

```text
Two big blocky rocks leaning together, one taller, both with flat tops, in one plain terracotta orange stone. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `rocks_smallA` small stones A

Priority 2. Generate 1024x1024. In the game: 89 px wide. Views: one picture, file name without a side.

```text
Five small rounded stones loosely scattered, very low, in one plain terracotta orange stone. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `rocks_smallB` small stones B

Priority 2. Generate 1024x1024. In the game: 78 px wide. Views: one picture, file name without a side.

```text
Three small flat stones and a few pebbles, very low, in one plain terracotta orange stone. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `meteor_half` half-buried stone

Priority 2. Generate 1024x1024. In the game: 78 px wide. Views: one picture, file name without a side.

```text
One round pitted stone half sunk in the ground, in one plain terracotta orange stone. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `crater` small crater

Priority 2. Generate 1024x1024. In the game: 74 px wide. Views: one picture, file name without a side.

```text
One small round shallow crater with a soft raised rim, seen as a flat ring, in one plain terracotta orange stone. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `craterLarge` large crater

Priority 2. Generate 1024x1024. In the game: 82 px wide. Views: one picture, file name without a side.

```text
One round shallow crater with a wide soft raised rim and a darker middle, very flat, in one plain terracotta orange stone. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `bones` old ribs

Priority 3. Generate 1024x1024. In the game: 86 px wide. Views: one picture, file name without a side.

```text
The big curved ribs of a long-gone creature standing in a row like the strings of a harp, pale cream, chunky and friendly, not scary. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `rock_crystals` crystal stones

Priority 3. Generate 1024x1024. In the game: 81 px wide. Views: one picture, file name without a side.

```text
One low rounded boulder in terracotta orange stone with three short thick pale crystals growing from it. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `rock_crystalsLargeA` large crystals A

Priority 3. Generate 1024x1024. In the game: 75 px wide. Views: one picture, file name without a side.

```text
A tall group of thick pale six-sided crystals of different heights standing like organ pipes on a terracotta orange stone foot. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `rock_crystalsLargeB` large crystals B

Priority 3. Generate 1024x1024. In the game: 87 px wide. Views: one picture, file name without a side.

```text
Two thick pale six-sided crystals leaning apart like a tuning fork on a terracotta orange stone foot. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

## Only in one land

These give each land its own shape, in their true colours. They are packed but not used until `src/systems/map/look.gd` lists them.

### `canyon_spire` canyons: spire

Priority 3. Generate 1024x1024. In the game: 64 px wide. Views: one picture, file name without a side.

```text
One tall slim rock spire with three broad horizontal bands like a stack of drums, in dark red and rust brown stone. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `tar_pool` tar basin: bubbling pool

Priority 3. Generate 1024x1024. In the game: 110 px wide. Views: one picture, file name without a side.

```text
One flat round pool of glossy near-black tar with two big round bubbles and a soft dark grey-brown rim, very flat. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `tar_trunk` tar basin: stone trunk

Priority 3. Generate 1024x1024. In the game: 56 px wide. Views: one picture, file name without a side.

```text
One short petrified tree stump leaning to one side, dark grey-violet stone with a pale ring on top. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `frost_shards` frost flats: ice shards

Priority 3. Generate 1024x1024. In the game: 84 px wide. Views: one picture, file name without a side.

```text
A low group of thick rounded ice blocks in clear pale blue with deeper blue shaded sides. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `frost_drift` frost flats: snow drift

Priority 3. Generate 1024x1024. In the game: 104 px wide. Views: one picture, file name without a side.

```text
One low smooth curved snow drift with a clear soft blue shaded side, very low. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `highland_organ` crystal highlands: organ crystals

Priority 3. Generate 1024x1024. In the game: 92 px wide. Views: one picture, file name without a side.

```text
Seven thick upright six-sided crystals in a half circle, stepped from short to tall like organ pipes, violet at the foot and pale lilac at the tips. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One single object, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

# Discoveries and story sites

One picture for each look, a small scene of its own, about 200 px wide. These things came from other hands or lie there for
years: same materials, but dusty, faded and with one thing broken. Today the game puts them together from placeholder
pictures, so the painter must be told to use them (ART.md). All priority 3 except the first lander. No base plate.

### `site_lander_1` wrecked lander, cargo

Priority 2. Generate 1024x1024. In the game: 200 px wide. Views: one picture, file name without a side.

```text
A small wrecked cargo lander lying slightly tilted: a dented cream drum-shaped hull with a scorched brown side, an open walnut hatch, one bent landing leg and two dusty tins beside it. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, dusty faded warm palette. One small group of objects close together, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `site_lander_2` wrecked lander, broken in two

Priority 3. Generate 1024x1024. In the game: 200 px wide. Views: one picture, file name without a side.

```text
A small wrecked lander broken into two halves like an opened cello case, faded cream outside and dark inside, with a few walnut boxes between them. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, dusty faded warm palette. One small group of objects close together, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `site_lander_3` wrecked shuttle

Priority 3. Generate 1024x1024. In the game: 200 px wide. Views: one picture, file name without a side.

```text
A small wrecked shuttle shaped like a slim mandolin, nose dug in, one short wing standing up, scorched cream and brown. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, dusty faded warm palette. One small group of objects close together, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `site_lander_4` wrecked mining lander

Priority 3. Generate 1024x1024. In the game: 200 px wide. Views: one picture, file name without a side.

```text
A small wrecked mining lander with one big bent brass drill like a horn, half covered by three rust-orange stones. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, dusty faded warm palette. One small group of objects close together, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `site_probe_1` silent probe, large dish

Priority 3. Generate 1024x1024. In the game: 150 px wide. Views: one picture, file name without a side.

```text
A silent old space probe: one big dusty cream dish tilted to the ground on a round brass body with three thin-looking but chunky legs, one leg sunk in. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, dusty faded warm palette. One small group of objects close together, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `site_probe_2` silent probe, small

Priority 3. Generate 1024x1024. In the game: 130 px wide. Views: one picture, file name without a side.

```text
A silent old space probe shaped like a round music box with an open lid, a small bent dish on top and a coil of cable beside it. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, dusty faded warm palette. One small group of objects close together, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `site_rover` old rover

Priority 3. Generate 1024x1024. In the game: 110 px wide. Views: one picture, file name without a side.

```text
An old abandoned rover with a faded cream body, one missing wheel, tilted to one side, with a cracked round window and a little sand on its back. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, dusty faded warm palette. One small group of objects close together, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `site_outpost_1` old outpost, first hut

Priority 3. Generate 1024x1024. In the game: 210 px wide. Views: one picture, file name without a side.

```text
The ruin of a small outpost: one short cream corridor hut with a broken window and a walnut door hanging open, and three dusty tins. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, dusty faded warm palette. One small group of objects close together, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `site_outpost_2` old outpost, mast

Priority 3. Generate 1024x1024. In the game: 190 px wide. Views: one picture, file name without a side.

```text
The ruin of a small outpost: a leaning walnut frame mast with a fallen brass dish at its foot and one old lamp. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, dusty faded warm palette. One small group of objects close together, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `site_outpost_3` old outpost, dome

Priority 3. Generate 1024x1024. In the game: 210 px wide. Views: one picture, file name without a side.

```text
The ruin of a small outpost: a round drum-shaped hut with a torn cream skin roof and an old brass boiler beside it. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, dusty faded warm palette. One small group of objects close together, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `site_outpost_4` old outpost, workshop

Priority 3. Generate 1024x1024. In the game: 210 px wide. Views: one picture, file name without a side.

```text
The ruin of a small instrument workshop without a roof: a walnut workbench, a half-finished wooden harp frame without strings, and scattered boards. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, dusty faded warm palette. One small group of objects close together, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `site_outpost_5` old outpost, last camp

Priority 3. Generate 1024x1024. In the game: 200 px wide. Views: one picture, file name without a side.

```text
The last camp of an earlier crew: a small walnut desk with a round old radio, two folding stools and one lantern under a short cream canopy. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, dusty faded warm palette. One small group of objects close together, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `site_harp` the unfinished harp

Priority 3. Generate 1024x1024. In the game: 90 px wide. Views: one picture, file name without a side.

```text
A tall concert harp of honey-coloured wood, almost finished, with thick golden strings on one half and none on the other, standing on a low flat stone. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, dusty faded warm palette. One small group of objects close together, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `site_beacon` distress beacon

Priority 3. Generate 1024x1024. In the game: 120 px wide. Views: one picture, file name without a side.

```text
A small emergency pod shaped like a hand bell standing on the ground, dusty cream with a coral-red stripe, a round red lamp on top and one open tin beside it. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, warm brass and dark walnut wood with cream enamel panels and small teal patina accents, clean matte materials with soft highlights, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, dusty faded warm palette. One small group of objects close together, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `site_cave` cave

Priority 3. Generate 1024x1024. In the game: 230 px wide. Views: one picture, file name without a side.

```text
The mouth of a cave in a group of big rounded terracotta orange rocks, a wide round dark opening shaped like the sound hole of a guitar, facing the lower right. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One small group of objects close together, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `site_lookout` lookout hill

Priority 3. Generate 1024x1024. In the game: 230 px wide. Views: one picture, file name without a side.

```text
A small steep hill of stacked terracotta orange rock layers like a pile of drums, with a flat top. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One small group of objects close together, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `site_arch` canyon arch

Priority 3. Generate 1024x1024. In the game: 280 px wide. Views: one picture, file name without a side.

```text
A wide natural stone arch in dark red banded rock, shaped like the curved neck of a harp, open enough to walk through. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One small group of objects close together, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `site_geyser` tar geyser

Priority 3. Generate 1024x1024. In the game: 250 px wide. Views: one picture, file name without a side.

```text
A low wide cone of dark grey-violet stone with a pool of glossy near-black tar in the middle. No eruption. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One small group of objects close together, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `site_lake` frozen lake

Priority 3. Generate 1024x1024. In the game: 270 px wide. Views: one picture, file name without a side.

```text
A flat frozen lake of clear light-blue ice with three wide pale cracks like strings and a low soft snowy rim. Very flat. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One small group of objects close together, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

### `site_garden` crystal garden

Priority 3. Generate 1024x1024. In the game: 240 px wide. Views: one picture, file name without a side.

```text
A ring of thick violet and pale lilac six-sided crystals of different heights like organ pipes around a small open middle. Isometric view, orthographic camera turned 45 degrees and tilted 30 degrees down, no perspective, front facing the lower right. Stylised 3D render, chunky rounded miniature model, clean matte stone with soft highlights and wide simple facets, bright soft studio light from the upper left, neutral white light, no shadow, everything in sharp focus, no depth of field, clean silhouette, muted warm palette. One small group of objects close together, centred, fully visible with empty space around it, on a plain flat pure green background, with no ground, no scenery, no people, no text and no logo.
```

# Drawn in code, no pictures

Belts and everything on them, pipes and valves, track, cables between poles, the cable of the elevator, the blue and orange side
marks, doormats and roof signs, item tokens, deposits, smoke, sparks, light, weather, speech bubbles and all icons of the
interface. Their colours to go with this art are the "colony" set in `src/view/palette.gd`.
