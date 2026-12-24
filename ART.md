# Groove Line: the art bible

What the game should look like, why, and how a picture gets into it. The prompts are in `art/PROMPTS.md`.

## The idea in three sentences

A crew of instrument makers has landed on a red planet, and they build everything the way they build instruments.
A furnace wears a bell, a house is a drum, a pipe bends like a French horn: warm brass, dark walnut and cream enamel, with a
little teal patina, on terracotta ground. It looks like a set of well-made wooden toys on a table in soft light: matte,
rounded, chunky, never gritty and never pixel art.

## What makes it ours

The test for every piece: cover its name and ask "which instrument is this?" and "what does it do?". It needs an answer to
both. One instrument to a piece; two make a muddle.

| Family | Borrows from | How to read it |
| --- | --- | --- |
| Hub | Upright piano | Lid as roof, keys as facade |
| Extraction | Metronome (miners), tuba and sousaphone (pumps), harp (oil well) | Leaning pyramid = digs; coiled brass = pumps |
| Smelting | Church bell, hand bells, carillon | The bell is the hood; more bells, better furnace |
| Production | Piano hammers, music box, pipe organ, grand piano, violin scroll, horn, synthesizer | Low open arch in and out, one big mechanism on top |
| Food and water | Glass bell jar, accordion, steel pan, horn kettle, panpipes | Glass grows, copper boils |
| Instrument workshops | The instrument they make | One large area in the family colour |
| Storage | Instrument cases and trunks | Walnut, latches, cream lining |
| Power | Concertina, bagpipe, xylophone, bongos; cymbal stand, bass neck | Bellows make power, necks and stands carry it |
| Homes and care | Drums, harmonica, barrel organ, accordion | Round and cream, warm round windows |
| Transport | Trumpet nose, violin case, xylophone deck, tambourine | Long and low |
| Elevator | One instrument that grows: horn foot, neck, strings, valves, head | See below |

Motifs that come back on every scale:

| Motif | Used as | Smallest size in the game |
| --- | --- | --- |
| f-hole | Vent in a wall | 6 px wide, 16 px high; two at most |
| Tuning peg | Valve, anchor, insulator, railing knob | 8 px |
| Drum lug | Bolt on round walls | 6 px, at most 8 around |
| Bell flare | Hood, mouth, exit | A third of the piece |
| Piano keys | Control strip, facade | 5 px a key, at most 8 keys |
| String bridge | Support across a roof | 8 px thick |
| Valve cap | Button, gauge, lamp cup | 8 px |

## Palette

### Materials

| | Light | Base | Shade | Share of a piece |
| --- | --- | --- | --- | --- |
| Cream enamel | `#fbf2df` | `#f0e2c7` | `#cdb998` | 35 to 45%, mostly what faces up |
| Brass | `#e8c46a` | `#c99a3d` | `#8a6426` | 25 to 30% |
| Walnut | `#7a4e36` | `#5c3a28` | `#3a241a` | 25 to 30%, always the base |
| Teal patina | `#86c4b8` | `#4e9a90` | `#2f6b66` | 5%, never more than 10% |
| Glass, lit | `#fff0c8` | `#ffcf80` | `#e09a4c` | Windows only |
| Glass, growing | `#d3e8c4` | `#a3cda0` | `#6b9a78` | Domes only |
| Black lacquer | `#4a3c38` | `#2a1c17` | `#1b120f` | Mk3 trim, openings |

No pure white, no pure grey, no pure black. The importer finds the background and its shadow by their lack of colour, so
grey and white parts can be eaten.

### Tiers

A better machine keeps its shape and gets richer trim and one or two more kit parts.

| Tier | Trim | Extra parts |
| --- | --- | --- |
| Mk1 | Brass `#c99a3d`, plain | 1 lamp, 1 moving part |
| Mk2 | Steel guards `#7f93a8` beside the brass | A second moving part, a small tank |
| Mk3 | Black lacquer `#2a1c17` with bright brass `#e8c46a` | Three parts, a wide glowing slot |

### Ground, rocks and contrast

Contrast of each material with the ground (1 = invisible; 3 = clear at arm's length), by day:

| | Red plains `#c8643f` | Canyons `#a34a36` | Tar basin `#5f4d52` | Frost flats `#bcd2de` | Highlands `#6a7fa8` |
| --- | --- | --- | --- | --- | --- |
| Rock tint in the game | `#ffffff` | `#e0a890` | `#6a8c94` | `#78c8ff` | `#6cb4ff` |
| Cream | 3.1 | 4.6 | 6.1 | **1.2** | 3.1 |
| Brass | **1.5** | 2.3 | 3.1 | **1.6** | **1.6** |
| Walnut | 2.6 | 1.7 | **1.3** | 6.4 | 2.5 |
| Teal | **1.2** | 1.8 | 2.4 | 2.1 | **1.2** |

What follows from it:

- **Brass alone disappears on the red plains**, where every game starts. An all-brass smelter was the first thing the test
  pictures showed to be weak. The outline of a piece must be cream above and walnut below; brass lies inside it.
- Every machine has a cream area of at least a third of its top. That also carries it through the night, when brass drops
  to 1.3 on red and cream stays at 2.4.
- Every machine has a walnut base plate. On the frost flats it is what is seen first; in the tar basin the cream roof is.
- Teal is a small surprise, never what makes a shape readable.
- Copper `#c4703f` is the colour of the ground (1.1). Copper things get a cream band or a walnut foot.
- Rocks have no brass, walnut or cream. Whatever has those colours was built by somebody.

### Families, marks and interface

| Use | Colours |
| --- | --- |
| Families (lamps of the tower, one large area on each workshop) | Bells `#ffe27a`, drums `#ff6a5c`, strings `#6fe08e`, brass `#ffa03c`, electric `#a992ff` |
| The same in enamel, for painted walls | `#e3bd55`, `#c9564a`, `#6fa06e`, `#d98a3a`, `#8c78c4` |
| Goods in, goods out | Blue `#55b8f5`, orange `#ffa62e`. No piece has a large flat area in either |
| Interface | Accent `#f2a63c`, good `#86d684`, bad `#ff8371`, panel `#1b1617` at 94%. The dark warm panels stay; they suit the walnut |
| Night on the map | Multiplied by `#5e80d4`; lamps `#ffb861`, fire `#ff7a2e`, cool light `#9edbff`, grow light `#f273d9` |

Colours of everything drawn in code are in `src/view/palette.gd`: set "placeholder" now, set "colony" for this art. Change
`USE` when the twelve priority 1 pieces are in, not before. `--palette=colony` after `--` tries it out.

## Shape and proportion

One tile is a diamond of 130 by 65 px at zoom 1. On a phone the game is mostly seen at 0.6 to 0.8.

| Footprint | Base width in the picture | Highest point above the middle of the base | Whole picture |
| --- | --- | --- | --- |
| 1x1 low (crate, pallet, dig site) | 114 to 122 px | 50 | 122 x 80 |
| 1x1 | 122 px | 100 | 122 x 130 |
| 2x2 | 244 px | 160 | 244 x 220 |
| 3x2 | 306 px | 170 | 306 x 246 |
| 3x3 | 367 px | 200 | 367 x 292 |

- Why those heights: 65 px of height hide one tile straight behind. At 100 a 1x1 machine leaves the head of an astronaut and
  the mark behind it in sight. Only the towers may go higher (radar 150, refinery 175, power tower 158).
- The base covers 94% of the footprint, so a thin line of ground stays between neighbours. Floor tiles cover 100%.
- **Base plate**: every machine stands on a thin square walnut plate, 5 to 6 px thick. It is part of the design, and it is
  what the importer measures. A 3x2 piece has a plate of three by two. Round pieces stand on a square plate too: a round
  base alone would come out about 40% too big.
- Big shapes: 60% one main shape, 30% a second, 10% detail. Corners round like a bar of soap. Nothing thinner than 4 px.
- **Front**: the front faces the lower right in the first picture. What is made leaves there, so the exit arch is there and
  close to the ground.
- **Belt sides**: at the first facing goods enter at the back (upper left) and leave at the front (lower right); further
  inputs are on the long sides. On 2x2 machines the exit is in the right half of the front. `art/PROMPTS.md` lists the sides
  of each piece, `--preview` shows them as blue and orange marks. Give a side with a port a low arch or a socket, or a
  plain wall; never a door, a window or a chimney.
- **Doors** are for people: hub, habitats, canteen, mess hall, medical bay. Walnut, rounded, about 34 px wide and 45 px
  high, in the middle of the front, level with the plate. Only the canteen has its door on the side (lower left), because
  belts run through its ends. Machines have no doors, only arches and hatches.

## Light and shadow

- One soft light from the upper left. On a box the top is lightest, the left wall a little darker, the right wall darkest.
- The soft shadow lies close around the base. The importer turns it see-through, limits it to 30% and fades it out just past
  the footprint, so that it does not dim the belts and marks beside it.
- No light painted on the ground, no glow around the piece, no rim light: the game adds glow, smoke and night.
- Glowing parts are painted in their lit colour at normal strength, like a lamp by day.

## Detail

- Smallest feature: 4 px in the game, which is 3% of the width of a 1x1 piece. Thin rods, cables, meshes, fine grain,
  small rivets, scratches and writing all turn to noise. Leave them out or make them thick.
- At most seven things to name on a piece ("bell, collar, body, door, plate" is five).
- **Squint test**: the preview shows each piece at phone size, and beside it blurred. In the blurred one you must still see
  the main shape, the light top against the ground, and which way it faces. If two machines look the same blurred, change
  the shape of one, not its colour.

## What moves, and how

Bodies are generated plain and still. Movement comes from three places.

**1. Whole-piece motion in code** (exists): a bob while working, a pop when finished, smoke, sparks, notes, glow.

**2. Kit parts laid over the body** (parts in `art/PROMPTS.md`, code still to be written). A part is put at a spot of the
machine, given in tiles and height so that it turns with the view: `[part, x, y, height, motion]`.

| Part | Pivot | Motion |
| --- | --- | --- |
| Gear, fan | Middle | Spin. Made as a flat front view and tilted by code: onto the lower-left wall with the axes (1, 0.5) and (0, 1), onto the lower-right wall with (1, -0.5) and (0, 1), onto a roof with (1, 0.5) and (-1, 0.5), each scaled to fit |
| Piston (piano hammer) | Middle of the bottom | Up and down 8 px, 1 to 2 beats a second, neighbours half a beat apart |
| Chimney, tank, pipe stub | Middle of the bottom | Still; the chimney is where smoke starts and swells by 3% with each puff |
| Lamp | Middle of the bottom | Colour: green works, amber waits for goods or room, red has no power |
| Antenna | Middle of the bottom | Sways by 4 degrees |
| Control panel | Middle, tilted as the gear | One key lights at a time |
| Crate | Middle of the bottom | Shown at the exit when the output is full |

Beats should follow the elevator music (104 a minute, as `tower.gd` uses it), so that a factory looks as if it kept time.

| Class | Motion | Parts |
| --- | --- | --- |
| miner | Bob; the metronome arm swings by 20 degrees | Piston as arm, lamp |
| Pumps, wells | The valve caps go up and down in turn | Pistons, pipe stub, lamp |
| Smelting | The bell sways by 2 degrees, the glow of the door flickers | Chimney, lamp |
| Workshops | Hammers in a row, one gear | Pistons, gear, panel, lamp |
| Instrument workshops | As workshops; notes rise when one is finished | Gear, panel, lamp |
| generator | The bellows squeeze to 92% of their width; the flywheel spins | Gear, chimney, lamp |
| radar, dish | Turning through the four views would jump, so the body stays and a flat ring sweeps over the drum skin | Lamp |
| Homes, canteen, medical bay | Still. Windows light up when someone is inside | Lamp |
| storage | Still. The crate shows how full it is | Crate |
| station | The bars of the deck light one after another towards the car | Lamp |
| belt, pipe, track | Drawn in code as now | |

**3. Frames, for people only.**

## Astronauts

About three heads tall, like a wooden toy: large round head, short thick limbs, big boots and gloves. Cream suit, walnut
straps, boots and gloves, a clear open helmet so that the face and hair show, a small backpack. 76 px tall in the frame; the
game enlarges them to about 87. At 60 px on the phone one must see: the light suit, the dark boots, the trim colour, the
hair, and which way they face.

- **Trim** is the collar, both shoulder pads and both cuffs, in one flat amber `#ffb52e`. This is the only amber on the
  figure, because the game swaps it for the person's own colour (twelve colours in `src/systems/crew/suit.gd`). So no brass
  on suits. Trim takes a tenth to a sixth of the figure and must be seen from all four sides.
- **Two bodies** now (A and B). More faces come cheaply later by repeating the standing picture with other hair.
- **Role marks**, laid over the figure: builder a tool belt with a mallet, carrier a wooden back frame, scout binoculars,
  medic a round bag with a cross. One at a time, from the highest skill.

| Animation | Frames | Views to make | Speed |
| --- | --- | --- | --- |
| Stand | 1 | 2 | Breathing by a 1% stretch in code |
| Walk | walk1, stand, walk2, stand | 2 | 8 a second, faster on walkways |
| Carry | carry, carry_walk1, carry, carry_walk2 | 2 | As walking |
| Work | work1, work2 | 2 | 4 a second; sparks on work2 |
| Sit, cheer | 1 each | 2 | Cheer hops in code |
| Lie | 1 | 1 | Used asleep, ill and collapsed |
| Play: strings, bow, wind, drum, keys | 1 each | 2 | Rocks by 3 degrees to the beat |

Every instrument in the life stories fits one of the five: strings (guitar, banjo, mandolin, ukulele, bass, harp), bow
(violin, cello), wind (trumpet, horn, flute, clarinet, harmonica), drum (drums, tambourine), keys (piano, accordion).
**Fallback**: whoever has no picture for a pose shows the standing one with the hop and the stretch the game has now.
So the crew can be replaced with four pictures, and the walk can follow later.

If the two steps of the walk do not look like the same person, do not fight it: keep the hop.

## The lands

| Land | Shapes | Only here |
| --- | --- | --- |
| Red plains | Low, round, wide apart | Old ribs like a harp |
| Canyons | Tall blocks in wide bands | Spire like a stack of drums |
| Tar basin | Flat and glossy, few rocks | Bubbling pool, stone trunk |
| Frost flats | Smooth drifts, thick shards | Ice blocks, snow drifts |
| Crystal highlands | Upright, stepped | Crystals like organ pipes |

Rocks are made in terracotta orange and tinted by the game (`src/systems/map/look.gd`), so one set serves five lands. They
have two or three flat tones and no more contrast than the ground: rocks are where the eye rests. Ground, deposits, craters'
stains and cliffs' shading stay in code.

## The elevator

It is the centre of the colony and the one piece that may be tall. From the ground up: a trumpet bell with its mouth on the
ground, a walnut neck of four equal segments, a peg box with four strings running through it, a valve block with the
cabin's dock, and a head with glowing violet windows. It gets narrower with each stage (264, 122, 104, 104, 98 px at the
foot). Every joint is a brass ring; the rings hide the seams. The ring of family lamps, the ropes, the scaffolding and the
cable are drawn in code. The cabin is a lantern, so that its light can take the colour of the family.

## Discoveries

Things from before the colony use the same materials but faded, dusty and with one thing broken: a missing leg, a bent
horn. The five outposts belong to the earlier crew and hold more and more of the harp they were building; its honey-coloured
wood is the brightest thing among them. Natural sites use only stone, ice, tar and crystal. No scene is grim: no bodies,
no blood, no wreck still burning. The memorial and the graves are plain, pale and quiet.

## Icons

Icons of the interface stay flat, drawn in code in one colour, 24 px and larger. They are signs, not pictures. Building
buttons show the piece itself (its `SE` picture), so they change by themselves. Item tokens stay in code: shape says what
kind of thing it is, colour which one; every instrument has a shape of its own, a set is an open case with its lead
instrument inside, and all have the same light rim. `tests/tokens.gd` checks that colours of one shape stay apart in both sets.

## Night

The night multiplies the map by a deep blue; then the lamp layer lights what is awake. Cream turns pale blue, brass almost
black, so windows and roofs carry the scene.

- What may glow: windows of homes, furnace doors, the lamp part, the globe of the lamp, growing glass, the slot of the
  circuit printer, the windows of the cabin and the control room. Nothing else.
- Today the game brightens a whole building. Better later: a second picture, `NAME_lit`, with only the glowing parts on
  black, laid over at night. It can be painted over the finished picture by hand; no prompt gets it to line up.

## What the generator will get wrong

| Trouble | What to do |
| --- | --- |
| The design changes between views | Make `SE` first and attach it as reference for the others; ask only for the turn. Two views are enough for most pieces, as the importer mirrors the rest. If the back will not match, make it plainer: a plain back never looks wrong |
| Four views that agree | Ask for "a turntable sheet with four views of the same object, front to the lower right, lower left, upper left, upper right" in one picture, cut it up, and use it as the reference if it is too small to use itself |
| The angle is not 2:1 | Attach the smelter as the reference for angle. The importer measures the plate and tells how far off it is. Up to about 15% `"squash"` puts it right; beyond that make it again |
| Real perspective, with lines meeting in the distance | Reject it. Add "orthographic, no perspective" at the end of the view sentence |
| Each picture at another scale | Does not matter: the plate is measured. That is why every machine needs one |
| No transparent background, or a painted checkerboard | Always ask for flat white. The importer cuts it out. Reject checkerboards |
| An off-white or shaded background | Fine up to a light vignette. Dark or patterned: make it again |
| Cream parts that melt into the white | Look at the preview for bites in the edge. Lower `"tolerance"` to 0.02 for that picture, or ask for "a thin dark walnut trim along every outer edge" |
| Gaps that stay white | `"holes": true` for that picture |
| Text, logos, extra little objects | Make it again; do not repair by hand |
| Too much fine detail | Add "simple, few large shapes, like a wooden toy" to the first sentence |
| The front points the other way | Mirror the file and name it for the side it really shows |
| Mirrored light | A mirrored view has its light from the right. With soft light nobody sees it on small pieces. For the hub, the elevator and big halls make all four views if it bothers you |
| The walk cycle | The hardest of all. Take the hop instead |

Generate at 2048 when offered, else 1024, and keep the originals somewhere safe: the game holds only the reduced ones, and a
desktop version will want them larger.

## Accepting a picture

Look at `--preview`. All must be yes.

1. Can you name the instrument, and guess what the machine does?
2. In the blurred small one: main shape, light top, which way it faces?
3. Does the plate fill the outlined tiles, with its near corner in the near corner?
4. Is the light from the upper left (except in mirrored views)?
5. No higher than the table above, with no warning from the importer?
6. Is the edge clean: no white rim, no bites, no leftover specks?
7. Are the blue and orange marks free, with an arch or a plain wall behind them?
8. Beside the smelter: the same brass, the same walnut, the same roundness?
9. No text, no thin lines, no chimney or moving part that the kit should supply?
10. Do the views look like one object, with doors and colours in the same places?

Then see it in the game, by day and by night and from another side:

```text
tools/shot.sh OUT.png --scenario=art_piece --piece=smelter --turn=1
tools/shot.sh OUT.png --scenario=art_piece --piece=smelter --part=0.85
```

## How a picture gets into the game

| File | What it holds |
| --- | --- |
| `art/placeholder/` | The placeholder pack, packed. Never changes |
| `art/src/NAME_SE.png` ... | Our finished pictures, 512x512, written by `tools/import_art.py` |
| `art/map.json` | Which building uses which of our pictures, and pictures drawn by name that are swapped |
| `art/mirror.json` | Views made from other views |
| `art/sizes.json` | Sizes the building table does not know: small pieces, parts, people, rocks |
| `art/offsets.json` | Corrections by hand |
| `assets/atlas.png`, `atlas.json` | What the game loads, made by `tools/make_atlas.py`. The map goes along inside `atlas.json` |

A new picture has the id of its building as its name and stands beside the placeholder in the atlas. `Art.dress` gives
it to the building when the tables are loaded, with turn, scale and tint reset, so `src/data/buildings.gd` is not edited. A
piece without all four views is left out of the map and keeps its placeholder. Only pictures with the name of a placeholder
(rocks, `astronautA`) take its place directly. To take a piece out again, delete its line in `art/map.json`, run
`python3 tools/make_atlas.py` and then `godot --headless --path . --import`.

`python3 tools/test_import_art.py` tests the importer with a stand-in smelter it draws itself; `tests/art.gd` tests the game's side.

## Still to do in code

The pictures of machines, buildings, rocks, standing astronauts, train engine and cargo car, and rover work as soon as
they are imported. The rest is packed but needs code first:

- **Kit parts**: a painter that lays them over working machines, and a table of spots for each machine.
- **Crew frames** and the trim: `src/systems/crew/suit.gd` recolours only the placeholder people (a mask of fixed size).
  New people keep their amber trim until a mask is made from it; `painter.gd` picks no frames yet.
- **Elevator**: `STAGES` and `LAMPS` in `src/systems/progress/tower.gd` hold placeholder names, scales and heights.
- **Cabin, tank car, supply capsule**: they share placeholder pictures with other things (`monorail_trainBox`,
  `rocket_topB`), so the code must ask for them by their own names.
- **Discoveries**: `src/systems/finds/painter.gd` puts scenes together from parts; it should draw one picture for each look.
- **Rocks of one land**: add their names to the lists in `src/systems/map/look.gd`.
- **Lights at night**: `src/systems/weather/lamps.gd` works out the top of the lamp, power tower and radar from the scale of
  the placeholder (158 and 60 px). It should ask `Marks.top_of`. Until then a new lamp would shine from above its globe.
- **Doors**: hub and homes draw their mat a little off the middle (`shift` 0.3 in the building table). With the new doors in
  the middle of the front it should be 0.5.
- **Colours still fixed in code**: power poles without a picture and cables (`power.gd`), doors and mats
  (`house_signs.gd`), scaffolding (`tower.gd`), discoveries drawn in code (`finds/painter.gd`), the arrows and signs of the
  interface.
