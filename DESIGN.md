# Groove Line: game design

An isometric factory game for the phone. A crew of astronauts on a red planet builds a factory, builds a
space elevator, and ships musical instruments up it. Portrait, one thumb, played in a mobile browser.

## Goal: the space elevator

The elevator is built in five sections. Each finished section carries a new class of instrument.

| Step | Section | Needs | Then ship |
| --- | --- | --- | --- |
| 1 | Foundation and base | Concrete, iron plates | Bells, chimes, cymbals |
| 2 | Tower frame | Steel beams | Drums, tambourines, drum kits |
| 3 | Cable and winch | Steel cable, motors | Guitars, violins, banjos, pianos, harps |
| 4 | Cargo cabin | Frames, plastic | Trumpets, French horns, saxophones, accordions, marching sets |
| 5 | Control station | Circuits, control units | Electric guitars, electric pianos, synthesizers, xylophones, organs |

Each finished section adds a visible piece to the tower. When a set ships, the elevator plays a short
phrase on those instruments; each later shipment adds its instruments. The last shipment (tier 8) is
the full orchestra and plays the complete piece. That is the end of the game; play continues after.

Making music is the main job: more than a quarter of all machine work in the game goes into what is sent up.

- A shipment goes up in three cabins. The first two each play a part of the phrase, the last one all of it.
- Between these, from the first section on, orbit asks for a handful of one instrument the colony makes, a different
  one each time (3 bells, 1 piano). It goes up in a small cabin that plays a few notes of its own. Orbit says thanks,
  the crew is a little happier for a day, and every third time a capsule with parts comes down. Nothing waits for a
  small request: the tower's own order is served first, and after five minutes without a delivery orbit takes what
  there is or asks for something else. The next request comes five minutes after the last one.
- The very first of each instrument is a small show: the camera goes to the bench, four notes rise, and the tower answers
  with one long note.

## Map

One 300 by 300 map, five biomes, colony starts in the middle of the red plains beside the elevator site.

| Biome | Opens at | Rich in | Terrain |
| --- | --- | --- | --- |
| Red plains | Start | Iron, copper, limestone, a little coal, groundwater | Flat, easy to build on |
| Canyons | 2.7 Lookout | Coal, sulfur | Narrow floors between cliffs |
| Tar basin | 3.3 Scouting | Crude oil | Soft (rough) ground, most buildings need foundations (pipes, cables, junction boxes, tracks and wells do not) |
| Frost flats | 5.7 Frost expedition | Water ice, bauxite, tin ore (for brass) | Open and cold, astronauts tire faster |
| Crystal highlands | 6.5 Rich veins | Quartz, rich deposits of every ore | Plateaus behind cliff walls with a few passes |

Exploring: the map starts in shadow. Each astronaut clears about 8 tiles around them as they walk and
cleared land stays clear. A satellite dish clears about 40 tiles around itself. Rovers and trains clear
what they pass. Nothing can be built in shadow. Biome milestones do not clear shadow: they mark the
direction of the biome and unlock its resources for scanning.

Finding resources: deposits are hidden until scanned.

| Tool | Range | Shows | Unlocks |
| --- | --- | --- | --- |
| Hand scanner | ~15 tiles around an astronaut | Deposits of one chosen resource | 0.2 |
| Radar tower | ~60 tiles, needs power, sweeps slowly | Every deposit of the resources it is set to | 2.7 |
| Deep radar | Its whole biome | Quality, plus oil and water | 5.7 |

Only resources unlocked by milestones can be searched. A first scan shows the resource only; quality
(poor, normal, rich: mining speed x0.5, x1, x2) shows when an astronaut stands on it or by deep radar.

Trains (4.7): track is laid like a belt; stations load and unload through belt ports; a train loops a
list of stations; cargo cars hold one item type, tank cars one fluid. Track is a low piece: astronauts
hop it but wait for a passing train. Trains never crash; they wait.

## Tiers and milestones

A milestone that opens a new land also lights up its nearest deposit there and points to it.

One milestone at a time is worked on. The player starts it in Goals (in tier 0 only the first, the next ones start by
themselves), the crew carries its parts from storage to the
hub, and it is reached by itself when the last one is there. The hub has room for any amount of them and takes nothing
else; what lies there is not stock. Stopping, or starting another one, gives it all back to storage. Building sites come
first, and enough water and food stays with the crew. The hub has no belt side: the carrying is what the crew is for.

What milestones cost grows with the tiers, so that there are 1 to 3 minutes between two of them in tier 0, about 3 to 6 in
tier 1, 6 to 10 in tier 2 and more later. Water and food come early and stay cheap.

Inside a tier any order, except tier 0
which runs in order as the tutorial. Tiers 1 and 2 open when tier 0 is complete. Tiers 3 and 4 need
elevator section 1 built and shipped; tier 5 needs section 2; tier 6 section 3; tier 7 section 4;
tier 8 section 5.

| Tier | Milestone | Unlocks |
| --- | --- | --- |
| 0 Landing | 0.1 Hub | Hub, hand mining (dig site), storage pallet |
| | 0.2 First machines | Hand scanner, miner, smelter |
| | 0.3 Moving goods | Belts, crate |
| | 0.4 Survival | Water pump, pipes, water still, canteen; the packed water runs out |
| | 0.5 Shelter | First habitat, a new astronaut |
| | 0.6 Workbench | Hand crafting |
| 1 Workshop | 1.1 Shaping | Constructor: plates, rods |
| | 1.2 Sorting | Splitter, merger |
| | 1.3 Foundation | Elevator site, first section order |
| | 1.4 Farming | Crop dome, kitchen, food store |
| | 1.5 Bell foundry | Bell and chime recipes |
| | 1.6 Stockroom | Storage container, gear locker, crusher, first gear (carry frame, tool belt) |
| 2 Groundwork | 2.1 Stone | Limestone mining, concrete |
| | 2.2 Power | Coal generator, cables, junction boxes |
| | 2.3 Speed | Belt Mk2 |
| | 2.4 Paving | Foundations, ramps, stairs, walkways |
| | 2.5 Clean water | Water purifier, water tank |
| | 2.6 Cymbals | Cymbal recipe, packing station |
| | 2.7 Lookout | Satellite dish, radar tower, the canyons open |
| 3 Steel | 3.1 Foundry | Steel from iron and coal |
| | 3.2 Assembly | Assembler (2 inputs): beams, frames, trail boots |
| | 3.3 Scouting | The tar basin opens |
| | 3.4 Deep mining | Miner Mk2 |
| | 3.5 Second level | Raised platforms, support pillars, belt lift |
| | 3.6 Care | Medical bay, rescue of collapsed astronauts, medic kit |
| 4 Fluids | 4.1 Wells | Oil well, valve, deep water pump |
| | 4.2 Refining | Refinery: plastic |
| | 4.3 Drums | Membrane, drum workshop: drum, tambourine, drum kit |
| | 4.4 Fuel | Fuel generator, fluid tank |
| | 4.5 Filters | Smart splitter, large warehouse |
| | 4.6 Bigger crew | Bunk module, better meals |
| | 4.7 Monorail | Track, stations, cargo train, tank cars |
| 5 Strings | 5.1 Wire | Wire drawer, wire, steel cable |
| | 5.2 Greenhouse | Wood from greenhouse domes, sawmill |
| | 5.3 Luthier | Strings, tuning pegs; guitar, violin, banjo, piano |
| | 5.4 Manufacturing | Manufacturer (4 ports; motors use 3) |
| | 5.5 Crossings | Belt bridge, underground belt |
| | 5.6 New voices | Xylophone, harp, accordion |
| | 5.7 Frost expedition | The frost flats open, deep radar, warm suit |
| 6 Brass | 6.1 Alloy | Tin ore, alloy furnace, brass |
| | 6.2 Tubing | Tube bender, valves |
| | 6.3 Brass workshop | Trumpet, French horn, saxophone, marching set |
| | 6.4 Rover | Rover and rover bay |
| | 6.5 Rich veins | Miner Mk3, the crystal highlands open |
| | 6.6 Switches | Switch boxes for the power network |
| 7 Electronics | 7.1 Quartz | Quartz mining, circuit printer |
| | 7.2 Grid | Solar panels, battery bank |
| | 7.3 Magnets | Magnets and pickups |
| | 7.4 Pipe organ | Organ |
| | 7.5 Express | Belt Mk3 |
| | 7.6 Studio | Electric guitar, electric piano, synthesizer |
| 8 Orchestra | 8.1 The score | The full orchestra order is revealed |
| | 8.2 Rehearsal | A test shipment of one instrument from each family |
| | 8.3 Final shipment | The full orchestra goes up and the piece plays |

## Resources and production

Raw (map): iron ore, copper ore, limestone, coal, quartz, sulfur, bauxite, tin ore, crude oil, water.
Grown: wood and crops, in domes that need water and power.
Refined: iron, copper and steel ingots, brass, concrete, plastic, drinking water.
Parts: plates, rods, wire, steel cable, tubes, beams, membranes, boards.
Assemblies: frames, motors, circuits, magnets.
Crew supplies: packed rations (starting stock only), meals, drinking water.

Machine classes (no recipe has more than four inputs; one recipe per machine at a time, switchable):

| Class | Inputs | Makes | Unlocks |
| --- | --- | --- | --- |
| Smelter | 1 | Ingots | 0.2 |
| Constructor | 1 | Plates, rods, wire, tone bars, tuning pegs, keys | 1.1 |
| Foundry | 2 | Steel, brass (the alloy furnace does the same three times as fast) | 3.1 |
| Assembler | 2 | Beams, frames, shells, strings, valves, pickups | 3.2 |
| Refinery | 1-2, fluids | Plastic, fuel, membranes | 4.2 |
| Manufacturer | 3 or 4 | Motors, winch gear, cabin panels; control units, cabin systems, orchestra crates, organs | 5.4 |
| Instrument workshops | 2-4 | Finished instruments | with each family |

Bigger class, bigger footprint, more power, longer to build. Every input has its own belt port.

Times and amounts are chosen so that a line works out with few machines: nearly every part needs 1 maker for n
users, n for 1, or a ratio with no number above 4. `tests/content.gd` counts the exceptions and allows five.

Belts carry 120, 240 and 480 items a minute (Mk1, Mk2, Mk3); a pipe carries 8 units a second. The Miner Mk3 and the
deep water pump dig every deposit cell under them, so where they stand decides how fast they are.

### Storage

The hub is a home, not a warehouse. It holds what came with the landing (rations, bottled water, some iron plates);
these can be used up, and nothing new ever goes in. Everything else lies in storage the player builds, so where to
put a store is a decision: beside the ore, at the end of a belt, or next to the canteen.

| Store | Size | Holds | Costs | From |
| --- | --- | --- | --- | --- |
| Storage pallet | 1x1 | 24 things of two kinds, no belts | 1 iron plate | 0.1 |
| Crate | 1x1 | 80, a belt in and a belt out | 6 iron ingots | 0.3 |
| Food store | 1x1 | 160, only food, water and crops | 12 iron plates, 6 copper plates | 1.4 |
| Gear locker | 1x1 | 30, only gear for the crew | 4 iron plates | 1.6 |
| Storage container | 1x1 | 300 | 20 iron plates, 10 iron rods | 1.6 |
| Large warehouse | 3x2 | 2000 | 60 steel beams, 20 frames, 150 concrete | 4.5 |

- What is in a store shows on the map: goods stack up on a pallet, the others carry a small sign with the two most
  common items and how full they are. The card lists everything and says how busy the store is.
- A store takes anything, or up to four kinds the player picks on its card. Crew and belts both respect that. "Take
  everything out" empties a store before it is moved: with goods in it, it moves no further than 12 tiles.
- The crew uses the nearest store with room. The card of a store has one choice, who uses it: crew and belts, or belts
  only. A new one is for both. Once belts run in and out and no machine nearby
  is fed from it by hand, it becomes belts only by itself, which is said once; what the
  player chose stays. The crew still takes food and water out of any store, and what a building site, the hub or the
  tower waits for. To a store on a belt it brings only what its card names.
  Goods leave a store by belt only on a belt that starts at its orange mark; one that runs past takes nothing.
- One item never fills everything: the crew piles up a fair part of the room there is (a quarter, less with more kinds
  of goods), and always enough for what a goal, a site or the elevator asks. Of instruments it keeps 8 and of packed
  sets 4, or two more than are ordered.
- The crusher (1.6) destroys what a belt brings, except food and water, and pays in tickets. An item is worth the raw goods
  in it, made the cheapest way. The first ticket costs 60, each later one 10 more, up to 200. A ticket buys supplies
  worth about 55, so the trade is never a gain, or it goes towards the songbook.
- What fits nowhere lies on the ground as loose goods. They never spoil, count as stock, make way for new buildings,
  and are put away once there is room.
- The Stock screen lists all the colony holds, whether it grows or shrinks, and leads to the fullest store.

Power: when 2.2 Power is reached the supply from the landing lasts another seven minutes (less if a grid
that reaches every machine is already running); after that a machine without power runs at 30% speed.
A machine has power when a cable reaches it. The player drags a cable like a belt, from a power plant to a machine. It is one
line with two ends, buried in the ground: it runs under belts, pipes and paths, not under machines, and never crosses
another cable. Only at a junction box can it split. Every machine shows the watts it uses and every power plant what it
makes; all power plants on one network add up, and the cards say whether that is enough. When it is not, the newest
machines go without first.

Instruments are linked through shared parts; no instrument is an ingredient of another.

| Part | Made from | Used in |
| --- | --- | --- |
| Copper wire | Copper ingot | Strings, pickups, circuits |
| Strings | Steel wire wound with copper wire | Guitar, violin, banjo, piano, harp, electric guitar |
| Tuning pegs | Iron rods | Guitar, violin, banjo |
| Boards | Wood | Guitar, violin, piano, electric guitar, harp, xylophone |
| Keys | Wood, later plastic | Piano, electric piano, synthesizer, accordion, organ |
| Tone bars | Iron rods | Chime set, electric piano, xylophone |
| Copper discs | Copper plates | Tambourine, accordion, saxophone |
| Drum shell | Rolled steel plate | Drum, banjo |
| Membrane | Plastic | Drum, tambourine, banjo, accordion |
| Brass tubing | Brass | Trumpet, French horn, saxophone, organ |
| Piston valves | Brass, iron rods | Trumpet, French horn, saxophone |
| Pickups | Magnets, copper wire | Electric guitar, electric piano |
| Circuits | Quartz, copper wire | Electric guitar, electric piano, synthesizer |
| Frame | Steel beams | Piano, harp, organ, drum kit |

| Tier | Instrument | Parts |
| --- | --- | --- |
| 1 | Bell | Copper plate, iron rod |
| 1 | Chime set | Tone bars, iron rods |
| 2 | Cymbal | Copper plates |
| 4 | Drum | Drum shell, membrane |
| 4 | Tambourine | Membrane, plastic hoop, small copper discs |
| 5 | Guitar | Boards, strings, tuning pegs |
| 5 | Violin | Boards, strings, tuning pegs |
| 5 | Banjo | Drum shell, membrane, strings, tuning pegs |
| 5 | Piano | Frame, boards, strings, keys |
| 5 | Xylophone | Tone bars, boards |
| 5 | Harp | Frame, boards, strings |
| 5 | Accordion | Keys, membranes, copper discs |
| 6 | Trumpet | Brass tubing, piston valves |
| 6 | French horn | Brass tubing, piston valves |
| 6 | Saxophone | Brass tubing, copper discs, piston valves |
| 7 | Electric guitar | Boards, strings, pickups, circuits |
| 7 | Electric piano | Tone bars, keys, pickups, circuits |
| 7 | Synthesizer | Keys, circuits, plastic |
| 7 | Organ | Brass tubing, keys, frames, motor |

Sets, put together at the packing station: drum kit (3 drums, 2 cymbals, frame; tier 4), marching set
(1 trumpet, 1 drum, 2 cymbals; tier 6), orchestra sections (tier 8).

## Crew and survival

The player gives orders; astronauts do the work. The player places a blueprint, an astronaut brings
the parts from storage and assembles it. Astronauts take jobs from a queue on their own: build, carry,
eat, drink, sleep. Until belts take over they also carry goods, but only pile up so much of each item in
storage, and they leave the last parts alone when what a machine makes of them is already plentiful.
What the elevator has ordered comes first, and is not worked into something else meanwhile. Nobody takes a carrying
job with full hands: what no store takes is laid on the ground.
The player can hold deliveries to the elevator back on its card; small requests from orbit go up all the same. They hop over low pieces and go around tall ones. They do not walk through each
other. More astronauts build faster and need more food, water and beds.

Needs: drinking water (pump, pipes, still or purifier, bottles, canteen), food (rations from home, then crop dome,
kitchen, canteen), beds (habitats set the crew limit). Astronauts take breaks to eat, drink and sleep.

A day in the life: when someone is thirsty or hungry they walk to the door of the canteen, step inside for a few
seconds and take one bottle or one portion from its shelves; if they want both before long, they take both. The crew
fills the canteen from storage, or a belt does. Until there is a canteen they do the same in the hub, or from storage once the landing supplies are gone, and when no store
has any they take it straight from the still or the kitchen. When they are
tired they walk home, to the one bed that is theirs in a habitat, a bunk module or the hub, and sleep inside. Those
without a bed lie down on the ground beside the hub, rest badly and grumble. The hurt and the sick walk into the
medical bay, or to their own bed when there is none, and stay until they are well.

All of this shows on the map. Buildings people use have a door with a mat in front of it; nothing tall may be built
on that cell, and if a belt lies there they squeeze in from another side. Little heads above the roof show who is
inside and what they do there: a cup, a bowl, a z or a plus. The canteen (the hub while there is none and its supplies last) carries a sign
with its bottles and portions, amber when the colony has less than a day left and red at zero. A crossed-out cup over
someone's head means there is nothing to drink anywhere. The Crew panel shows the way of the water and of the food as
a row of pictures, marks the first broken link and leads to it.

Decline: fine, then hungry or thirsty (slower, warning icon), then collapsed (stops, countdown), then
dead. About one in-game day without water or three without food before collapse, then a few real
minutes of countdown. Another astronaut can bring supplies to a collapsed one or carry them to the
medical bay. A grave marker stays where an astronaut died and the crew panel keeps the name.

The game pauses when the app is closed. Low stocks raise an alert before anyone is hungry. Two
candidates offer to come when there is a free bed and enough food and water; the chosen one arrives at
the landing pad and costs a delivery of goods. If the whole crew dies the base stays; after a delay a relief ship lands
one astronaut with rations. Expeditions: an astronaut sent into the shadow carries rations and water;
too long a trip ends in a collapse. An astronaut walled in is flagged in the crew panel.

Traits: everyone has two or three, at least one strength and one weakness, never two that contradict.
They are data in src/data/traits.gd.

| Strength | Effect | Weakness | Effect |
| --- | --- | --- | --- |
| Strong back | Carries 6 items, not 4 | Weak arms | Carries 3 items |
| Quick hands | Builds 30% faster | Two left hands | Builds 20% slower |
| Light eater | Hungry 25% slower | Big appetite | Hungry 25% faster |
| Light sleeper | Half the sleep | Heavy sleeper | Sleeps twice as long |
| Pathfinder | Sees 3 tiles further, rough ground is no slower | Short-sighted | Sees 2 tiles less far |
| Long legs | Walks 15% faster | Slow walker | Walks 20% slower |
| Sure-footed | Half the accidents | Clumsy | Twice the accidents |
| Hardy | Loses 30% less health | Frail | Has 30% less health to lose |
| Cheerful | Better mood at all times | Gloomy | Worse mood at all times |
| Medic | Treats and revives twice as fast | Dry throat | Thirsty 20% faster |
| Music lover | Twice the lift from a shipment | Loner | Unhappy when every bed is taken |
| Quick study | Skills rise 50% faster | Homesick | Unhappy more than 40 tiles from the hub |
| Iron stomach | Unclean water rarely hurts | Feels the cold | Frostnip twice as fast |

Skills: building, hauling, scouting and medicine, 0 to 10. Newcomers start between 0 and 3 and rise with
practice, slower the higher they are. At 10 they build, walk with a load or treat others 50% faster, or see
50% further into the shadow.

Health: a bar apart from food and water. Injuries and illnesses are named conditions:

| Condition | Comes from | Does | Mostly |
| --- | --- | --- | --- |
| Sprained ankle | Landing badly after a hop, only when exhausted or starving | Walks 30% slower | Minor |
| Strained back | More than two days of work without sleep | Carries 2 items fewer | Minor |
| Bruised ribs | A train that comes while they are on the track | Walks and works 20% slower | Serious |
| Stomach bug | Unclean water | Works 25% slower, thirstier | Minor |
| Frostnip | Minutes on the frost flats away from any bed | Builds 30% slower, worse in the cold | Minor |

Unclean water: a still boils water but does not clean it. While the colony has a still and no water purifier
(2.5), every drink has a small chance (3%) of a stomach bug. The bottles packed for the landing are clean.

Minor conditions heal in two or three days of ordinary work. Serious ones do not heal without rest and
drain health. Below half health or with something serious, astronauts lie down on their own, in a medical
bay if there is room, else a bed, else the floor, and get up only to eat and drink. A bed heals six times
faster than walking about, a medical bay fifteen times, and a visit from another astronaut speeds it up
again. The unwell get a bed first when there are too few. At no health they collapse, with the usual rescue.
With beds nobody dies of an injury unless the player keeps sending them on.

Mood: from hot meals or only rations, a bed or the floor, sleep, long shifts, a full house, a death, a
shipment (a day's lift), pain, hunger, and nature. It follows slowly. High mood works up to 10% faster, low
mood up to 20% slower with longer breaks. Nobody breaks down or refuses to work. The card lists the main
reasons. Without a bed astronauts sleep on the floor, later and less well.

Choosing arrivals: two candidates are shown side by side with traits and skills. The game goes on; they wait
as long as it takes, and the crew panel brings the choice back. "Let anyone come" there skips the choice. The
first two astronauts are a builder and a carrier with gentle weaknesses. A relief ship brings whoever it can.

### Roles and gear

Looks: two bodies, trim in the suit, and six colours of hair (black, brown, ginger, sand, grey, dark red). A
newcomer gets what the fewest others have. The hat shows the role, on the map, on cards and in the crew list.

Roles: any, builder (yellow hard hat), hauler (brown cap), scout (green band with an aerial), medic (white cap
with a cross). A role is a preference and forbids nothing: jobs go to whoever is closest, and work of their own
kind counts as 0.35 of the way, other work as 1.8 (builder and hauler) or 1.3 (scout and medic), care as 0.25 for
a medic. Skill makes work feel closer still. So a colony of one does everything whatever the role. Scouts are
asked first to look at a find; scouts and medics spend their free time near the hub, and medics leave hauls more
than 25 tiles out to others. The role is set on the card or by tapping the hat in the crew list, which also counts
them. Everyone has a suggested role from their best skill and traits, shown on the candidate cards. Newcomers get
it by themselves once the player has given anyone a role. Titles: new here (five days), skilled (skill 5), master
(8), legendary (10). At 8, or after a moment to be very proud of, the crew gives them a nickname; a tap on the
Story side goes through six others and none.

Gear: three slots, tool, pack and suit. Gear is made in ordinary machines, never wears out, and lies in the gear
locker (or any store). While a gear locker stands, those whose role can use a piece walk there and put it on, the
ones who need it most first. The player can choose a piece or nothing for each slot on the card. Gear of the dead
goes back to storage, and its next owner remembers them.

| Gear | Slot | Made of | Machine | From | Does | Worn by |
| --- | --- | --- | --- | --- | --- | --- |
| Tool belt | Tool | 4 iron plates | Constructor | 1.6 | Builds 40% faster | Any, builder, hauler |
| Carry frame | Pack | 6 iron rods | Constructor | 1.6 | Carries 3 more | Any, builder, hauler |
| Trail boots | Suit | 2 steel plates, 4 iron rods | Assembler | 3.2 | Walks 15% faster, 70% on rough ground | Everyone |
| Medic kit | Tool | 2 copper plates, 4 drinking water | Assembler | 3.6 | Treats and rescues 60% faster | Medic |
| Warm suit | Suit | 3 membranes, 2 plastic | Assembler | 5.7 | Three times as long in the cold, no extra hunger there | Scout |

Carrying by hand has a reach. Once belts are known, the crew feeds machines, miners and generators only from, and
empties them only into, stores within 12 tiles. A faint ring round the selected machine or store shows it. The card
says "Fed by hand" or "Too far to carry. Bring a belt." Building sites, the hub, the elevator, food, water and what
they are made of are carried any distance. The coach suggests spots within reach, and when a machine
stands too far from its goods it suggests moving it, a belt, or a store beside it.

### Music together

Everyone has one favourite instrument, always one the factory can make. It is on the card of a candidate and of
everyone in the crew. When storage holds more than two beyond what the elevator and orbit still want, those who love
that instrument walk over and take one, and it is theirs for good: they carry it on their back and are glad about it.
The player can also give one by hand from the card, even the last one. Until then the card shows the wish. When
someone dies, their instrument is laid down at the memorial, or goes back to storage when there is none.

The music circle (with the bell foundry, 1.5) is a lamp to sit around: up to 4 play, others come to listen. The
bandstand (5.3) has room for 7. On an ordinary evening up to four in ten of the crew come, after a shipment and
on "Play now" six in ten, only those close by, and it is a job like any other: it takes working time. Thirst,
hunger, an order, a storm and a collapse come first. Whoever owns nothing rings a bell from storage or claps.

| When | How long |
| --- | --- |
| Every second evening | 2 phrases, about 20 seconds |
| On a birthday of someone who plays | 2 phrases |
| After a shipment | 4 phrases, with the new tune |
| "Play now" on the circle's card, every two minutes at most | 4 phrases |
| The evening after a death | 1 slow phrase by the closest friend |
| All five families at the bandstand, once in a tier | A concert of 8 phrases for everyone |

Players are happier for a day and a half, listeners for a day, music lovers twice as much. Everyone who was there grows
closer, rivals who play together most of all, and the whole colony builds and carries 8% faster for two days. Another evening makes
this last longer, never grow.

What is played follows from who is there: tune, second voice, chords, bass, beat and shine, each on the instrument that
suits it, on the chords of the elevator music. Skill in music (0 to 10, first notes, shaky, steady, tight) rises with
each evening, faster beside a friend. Beginners play fewer notes, off the beat, and miss some. The best play the full
part. Rivals drag. The part of someone who died stays empty for three evenings. Orbit listens in, and once asks for a
recording. The band is heard only near the circle, never over the elevator, and never when the sound is off.

The songbook (menu, or the card of a music circle) lists the tunes of the game and the songs the player writes. A song is
a grid of 16 steps, half a beat each, or 32 with a ticket part: 11 rows for the melody, 7 for the bass, 4 drums, all
from one scale, so nothing sounds wrong. Up to three melody notes and one bass note go together. A note rings until the
next one, two beats at most. The band plays all tunes and songs in turn, a new song first, or the one chosen at the
circle. It adds nothing of its own to a song: a line without a fitting instrument stays silent, and players who share a
line take turns. Beginners come in late and leave out notes, but never play a wrong one. The workshop lends an
instrument for a line that nobody can play. Free are two slots, the Sunny scale and the melody; tickets open the rest.

## Weather and time

A day lasts four minutes and begins at dawn; the last 30% is night. Nothing about it can be lost or
forgotten: the time of day follows from the clock, and storms and meteor showers follow from the seed.

| What | When | What it does |
| --- | --- | --- |
| Night | Every day, the last 72 seconds | The map turns deep blue. Working machines, homes, lamps, belts and helmets glow. Solar panels give nothing |
| Dust storm | First on day 3 or 4, then every 3 to 6 days, for 60 to 90 seconds | Announced 20 seconds ahead with where it comes from. A wall of dust crosses the screen; big ones bring lightning. Solar panels give 30%, astronauts walk at 75% speed and lift the shadow over 60% of the distance |
| Frost | Frost flats, all the time | Coldest at night and in storms; rime spreads over the ground |
| Meteor shower | First on day 5 to 7, then every 6 to 10 days, at night, never in a storm | Two to five meteors. Each leaves a crater with a small deposit of something found in that land. Never within 6 tiles of a building or an astronaut |

A meteor that falls on explored land is announced with what it left. One that falls in the dark is only
heard of; the deposit shows when an astronaut gets there. If someone walks under a falling meteor it
burns up. By day, soft cloud shadows drift over the land; at night the crystals of the highlands twinkle.

A strip under the status line shows where the sun or moon stands, the time of day and the weather.
North is up and to the right before the view is turned, as on the rover's signs.
## Events and discoveries

Discoveries: 29 sites are hidden on every map, picked from the seed, on ground that can be walked to and
never within 20 tiles of the landing. The better ones lie farther out. A site shows when its land leaves the
shadow (a message, a mark over it, an arrow at the edge of the screen). Tap it, or its line in the journal,
and send someone; after a few seconds there the result card opens and goods go to storage.

| Site | Number | Where | Gives |
| --- | --- | --- | --- |
| Wrecked lander | 7 | Everywhere | Supplies or parts, rarer farther out, and a page of its log |
| Silent probe, old rover | 4 and 3 | Everywhere | Choose: parts, or pay a repair and see a large area |
| Old outpost | 5 | Outer lands | The log of an earlier crew, in order whichever is found first; the fifth brings their unfinished harp home |
| Cave | 5 | One per land | A rich deposit |
| Lookout hill, canyon arch, tar geyser, frozen lake, crystal garden | 1 each | One per land | Names the land, shows 30 tiles around, lifts the mood for a day |
| Distress beacon | By event | In the shadow | A stranded astronaut joins, or waits there for a free bed |

Events: one card at a time, never in the first eight minutes, then four to six minutes apart. A card has one
to three choices and says what each does. The game runs on; the card can be put aside as a badge, and after
two and a half minutes the first choice, always a safe one, is taken. No event can ruin a colony: a jammed
machine works itself loose, a request that runs out costs nothing.

Kinds: requests from orbit (ten minutes, a crate or a new astronaut in return), supply capsules and trade,
moments in the crew, beacons, small troubles, and moments of the colony (first night, a death, ten people,
halfway up the tower).

Radio: people on Lantern station hear the music. Marit runs control, Benno cooks, Pim is seven. They answer
every section and shipment and call now and then. Messages show in a banner that leaves by itself.

The journal button (lower left) holds the discoveries and the log: the last 200 lines of what happened.

People: every astronaut has a home region, a former job, a hobby and an instrument they play or wish they
could, told in two sentences on the card and never at odds with their traits (a medic was a nurse, not a
baker). Names do not repeat. Each wears a trim colour that is the same on the map, the card and the crew
panel. The words are in src/data/chatter.gd.

Story: the card has a second side with the last twenty things that happened to them and the day: landing,
the first thing they built, the last part for something big, injuries, rescues, finds, shipments, new land,
friends, birthdays. The year is 40 days long; a birthday lifts everyone's mood a little that day. Only a
few of these become alerts, at least eight minutes apart.

Speech bubbles: every 6 to 10 seconds one astronaut in view says two to six words about what is going on:
the job, thirst, pain, night, cold, a storm, a shipment, a loss, or something their traits or instrument
bring up. Never behind a panel and not from far out. They can be turned off.

Friends and rivals: a bond grows while two astronauts are near each other, faster or slower by their traits.
About one pair in six drifts apart instead. Time alone gives nobody more than three friends; a rescue
brings any two closer. A friend nearby lifts the mood, friends rescue each other first and mourn five days.
Rivals only mind sharing a home, and pick another bed when there is one nearby.

Idle: with nothing to do they sit near the hub, look at the elevator, stand with a friend or stretch, and at
night go to bed earlier. Work ends it at once.

Remembered: the crew panel keeps the dead with their days, the cause, who they were, their proudest moment
and a line from their friends. The first death opens the memorial, a quiet decoration.

## Factory rules

Collisions: everything is solid. Floor pieces (foundations, walkways) are walked on and built on. Low
pieces (belts, pipes, rails, small rocks, crates) are hopped over. Tall pieces (machines, habitats,
walls, the elevator) block. Cliffs block except by ramp or stairs. Belts and pipes cannot cross on one
level: crossing needs a belt bridge, an underground belt or the raised level. Items on a belt keep a
gap and queue; nothing piles up or falls off. A foundation cannot be removed while something stands on
it. Removing a building returns its parts.

Foundations: machines need level ground (flat tiles or foundations). Foundations bridge craters and
rough ground. Astronauts walk faster on them. Height: ground plus one raised level, joined by ramps,
stairs and belt lifts.

Splitter: 1 belt in, up to 3 out, alternates, skips a full output. Merger: up to 3 in, 1 out,
alternates. Smart splitter: a filter per output plus overflow.

## Phone controls

Top strip: alerts; tapping one moves the camera there. Bottom bar: Build, Remove, Crew, Scan, Goals.
Above the bar while a tool is active: rotate piece, confirm, cancel, undo. Corner: rotate view, pause
and speed.

| Gesture | Look mode (default) | Tool mode |
| --- | --- | --- |
| One-finger drag | Move the camera | Move the outline |
| Two-finger drag | Move the camera | Move the camera |
| Pinch | Zoom | Zoom |
| Tap | Select and inspect | Place a point |

Building: pick an item; an outline appears slightly above the finger (green fits, red collides); drag,
rotate, confirm; the tool stays active. Belts, pipes and track: tap the start, tap the end, the game
previews a route with corners; confirm. Foundations fill the rectangle between two taps. Tapping an
astronaut opens a card with food, water, job and a Go here button. The view turns in quarter steps.
Outlines can be placed while paused.

Help: the card of a miner or machine at work has a large Help button, and tapping the building again while its card
is open does the same. Each tap adds two seconds, six at most, in which that one building works half as fast again.
It never makes goods without inputs or room. It matters in the first half hour and is lost beside a real factory.

Move and Copy: the card of anything the player built, except belts, pipes and track, offers both. Move lifts the
outline off the building, which works on where it is until the new place is confirmed; it keeps its direction, recipe,
filter, contents and the work it has begun, and costs nothing. Cancel leaves it alone. A dish that was moved does not
clear new land. A music circle cannot be moved while the band is on. Copy places more of the same with the same direction, recipe and filter, at the normal price.

Production: a page behind the Stock screen lists what was made and used each minute over the last two minutes, and
the balance: red when clearly more is used than made, green the other way round, white when about even. What the crew
eats, generators burn, astronauts keep as their instrument and the elevator receives counts as used; parts for new buildings and milestones do not. A tap on
a row lists the buildings behind it and leads to them.

Sides: blue marks show where goods go into a machine, orange marks where they come out. The shapes differ
too: blue is an arrow head pointing into a notch, orange a whole arrow leaving; round marks are for pipes.
They show on the outline while placing, as small pads on the ground until a belt or pipe is connected, and
large on the selected machine, with the item each side takes. The card names the sides as seen on the
screen, and its Rotate button turns a finished machine in place. A belt or pipe that starts or ends near a
free port snaps to it, and always runs from an orange side to a blue one.
## Atmosphere

The elevator is the centre of the colony. Its five stages stand on each other, and from the third on the
cable runs out of the picture with small lights climbing it. The next stage shows as a faint outline inside
its scaffolding and fills up with what is delivered. A ring of lamps on each stage takes the colour of its
family when that shipment has gone up: bells yellow, drums red, strings green, brass orange, electric
violet.

The last cabin of a shipment is a show of about twelve seconds (the others and the small ones leave while the player
goes on, with a short banner and rising notes): the camera eases to the tower, the cabin lights up and leaves
with a rumble, notes rise with the music, the crew cheers, and the camera goes back to where it was. A tap
skips it. The final shipment sends one cabin for each family under fireworks, and the win is told when the
piece is over. The show never stops the simulation.

Things at work look and sound alive, only while they are on the screen and never when far away:

| What | Looks | Sounds |
| --- | --- | --- |
| Furnaces, generators | Smoke, a glow, a small bob | A low hum that grows with the number of machines |
| Workshops | Sparks; instrument makers give off notes | A soft note for each finished piece |
| Miners | Dust and bits of ore | A wooden tick |
| Belts | A glint on the faster ones | A light clatter |
| Crew | Footprints that fade, dust | Cheers at a launch |
| Places | | Wind, hollow wind in the canyons, bubbling tar, ringing ice, crystal chimes, insects at night |

The notes of the machines wait for the next sixteenth of the beat of the elevator music and belong to the
same scale (C major pentatonic), so a busy factory plays a slow, loose tune. It is silent while the elevator
plays. The menu has switches for less motion (no camera moves, shakes or bobbing) and for the factory music.

## Art

Kenney Space Kit (CC0) packed into assets/atlas.png. Items, belts and anything the pack lacks are
drawn in code. Our own images replace pieces later: same name, angle and light, four directions.
