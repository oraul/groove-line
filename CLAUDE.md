# Groove Line: working rules for this repository

Groove Line is a Godot 4.5 game (GDScript, GL Compatibility renderer) exported to the web and played
on a phone in portrait. Read DESIGN.md for what the game is. This file says how the code fits together.

## Running things

- Godot is on PATH as `godot`. There is no editor; scenes are built in code.
- `tools/test.sh NAME` runs `tests/NAME.gd` headless; `tools/test.sh` runs all. A test is
  `extends RefCounted` with `func run(main: Node) -> bool` (may `await`). It starts from a fresh game
  with seed 1. Use `Sim.step(n)` to advance the simulation by exact ticks. Print failures with printerr.
- `tools/shot.sh OUT.png --scenario=NAME [--after=SECONDS]` runs the game on a virtual display
  (720x1280) and saves a screenshot. A scenario is `tests/scenarios/NAME.gd` with
  `func setup(main: Node) -> void`. Look at the PNG with the Read tool. Anything visual must be checked
  this way before it is called done. Write screenshots to your scratch folder, never into the repo.
- After adding a script with `class_name`, run `godot --headless --path . --import` once.
- `tools/import_art.py FOLDER` brings finished pictures into the game (green screen out, fitted to the tiles, working
  and idle pictures, atlas). `art/PROMPTS.md` has the prompt for every piece.
- `tools/export.sh` builds the web version into `docs/`, which GitHub Pages serves. Run it and commit `docs/` only when publishing a new playable build.
- GDScript warnings that are treated as errors will stop a script from loading: after every change run
  a test and read the output for "SCRIPT ERROR" or "Parse Error".

## Layout

- `src/core/`: `iso.gd` (class Iso: grid maths), `art.gd` (autoload Art: atlas, draw_sprite, draw_item),
  `defs.gd` (autoload Defs: content tables and their schema), `world.gd` (autoload World: map state,
  placing, collision, item transfer, storage, save), `building.gd` (class Building), `sim.gd` (autoload
  Sim: fixed 0.1 s tick, system registry).
- `src/view/world_view.gd`: class WorldView, the camera and renderer.
- `src/data/stories.gd` has the texts of events, radio and discoveries, `src/data/chatter.gd` what
  astronauts say and what goes into their stories.
- `src/data/old_saves.gd`: renames what is gone when an older save is read. Add an id there when you remove one.
- `src/data/content.gd`: all items, recipes, buildings, milestones, tiers, elevator sections, biomes.
- `src/view/tokens.gd`: draws every item in code, chosen by `shape`; an instrument or a set has its own id as shape, and an
  instrument is what has a row in `src/data/instruments.gd` (ask `Art.is_instrument(id)`). Two
  items that share a shape need clearly different colours (`tests/tokens.gd`).
- `src/systems/NAME.gd`: one Node per system, loaded by `src/main.gd` if the file exists. SYSTEMS there
  has names and tick order: mapgen, weather, explore, finds, power, machines, belts, pipes, crew, storage, tickets, stats,
  progress, trains, audio, band, events, firsts, fx, coach. Helpers of a system are in `src/systems/NAME/`. `src/ui/hud.gd`: the HUD root Control, loaded if it exists; main sets
  its `view` and `main` properties before it enters the tree.
- Read the doc comments at the top of `world.gd`, `defs.gd`, `sim.gd` and `world_view.gd` before writing
  code. They are the contract.

## Rules

- Change the world only through World's API. Do not edit files under `src/core/`, `src/view/` or
  `src/main.gd` unless your task says so; if the core lacks something, work around it in your own files
  and say so in your final report.
- Stay inside the files your task names. Other systems are being written at the same time by others;
  reach them only through `Sim.sys("name")` and always handle null.
- Tests must not depend on content ids that may change. Register what you need with
  `Defs.add_building`, `Defs.add_item`, `Defs.add_recipe` inside the test, with ids prefixed `t_`.
- Save and load: keep per-building state in `Building.data` (plain data) so it is saved for you; keep
  system-wide state in `save_state()` / `load_state()`. After `load_state` everything must run as before.
- Performance matters on a phone: no per-frame work over the whole map or all buildings in `_process`;
  draw only `view.visible_buildings` / `view.visible_cells`; keep per-tick work proportional to what is active.
- Text shown to the player is plain sentence case English, short, no jargon.
- Every tap target in the HUD is at least 88 px (the canvas is 720 wide, so 88 px is about 44 pt).
- No model names, no personal names, and no notes about how the code was written in code or comments.

## Building classes and who owns them

`def.class` decides which system runs a building. Content must use exactly these classes and params.

| Class | Owner | What the def needs |
| --- | --- | --- |
| hub | progress | one per colony; holds the landing supplies in `inv`; takes only the parts of the milestone that is collected (`wants`, any amount), kept apart in `delivered`: no stock, nobody eats or takes it. No ports: belts cannot run in, the crew brings it |
| storage | core, storage | capacity; optional params.accept = [item ids], params.kinds = most different items, params.each = capacity counts per item; optional belt ports. `data.filter` = items the player chose (what else lies in it is stray: `World.strays(b)`, never given to a belt, carried away by the crew), `data.clearing` = being emptied, `data.belts_only` = who uses it, one choice (`World.belts_only(b)`, `World.set_belts_only(b, on)`): missing until somebody has chosen, true by itself the first time belts run in and out and the crew feeds no machine from it (storage.gd, then also `data.by_itself`), never changed against the player. Ask `World.brings_to(b, item)` and `World.hauled(b, item)` what the crew does; belts are not affected. The crusher (id `crusher`) has params.crush = true: what a belt brings is destroyed and counted in `data.crushed`, nothing is ever in it (`World.crushes(b)`) The gear locker (id `locker`) has params.gear = true and accepts only gear: astronauts equip themselves there |
| pile | core | loose goods on the ground, id `loose_pile`; made by `World.drop_loose`, gone when empty, pushed aside by `World.place` |
| elevator | progress | size 3x3; takes section and shipment deliveries through `wants` |
| miner | machines | needs_deposit = [items]; params.rate (items per second on a normal deposit); params.per_cell = true counts the rate for every deposit cell of that item under it; out port (belt for solids, pipe for fluids). Covers ore miners, dig sites, water pumps and oil wells |
| machine | machines | machine = recipe group key; power; ports (one "in" per input, "out" per output; kind pipe for fluids); params.speed (default 1) |
| generator | power | gen; params.fuel = {item: seconds one unit burns} (empty = needs no fuel, e.g. solar) |
| battery | power | params.store (energy units) |
| cable | power | 1x1, height "buried": lies in the ground under belts, pipes and floors, never under a machine or another cable. One line with two ends; `data.sides` and `data.tie` hold what it is joined to (power/grid.gd). Laid with `belts.plan_route` and `power.lay` |
| pole | power | junction box (id `power_pole`): joins every cable end, box, generator, battery and machine that touches it; the only place where a cable splits |
| switch | power | switch box, a junction box that can be turned off: `data.on` |
| belt | belts | params.speed (cells per second); facing = direction of travel |
| splitter, merger, smart_splitter | belts | 1x1; input side is behind the facing, outputs front/left/right (reverse for merger) |
| belt_bridge | belts | carries a belt straight across another belt or pipe |
| underground | belts | params.range; entrance and exit pair up in a line |
| belt_lift | belts | moves items between level 0 and level 1 |
| pipe | pipes | no facing; joins neighbouring pipes and pipe ports |
| valve | pipes | pipe that can be closed: `data.open` |
| tank | pipes | capacity (fluid units) |
| foundation | core | height "floor", level 0 |
| platform | core | height "floor", params.level = 1 (the HUD places it on level 1) |
| stairs | crew | joins level 0 and level 1 in the facing direction; also crosses a cliff edge |
| walkway | crew | height "floor"; astronauts walk faster |
| deco | none | walls, railings, pillars, lamps, signs: just collision and a sprite. The `memorial` is one too; no milestone unlocks it, the crew does after the first death |
| habitat | crew | params.beds |
| canteen | crew | capacity; params.stores = true; params.accept = ["ration", "meal", "drinking_water"] |
| medbay | crew | params.beds |
| landing_pad | crew | where new astronauts arrive |
| music_spot | band | params.players (how many can play), params.radius (cells round it where others sit and listen); height "low" |
| dish | explore | params.radius: cleared when built |
| radar | explore | params.radius; power; params.deep = true for deep radar |
| station, track, rover_bay | trains | see trains task |

Fixed ids other code relies on. Items: iron_ore, copper_ore, limestone, coal, sulfur, bauxite, tin_ore,
quartz, crude_oil (fluid), water (fluid), wood, crops, ration, meal, drinking_water (a solid, bottled).
Buildings: hub, elevator, landing_pad. Flags set by milestones (`World.flags`): scanner (0.2),
power_grid (2.2), map_canyons (2.7), map_tar (3.3), rescue (3.6), better_meals (4.6), map_frost (5.7),
map_highlands (6.5). Biome indices: 0 red plains, 1 canyons, 2 tar basin,
3 frost flats, 4 crystal highlands. Gear (src/data/gear.gd, each an item with a recipe of the same id): tool_belt,
medic_kit, carry_frame, trail_boots, warm_suit.

Power rule: until the flag `power_grid` is set every machine counts as powered. After it, a building
that draws power and is not supplied runs at 30% speed (`b.powered = false`); it never stops dead.
A building has power only when a cable end or a junction box touches it. What only uses power passes none on; generators and
batteries join all cables that end at them. `def.power` and `def.gen` are watts.

## Core additions worth knowing

- `World.can_rotate(b) -> {ok, reason}` and `World.rotate(b) -> bool` turn a building where it stands, keeping id,
  contents, recipe and data. `building_moved(b)` fires before `building_changed`: a system that remembers cells or
  ports of a building must look again.
- Doors: classes hub, habitat, canteen and medbay are entered through a door, `def.door = {cell, dir}` like a port (the
  middle of the front without it). `Building.door() -> {cell, dir, to, shift}` gives it on the map, `World.at_door(c)`
  tells whether a cell is in front of one, and `World.can_place` refuses tall pieces there. Keep `door.to` free.
- Height "buried" is a slot of its own below belts and floors: `World.buried_at(c)`; `World.object_at` never gives it.
  `World.goes_over(def)` tells whether a piece may lie above it.
- `HUD.show_piece(def_id)` opens Build at the card of a piece.
- Who uses a store: a store for belts only gives the crew food and water (`World.NEEDS`), strays, everything while it is emptied, and
  what a building site, the hub or the tower waits for. A store on a belt without a filter gets nothing by hand. So `World.stock(item)`
  is what can be built or delivered, `World.stock_free(item)` what the crew may use for machines or take for itself.
  `World.stock_take` is for what the player pays: any store, those for belts only last.
- `World.room_in(b, item)`, `filter_of(b)`, `set_filter(b, items)`, `on_belt(b)`. `World.stock()` counts storage, what is
  left in the hub and loose goods. `World.refund(item, n, at)` puts goods in storage and lays the rest down near `at`:
  always pass the cell. `retired: true` in a building def: only stands in old saves.
- Moving (systems/logistics/move.gd): `check(b, cell, facing, level) -> {ok, reason}`, `apply(b, cell, facing, level) -> Building`.
  The building is taken out and placed again with its contents and data, so it has a new id: `building_removed`,
  `building_added`, `building_moved` and `building_changed` fire. `HUD.start_move(b)` and `HUD.start_copy(b)` start the tools.
  A store, tank or canteen that holds something moves 12 cells at most (`Reach.CELLS`); an empty one anywhere.
  `can_lift(b) -> {ok, reason}` says no for a music circle while the band is on.
- `view.add_sign(painter)` in `collect_draw` draws above the whole map in full light. Use it for marks the player
  must see at night (blocked, no power, needs help); `view.add_custom` is dimmed with the map.
- `view.work_light = true` lifts the night while the player builds or looks at a building; the HUD sets it every frame, nobody
  else does. Port pads are drawn as signs in the dark.
- Swapping in place (`logistics/swap.gd`): a splitter or merger over a belt, a junction box over a cable, a better belt over a belt and a better miner of
  the same size over a miner take its place at once, with direction, recipe and contents. Storage pays the difference in
  cost at once. `World.can_place` still says no there: ask `Swap.check(def_id, old)`, and use `Swap.apply(list)`.
- `view.things_changed(cells)` after changing deposits or land: redraws the ground there.
- The view turns, so never write "north" into a saved or logged text; say "far from the base" and give the alert its
  cell. `finds.direction(from, to)` is for text that is on screen now.

## What systems offer each other

Every system may implement `describe(b: Building) -> String` (one or two short lines about a building
it owns, "" otherwise), `actions(b: Building) -> Array` of `{id: String, label: String}` and
`do_action(b: Building, id: String) -> void`. The HUD shows these on the building's card.

- crew: `astronauts: Array` of objects with `name: String`, `pos: Vector2` (fractional cell),
  `level: int`, `alive: bool`, `food: float` and `water: float` (0..1), `state: String` ("fine",
  "hungry", "thirsty", "collapsed", "dead"), `job_text: String`, `traits: Array` of ids (src/data/traits.gd),
  `skills: Dictionary` (building, hauling, scouting, medicine: 0..10), `health: float` and `mood: float`
  (0..1), `conditions: Array` of `{id, severity}` (src/data/conditions.gd), `mood_why: Array` of
  `[text, amount]`; every effect of traits and conditions goes through `a.mod(key, base)`; `send_to(astronaut, cell: Vector2i)`;
  `astronaut_near(cell: Vector2, radius: float) -> Object`; `beds() -> int`;
  `find_path(from: Vector2i, to: Vector2i) -> Array` (cells, empty if none);
  `candidates: Array` (two astronauts who offer to come, or empty), `choose_candidate(index) -> bool`,
  `feeds_itself() -> bool` (the colony has cooked a meal at some time; until then newcomers wait for a pile of rations),
  `arrival_block() -> String` (why nobody can land, or ""), `auto_choose: bool` (take whoever comes; tests that
  expect arrivals set it).
  Signals: `astronaut_died(a)`, `astronaut_arrived(a)`, `candidates_ready(list)`.
  `join(cell, name = "", from_sky = false, found = "")` is for someone who turns up without being chosen: with traits,
  a life and a first story line (`spawn` makes a plain one for tests). `remember(a, text, weight)` adds to someone's
  story, `watch(at, seconds)` makes those who are free look up, `bubbles` turns speech bubbles on and off.
  Going indoors (crew/indoors.gd): `a.inside` is the id of the building someone is in, or 0; `a.pos` is the cell at
  its door meanwhile, and they are not drawn and cannot be tapped. `inside(b) -> Array` who is in there,
  `doing_inside(a) -> String` ("drinking", "sleeping", ...), `a.home` the building with their bed or -1,
  `residents(b) -> Array`, `outlook(a) -> String` what they do about their needs. An order or a job elsewhere brings
  them out. `chain.water()` and `chain.food()` give the supply chain link by link with the first thing that is wrong
  (crew/chain.gd). Stand-ins for astronauts in tests lack these: read them with `a.get("inside")`.
  Roles (crew/roles.gd, `crew.roles`): `a.role` is "any", "builder", "hauler", "scout" or "medic", a preference that
  weights the distance to work and never forbids any; `roles.choose(a, role)`, `suggest(a)`, `count_text()`,
  `title(a)`, `full_name(a)` with the nickname `a.nick` (`a.name` stays the key).
  Gear (crew/gear.gd, `crew.gear`): `a.gear` is {slot: item id} for "tool", "pack" and "suit", `a.gear_lock` the
  player's choice for a slot ("" = nothing); `gear.lock(a, slot, item)`, `gear.unlock(a, slot)`. Effects are in
  `a.mod()`; call `a.changed()` after setting `a.gear` yourself. `a.hair` is an index into Looks.HAIR (crew/looks.gd).
  Pass the astronaut as `who` to `Suit.draw` or `Suit.bust` to get hair, hat and gear.
  An astronaut also has `life` and `story`. Carrying (crew/work.gd): what a site or the elevator is short of goes first.
  Jobs from other systems: `work.claim(a, kind, steps) -> bool` gives a job to someone who is free, `work.drop(a)` ends
  it. A step `{do: "band", what, b or node}` calls `band.work(a, step, dt) -> bool` (true = done) once they are there.
- band: `a.life["favourite"]` is everyone's favourite instrument (an item the factory can make, see
  src/data/instruments.gd), `a.owns` is `{item, day}` or `{}`, `a.music` 0..10 how well they play, `a.sessions` how often
  they did. `about(a, newcomer = false) -> [text, is_wish]`, `can_give(a)`, `give(a) -> bool` hands over the favourite,
  `playing_text(a)`. `sessions.start(kind, circle = null) -> bool`, `sessions.on()`, `sessions.playing()`, `sessions.guest(a)`.
  Signals: `session_started(kind)`, `session_ended(kind, done)`. What sounds is written by band/arranger.gd from
  src/data/band_music.gd; `godot --headless --path . -- --test=band --written` prints it as text.
  `tunes()` the tunes of the game (-1 evening, else elevator entries), `tune_name(id)`, `can_play(id)`; a circle's `data.tune` is
  one of these, or absent / `IN_TURN` for all in turn. The player's songs (band/songbook.gd, `band.songs`): `list`, `find(id)`
  (ids from 100), `create()` ({} when no slot is free), `remove(id)`, `rename(song, text)`, `set_note(song, line, step, row, on)` ->
  why not or "", `set_scale`, `set_tempo`, `set_long`, `all()` (tunes and songs that can be played), `choose(wish, number)`.
  band/songwriter.gd makes a song into the notes of the arranger: `build(players, song, roll, empty)`, `plain(song, items)` as
  written, `cast(players, lines, empty)`. band/parts.gd is the only place that asks `tickets` what is owned; tests set
  `Parts.pretend = {part: n}`. `band.preview` loops a song in the workshop. `HUD.show_songbook(song_id = -1)` opens
  src/ui/band/songbook_page.gd as a dialog, so the game is paused.
- belts: `plan_route(def_id: String, from: Vector2i, to: Vector2i, level: int, from_dir = -1, to_dir = -1) -> Array` of
  `{def_id, cell: Vector2i, facing: int, level: int}` ready for World.place, empty when no route;
  `from_dir` is the direction goods enter the first cell in, `to_dir` the one they must leave the last in (-1 = any);
  works for def classes belt, pipe, track and cable (pipes and trains may forward to it);
  `port_connected(b: Building, port_index: int) -> bool`. pipes also has `sources_of(b) -> Array`: what the pipes
  leading to `b` are fed by.
- machines: `set_recipe(b, recipe_id)`, `recipes_for(b) -> Array` (unlocked ids it can run), `status(b)` the state for the
  card: `{text, kind: "good" | "bad" | "wait" | "choose", why, cause: Building or null, sheet, label}` ({} for what it does not
  run; a system may offer a `status` of its own for its buildings), `work_text(b)` what it really made in the last minute
  and what it could, `per_minute(b)`. Signal: `made(b, item, n)` when a cycle is finished.
  Also `used(b, item, n)` when a cycle takes its inputs and `dug(b, item, n)` for miners. `can_help(b)` and `help(b) -> bool`,
  one tap by the player: it runs faster for a while (production/help.gd, seconds left in `data.helped`). The tap with its
  burst and sound is `push(b)` in src/ui/help_bar.gd.
- stats: what was made and used over the last two minutes, not saved. `rates() -> {item: [made, used]}` per minute,
  `verdict(made, used)` (-1, 0, 1), `makers(item)` and `users(item)` (they walk all buildings: only on demand),
  `note_made(item, n)` and `note_used(item, n)` for whoever makes or uses goods outside a machine.
- storage: `totals()`, `grouped(totals)`, `trend(item)` (-1, 0, 1 over the last minute), `fullest(item)`, `fill(b)` (0..1),
  `trip(b)` (the crew reports every visit), `trips(id)` (visits in the last minute).
- tickets: what the crusher earns (`World.item_crushed(b, item)`) and what it buys, the parts of the songbook workshop in
  src/data/ticket_offers.gd. `count`, `total`, `value(item)`, `next_cost()`, `progress()`, `owned(id) -> int`, `offers()`,
  `can_buy(id) -> {ok, reason}`, `buy(id) -> bool`, `add(n)`. Signals: `changed`, `earned(n)`. The page is the sheet "tickets".
- power: `summary() -> Dictionary` `{gen: float, use: float, need: float, stored: float}`; `net_line(b)` what the network of a
  building makes and uses, in words; `unserved() -> Array` what uses power and has no generator on its network, plans
  included; `apart()` generators beside the largest network; `way_to(b) -> {from, box, path, to}` the next cable it needs
  (`box`.x >= 0: turn that piece of cable into a junction box first, with `Swap`); `lay(line) -> Array` places what
  `belts.plan_route("cable", from, to, 0)` gave. The coach's steps about power are in coach/cables.gd.
- progress: `available() -> Array` of milestone ids that can be shown now, `tier_open(tier: int) -> bool`. One milestone at a
  time is collected at the hub: `collecting` its id or "", `can_collect(id) -> {ok, reason}`, `collect(id) -> bool` starts it (one
  without a cost is reached at once, another one under way is stopped first), `stop_collecting()` gives back what came, `held_back() -> bool` whether its parts
  wait because building sites come first, in tier 0 the next one starts by itself,
  `delivered(id)` and `missing(id)` -> {item: n}. It is reached by itself when all is there. `can_buy(id) -> {ok, reason}` tells
  whether the hub and storage together cover it, `buy(id) -> bool` reaches it at once out of both: for tests and scenarios,
  `elevator_status() -> Dictionary` `{section: int, name: String, stage: "site" | "build" | "ship" | "done", wants: Dictionary, cabin: int, cabins: int}`
  (a shipment with `cabins` in its elevator row goes up in that many loads; `wants` is the current one),
  `orbit_status()` the small request beside it, `{item, n, left, sent}` or `{}`. The elevator's `b.wants` holds both; the
  tower is served first (progress/orbit.gd). What each instrument plays and says is in `src/data/instruments.gd`.
  Signals: `milestone_bought(id)`, `section_built(index)`, `shipment_sent(index)` (the last load), `cabin_sent(index, part, parts)`
  (the loads before it), `small_sent(item, n)`, `game_won()`.
- explore: `scannable() -> Array` (item ids), `scan(astronaut, item: String)`, `pings: Array` of
  `{cell: Vector2i, item: String, born: float}` for the HUD to point at.
- audio: `sfx(name: String)`, `play_phrase(section: int, part = 0, parts = 1)`, `play_own(item)` (an instrument alone) and
  `play_first(item, machine)` (four notes in the voice of an item, and the tower's answer when it is an instrument); both
  wait for music under way, `factory_music`.
  `play_session(notes, at = -0.15, paused_too = false) -> bool`, `stop_session()`, `session_waiting()` and `session_near` (0..1) are for the crew's band;
  the elevator's music always ends it.
- weather: `is_night()`, `is_storm()`, `daylight()`, `storm_strength()` (0..1), `solar_factor()`, `walk_factor()`,
  `sight_factor()`, `cold_at(cell)` (0..1), `time_text()`, `weather_text()`. All cheap. The schedule follows from the
  seed. Tests: `force_storm(after, length)`, `force_meteor(key)`.
  Signals: `storm_warned`, `storm_started`, `storm_ended`, `lightning`, `meteor_falling(cell, seconds)`,
  `meteor_fell(cell, item)`.
- events: `log(text, kind)` writes a line into the journal, `trigger(id)`, `card()`, `choose(i)`, `say_radio(who, text)`,
  `work_factor()` (how fast everyone works just now), `open_request(item, n, seconds, reward)`.
  An unanswered card takes the first possible choice, so the first choice must cost and spoil nothing.
  Signals: `event_started`, `event_resolved(id, choice)`, `logged(line)`.
- finds: `sites`, `site_at(cell)`, `investigate(site_id, astronaut) -> bool`, `options(site)`, `decide(site_id, option)`,
  `journal()`, `add_mood(reason, amount, days, who = "")`; `mood_boosts` is what the crew's mood reads.
  Signals: `site_spotted(site)`, `site_done(site)`.
- firsts: the first instrument and set of each kind. `items() -> Array` (every id that counts), `is_instrument(id)`,
  `day_of(id) -> int` (day it was first made, 0 = never, -1 = before the colony kept count), `made(id)`, `shipped(id)`.
  Signal: `first_made(id, b)`. An item counts by its shape or because a building of the category "instruments" makes it. Its
  show is the only one for a first: camera, banner, rings at the bench and the tower, `audio.play_first`.
- fx: looks only, never the simulation. `burst(cell, kind)`, `shake(strength, seconds)` (nobody else writes
  `view.shake`), `glide_to(cell, seconds)`, `busy()` (a show has the camera: hold back cards), `reduce_motion`,
  `save_battery` (draws every second frame; nobody else writes `RenderingServer.render_loop_enabled`).
- coach: `current()` the step on show, `explainer()` the open explanation. A step with `lift` asks to move `building` to
  `target_cell`. Machines the crew feeds are only suggested within reach of stores with their inputs (coach/facts.gd).

The hub is served like the elevator, sites come first: `work.to_spare(item)` is what may go to the hub, without what sites lack
and water and food for two days and the next newcomer. While those run short, their machines are served first as well.
Nothing is piled up for a milestone that is not started.

Crew hauling: until belts are connected, astronauts carry. They take outputs out of any miner or
machine whose out port has no belt (`belts.port_connected` is false) to storage, and bring inputs from
storage to any machine whose in port has no belt. They use the nearest store with room and leave stores on a belt alone
unless their filter names the item. `work.share(item)` is how much they pile up; `work.plenty()` lists what they leave
for that reason and `work.homeless()` what no store has room for; `work.store_for(item, from)` is where they would bring it.

Tests that hand out goods with `World.stock_add` need a store first: `tests/play/depot.gd` (`Depot.put()`), or
`Depot.give(item, n)` to put them into the hub.

How far they carry (crew/reach.gd): once a belt is unlocked, machines, miners and generators are fed from and emptied
into stores within 12 cells only. Sites, the hub, the elevator, food, water and what those are made of have no limit.
`crew.describe(b)` says so on the card, and `crew.collect_draw` draws the reach round the building whose card is open
(`reach.limited(b)`).

The hub, the elevator and sites get their last parts in a load of any size, and straight from a machine when no store
has them. A site somebody found no way to keeps nothing back (`work._cut_off`) until somebody gets there. With nothing in
canteens and stores people eat and drink what machines have ready (`work.tables()`); `crew.supply(item)` counts what
they can get at, by the same list.
