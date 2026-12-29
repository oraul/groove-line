extends Node
## Autoload "World": the whole state of the map and everything standing on it, plus the rules for
## placing, removing and colliding. Systems read and change the world only through this API.
##
## COLLISION MODEL
## Each cell has, on each of two levels (0 ground, 1 raised), a floor slot and an object slot.
##   "floor" pieces (foundations at level 0, platforms at level 1) fill the floor slot.
##   "low" pieces (belts, pipes, track, crates) and "tall" pieces (machines, walls) fill the object slot.
## Level 0 has a third slot under the ground for "buried" pieces (cables). One lies there at a time, so two cables never
## cross. Floors and the pieces in OVER_BURIED may lie above a buried piece, in whatever order they are placed; nothing
## else may. object_at() and walk() know nothing of what is buried: ask buried_at().
## Astronauts walk on free cells, hop over low pieces and are blocked by tall ones.
## Level 1 only exists where a platform is. A tall piece cannot stand under a platform.

signal building_added(b: Building)
## Emitted when a blueprint is finished or a building's visible state changes.
signal building_changed(b: Building)
signal building_removed(b: Building)
## Emitted by rotate(), before building_changed: the building now covers other cells and its ports face
## another way. Systems that remember where a building stands or what it joins look at it again.
signal building_moved(b: Building)
## Cells newly uncovered.
signal revealed(cells: Array)
## kind: "crew" | "stock" | "line" | "power" | "info" | "good". The HUD shows these in the alert strip.
signal alert(kind: String, text: String, cell: Vector2i)
signal unlocks_changed()
## A crusher destroyed one item.
signal item_crushed(b: Building, item: String)
signal world_reset()
## Emitted after a saved game has been read in, once every system has had load_state.
signal world_loaded()

const OldSaves := preload("res://src/data/old_saves.gd")
const W := 300
const H := 300
enum T { GROUND, ROUGH, ROCK, CLIFF, PIT }
## What stands in the way of an astronaut on a cell.
enum Walk { FREE, SLOW, HOP, BLOCKED }
## Whatever holds colony stock. Only "storage" takes new goods: a hub holds what the colony landed with, and a
## "pile" is what lay on the ground when nothing had room.
const STORAGE_CLASSES := ["hub", "storage", "pile"]
## The definition of a pile of loose goods. The game places these itself, see drop_loose().
const PILE := "loose_pile"
const PILE_REACH := 3
## Items a filter can name, unless the definition says how many kinds fit (params.kinds).
const FILTER_MOST := 4
const NOWHERE := Vector2i(-1, -1)
## Classes that may lie on the ground above a buried piece.
const OVER_BURIED := ["belt", "splitter", "merger", "smart_splitter", "belt_bridge", "underground", "belt_lift", "pipe", "valve", "track", "pile"]
## Ticks between two alerts about goods on the ground.
const PILE_SAID_EVERY := 600

var seed_value: int = 1
var tick: int = 0
var terrain := PackedByteArray()
var biome := PackedByteArray()
## 1 where the shadow has been lifted.
var seen := PackedByteArray()
var _floor: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
var _obj: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
var _buried := PackedInt32Array()
## Vector2i -> { item: String, quality: int (0 poor, 1 normal, 2 rich), found: bool, quality_known: bool }
var deposits: Dictionary = {}
## Vector2i -> { sprite: String, facing: int, tint: Color } for rocks, cliffs and craters drawn on the ground.
## Not saved: the map generator works it out again from terrain and biome after loading.
var decor: Dictionary = {}
var buildings: Dictionary = {}
## Finished hubs, storage buildings and piles. Look the list up with _storages(): it is made again when stale.
var _stores: Array = []
var _stores_stale: bool = true
var _pile_said: int = -PILE_SAID_EVERY
var _next_id: int = 1
var unlocked_buildings: Dictionary = {}
var unlocked_recipes: Dictionary = {}
var milestones_done: Dictionary = {}
## Free-form switches set by milestones and systems, e.g. "scanner".
var flags: Dictionary = {}
## Where the colony started; the camera opens here.
var start_cell := Vector2i(W / 2, H / 2)


func _ready() -> void:
	reset(1)


## Clears everything to flat, unexplored ground. Map generation fills it in afterwards.
func reset(new_seed: int) -> void:
	seed_value = new_seed
	tick = 0
	var n := W * H
	terrain.resize(n); terrain.fill(T.GROUND)
	biome.resize(n); biome.fill(0)
	seen.resize(n); seen.fill(0)
	for l in 2:
		_floor[l].resize(n); _floor[l].fill(0)
		_obj[l].resize(n); _obj[l].fill(0)
	_buried.resize(n); _buried.fill(0)
	deposits.clear()
	decor.clear()
	buildings.clear()
	_stores_stale = true
	_pile_said = -PILE_SAID_EVERY
	_next_id = 1
	unlocked_buildings.clear()
	unlocked_recipes.clear()
	milestones_done.clear()
	flags.clear()
	start_cell = Vector2i(W / 2, H / 2)
	world_reset.emit()


# ---------------------------------------------------------------- cells

func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < W and c.y < H


func idx(c: Vector2i) -> int:
	return c.y * W + c.x


func terrain_at(c: Vector2i) -> int:
	return terrain[idx(c)] if in_bounds(c) else T.CLIFF


func biome_at(c: Vector2i) -> int:
	return biome[idx(c)] if in_bounds(c) else 0


func is_seen(c: Vector2i) -> bool:
	return in_bounds(c) and seen[idx(c)] == 1


## The object (low or tall piece) on a cell, or null.
func object_at(c: Vector2i, level: int = 0) -> Building:
	if not in_bounds(c):
		return null
	return buildings.get(_obj[level][idx(c)])


## The floor piece (foundation or platform) on a cell, or null.
func floor_at(c: Vector2i, level: int = 0) -> Building:
	if not in_bounds(c):
		return null
	return buildings.get(_floor[level][idx(c)])


## The buried piece (a cable) under a cell, or null.
func buried_at(c: Vector2i) -> Building:
	if not in_bounds(c):
		return null
	return buildings.get(_buried[idx(c)])


## Whether pieces of a definition may lie on the ground above something buried.
func goes_over(def: Dictionary) -> bool:
	return def["height"] == "floor" or OVER_BURIED.has(def.get("class", ""))


## True where the raised level exists.
func has_level(c: Vector2i, level: int) -> bool:
	return level == 0 or floor_at(c, 1) != null


## Uncovers a disc of cells. Returns how many were new.
func reveal(centre: Vector2i, radius: float) -> int:
	var r := int(ceil(radius))
	var fresh: Array = []
	for y in range(centre.y - r, centre.y + r + 1):
		for x in range(centre.x - r, centre.x + r + 1):
			var c := Vector2i(x, y)
			if in_bounds(c) and seen[idx(c)] == 0 and Vector2(c - centre).length() <= radius + 0.3:
				seen[idx(c)] = 1
				fresh.append(c)
	if not fresh.is_empty():
		revealed.emit(fresh)
	return fresh.size()


## How an astronaut can cross a cell. Blueprints do not block.
func walk(c: Vector2i, level: int = 0) -> int:
	if not in_bounds(c):
		return Walk.BLOCKED
	if level == 1:
		if floor_at(c, 1) == null:
			return Walk.BLOCKED
	else:
		var t := terrain[idx(c)]
		if t == T.ROCK or t == T.CLIFF:
			return Walk.BLOCKED
		if t == T.PIT and floor_at(c, 0) == null:
			return Walk.BLOCKED
	var b := object_at(c, level)
	if b != null and b.built:
		if b.def["height"] == "tall":
			return Walk.BLOCKED
		return Walk.HOP
	if level == 0 and terrain[idx(c)] == T.ROUGH and floor_at(c, 0) == null:
		return Walk.SLOW
	return Walk.FREE


# ---------------------------------------------------------------- placing

## Checks a placement. Returns { ok: bool, reason: String }. `reason` is a short sentence for the player.
func can_place(def_id: String, origin: Vector2i, facing: int = 0, level: int = 0) -> Dictionary:
	var def: Dictionary = Defs.buildings.get(def_id, {})
	if def.is_empty():
		return {"ok": false, "reason": "Unknown building."}
	var is_floor: bool = def["height"] == "floor"
	var is_tall: bool = def["height"] == "tall"
	var is_buried: bool = def["height"] == "buried"
	if is_buried and level != 0:
		return {"ok": false, "reason": "This runs in the ground only."}
	var on_deposit := false
	for c in Iso.cells(origin, def["size"], facing):
		if not in_bounds(c):
			return {"ok": false, "reason": "Outside the map."}
		if seen[idx(c)] == 0:
			return {"ok": false, "reason": "Unexplored. Send an astronaut there first."}
		var t := terrain[idx(c)]
		if level == 0:
			if t == T.ROCK or (t == T.CLIFF and def.get("class", "") != "stairs"):
				return {"ok": false, "reason": "Rock in the way."}
			if is_buried:
				if _buried[idx(c)] != 0:
					return {"ok": false, "reason": "Cables cannot cross each other."}
				var above := object_at(c)
				if above != null and not goes_over(above.def):
					return {"ok": false, "reason": "The %s is in the way." % String(above.def["name"]).to_lower()}
				continue
			if _buried[idx(c)] != 0 and not goes_over(def):
				return {"ok": false, "reason": "A cable runs here. Take it out first."}
			if is_floor:
				if _floor[0][idx(c)] != 0 or (_obj[0][idx(c)] != 0 and not _on_pile(c)):
					return {"ok": false, "reason": "Something is already here."}
			else:
				if _obj[0][idx(c)] != 0 and not _on_pile(c):
					return {"ok": false, "reason": "Something is already here."}
				if (t == T.ROUGH or t == T.PIT) and _floor[0][idx(c)] == 0 and not def.get("on_rough", false):
					return {"ok": false, "reason": "Rough ground. Lay a foundation first."}
				if is_tall and _floor[1][idx(c)] != 0:
					return {"ok": false, "reason": "Too tall to fit under the platform."}
		else:
			if is_floor:
				if _floor[1][idx(c)] != 0:
					return {"ok": false, "reason": "Something is already here."}
				var below := object_at(c, 0)
				if below != null and below.def["height"] == "tall":
					return {"ok": false, "reason": "A tall building is underneath."}
			else:
				if _floor[1][idx(c)] == 0:
					return {"ok": false, "reason": "Needs a platform underneath."}
				if _obj[1][idx(c)] != 0:
					return {"ok": false, "reason": "Something is already here."}
		if def.has("needs_deposit"):
			var d: Dictionary = deposits.get(c, {})
			if not d.is_empty() and d.get("found", false) and def["needs_deposit"].has(d["item"]):
				on_deposit = true
	if def.has("needs_deposit") and not on_deposit:
		return {"ok": false, "reason": "Must stand on a deposit you have found."}
	if is_tall and _covers_door(origin, Iso.footprint(def["size"], facing), level):
		return {"ok": false, "reason": "That would block a door."}
	return {"ok": true, "reason": ""}


## Loose goods do not stop anybody from building: place() pushes them aside.
func _on_pile(c: Vector2i) -> bool:
	var b := object_at(c)
	return b != null and b.def_id == PILE


## Whether a footprint would lie on the cell in front of somebody's door.
func _covers_door(origin: Vector2i, f: Vector2i, level: int) -> bool:
	for x in f.x:
		if _door_from(origin + Vector2i(x, 0), 3, level) or _door_from(origin + Vector2i(x, f.y - 1), 1, level):
			return true
	for y in f.y:
		if _door_from(origin + Vector2i(0, y), 2, level) or _door_from(origin + Vector2i(f.x - 1, y), 0, level):
			return true
	return false


## Whether the building next to `c` in direction `d` has its door towards `c`.
func _door_from(c: Vector2i, d: int, level: int) -> bool:
	var b := object_at(c + Iso.DIRS[d], level)
	if b == null:
		return false
	var door := b.door()
	return not door.is_empty() and door["to"] == c


## Whether a cell is in front of a door. Belts and floors may lie there, but nobody should stop on it for long.
func at_door(c: Vector2i, level: int = 0) -> bool:
	for d in 4:
		if _door_from(c, d, level):
			return true
	return false


## Places a building. With instant = false it starts as a blueprint the crew must supply and assemble.
## Returns the Building, or null when can_place fails.
func place(def_id: String, origin: Vector2i, facing: int = 0, level: int = 0, instant: bool = false) -> Building:
	if not can_place(def_id, origin, facing, level)["ok"]:
		return null
	var aside := {}
	if level == 0 and Defs.buildings[def_id]["height"] != "buried":
		for c in Iso.cells(origin, Defs.buildings[def_id]["size"], facing):
			if _on_pile(c):
				var pile := object_at(c)
				for k in pile.inv:
					aside[k] = int(aside.get(k, 0)) + int(pile.inv[k])
				remove(pile, false)
	var b := Building.new()
	b.id = _next_id
	_next_id += 1
	b.def_id = def_id
	b.def = Defs.buildings[def_id]
	b.cell = origin
	b.facing = facing & 3
	b.level = level
	b.wants = b.def["cost"].duplicate()
	buildings[b.id] = b
	_stamp(b, b.id)
	building_added.emit(b)
	if instant or (b.wants.is_empty() and b.def.get("build_time", 3.0) <= 0.0):
		finish(b)
	for k in aside:
		drop_loose(k, aside[k], origin)
	return b


## Turns a blueprint into a working building.
func finish(b: Building) -> void:
	if b.built:
		return
	b.built = true
	_stores_stale = true
	b.progress = 1.0
	b.wants = {}
	b.delivered = {}
	building_changed.emit(b)


## Asks the crew to dismantle a building. Blueprints vanish at once and return what was delivered.
func mark_remove(b: Building) -> void:
	if not b.built:
		remove(b, true)
		return
	b.remove_marked = true
	building_changed.emit(b)


## Whether a building may be removed: a floor cannot go while something stands on it.
func can_remove(b: Building) -> Dictionary:
	if b.def["height"] == "floor":
		for c in b.cells():
			if _obj[b.level][idx(c)] != 0:
				return {"ok": false, "reason": "Something stands on it."}
	return {"ok": true, "reason": ""}


## Removes a building at once. With refund = true its cost (or what was delivered, for a blueprint),
## its contents and the parts a machine is working on go to colony storage. Nothing solid is lost: see refund().
func remove(b: Building, give_back: bool = true) -> void:
	if not buildings.has(b.id):
		return
	_stamp(b, 0)
	buildings.erase(b.id)
	_stores_stale = true
	var back := {}
	if give_back:
		back = b.def["cost"].duplicate() if b.built else b.delivered.duplicate()
		var held: Array = [b.inv, b.inbuf, b.outbuf]
		if b.data.get("busy", false) and Defs.recipes.has(b.recipe):
			held.append(Defs.recipes[b.recipe]["in"])
		for buf in held:
			for k in buf:
				back[k] = int(back.get(k, 0)) + int(buf[k])
	# Everybody forgets the building before its goods look for a place.
	building_removed.emit(b)
	for k in back:
		refund(k, int(back[k]), b.cell)


## Whether a building can be turned a quarter turn where it stands. Returns { ok: bool, reason: String }.
func can_rotate(b: Building) -> Dictionary:
	if not b.def.get("rotatable", true):
		return {"ok": false, "reason": "This one cannot be turned."}
	var s := b.size()
	if s.x == s.y:
		return {"ok": true, "reason": ""}
	if b.def["height"] == "floor" and not can_remove(b)["ok"]:
		return {"ok": false, "reason": "Something stands on it."}
	# The turned footprint keeps the same minimum corner, so four turns lead back to the start.
	_stamp(b, 0)
	var r := can_place(b.def_id, b.cell, (b.facing + 1) & 3, b.level)
	_stamp(b, b.id)
	return r if r["ok"] else {"ok": false, "reason": "No room to turn. " + r["reason"]}


## Turns a building or blueprint a quarter turn in place. It keeps its id, contents, recipe and data.
## Returns false when can_rotate() says no. Belts and pipes around it stay where they are.
func rotate(b: Building) -> bool:
	if not buildings.has(b.id) or not can_rotate(b)["ok"]:
		return false
	_stamp(b, 0)
	b.facing = (b.facing + 1) & 3
	_stamp(b, b.id)
	building_moved.emit(b)
	building_changed.emit(b)
	return true


func _stamp(b: Building, value: int) -> void:
	if b.def["height"] == "buried":
		for c in b.cells():
			_buried[idx(c)] = value
		return
	var layer: PackedInt32Array = _floor[b.level] if b.def["height"] == "floor" else _obj[b.level]
	for c in b.cells():
		layer[idx(c)] = value


# ---------------------------------------------------------------- items in and out of buildings

## What the crew eats and drinks: no choice on a store keeps it from them, and no crusher takes it.
const NEEDS := ["drinking_water", "ration", "meal"]


## Whether a building would take one `item` right now (from a belt, a pipe or an astronaut).
func accepts(b: Building, item: String) -> bool:
	if int(b.wants.get(item, 0)) > 0:
		return true
	if not b.built:
		return false
	var c := b.cls()
	if c == "tank":
		# One fluid at a time.
		if not is_fluid(item) or b.count(b.inv) >= int(b.def.get("capacity", 0)):
			return false
		for k in b.inv:
			if k != item and int(b.inv[k]) > 0:
				return false
		return true
	if crushes(b) and NEEDS.has(item):
		# Nobody grinds up what the crew lives on.
		return false
	if STORAGE_CLASSES.has(c):
		return room_in(b, item) > 0
	if b.def.get("params", {}).get("stores", false):
		var filter: Array = b.def.get("params", {}).get("accept", [])
		if not filter.is_empty() and not filter.has(item):
			return false
		return b.count(b.inv) < int(b.def.get("capacity", 0))
	if Defs.recipes.has(b.recipe):
		var need: Dictionary = Defs.recipes[b.recipe]["in"]
		if need.has(item):
			return int(b.inbuf.get(item, 0)) < maxi(int(need[item]) * 3, int(b.def.get("capacity", 0)))
	return false


## How many more of an item a storage building would take. 0 for a hub, a pile, a storage that is being emptied
## or taken down, and for goods its filter leaves out.
func room_in(b: Building, item: String) -> int:
	if not b.built or b.cls() != "storage" or b.remove_marked or b.data.get("clearing", false):
		return 0
	var params: Dictionary = b.def["params"]
	var only := filter_of(b)
	if not only.is_empty() and not only.has(item):
		return 0
	var cap := int(b.def.get("capacity", 0))
	if params.get("each", false):
		return maxi(0, cap - int(b.inv.get(item, 0)))
	if params.has("kinds") and int(b.inv.get(item, 0)) <= 0 and b.inv.size() >= int(params["kinds"]):
		return 0
	return maxi(0, cap - b.count(b.inv))


## The only items a storage takes: what the player chose, else what its definition allows. Empty = anything.
func filter_of(b: Building) -> Array:
	var chosen: Array = b.data.get("filter", [])
	return chosen if not chosen.is_empty() else b.def["params"].get("accept", [])


## How many items a storage's filter can name.
func filter_size(b: Building) -> int:
	return int(b.def["params"].get("kinds", FILTER_MOST))


## Chooses what a storage takes; an empty list lets anything in again. What lies in it already stays.
func set_filter(b: Building, items: Array) -> void:
	var allowed: Array = b.def["params"].get("accept", [])
	var list := items.filter(func(i: String) -> bool: return allowed.is_empty() or allowed.has(i)).slice(0, filter_size(b))
	if list.is_empty():
		b.data.erase("filter")
	else:
		b.data["filter"] = list
	building_changed.emit(b)


## Whether a finished belt leads into or out of a building.
func on_belt(b: Building) -> bool:
	var belts := Sim.sys("belts")
	if belts == null or not belts.has_method("port_connected"):
		return false
	var list: Array = b.def["ports"]
	for i in list.size():
		if list[i]["kind"] == "belt" and belts.port_connected(b, i):
			return true
	return false


## Gives items to a building. Returns how many it took.
func insert(b: Building, item: String, n: int = 1) -> int:
	var took := 0
	while took < n and accepts(b, item):
		if int(b.wants.get(item, 0)) > 0:
			b.wants[item] = int(b.wants[item]) - 1
			if int(b.wants[item]) <= 0:
				b.wants.erase(item)
			# What the hub asked for a milestone is not stock: it is kept apart from the landing supplies.
			if b.built and b.cls() != "hub":
				b.inv[item] = int(b.inv.get(item, 0)) + 1
			else:
				b.delivered[item] = int(b.delivered.get(item, 0)) + 1
		elif Defs.recipes.has(b.recipe) and Defs.recipes[b.recipe]["in"].has(item) and not STORAGE_CLASSES.has(b.cls()):
			b.inbuf[item] = int(b.inbuf.get(item, 0)) + 1
		elif crushes(b):
			b.data["crushed"] = int(b.data.get("crushed", 0)) + 1
			b.data["crush_at"] = tick
			item_crushed.emit(b, item)
		else:
			b.inv[item] = int(b.inv.get(item, 0)) + 1
		took += 1
	return took


func is_fluid(item: String) -> bool:
	return Defs.items.get(item, {}).get("fluid", false)


## The item a building offers at its outputs right now, or "". A machine can hold a solid and a fluid at
## once: kind "belt" asks for a solid only and "pipe" for a fluid only, "" for whatever comes first.
func output_item(b: Building, kind: String = "") -> String:
	if not b.built:
		return ""
	for k in b.outbuf:
		if int(b.outbuf[k]) > 0 and (kind == "" or is_fluid(k) == (kind == "pipe")):
			return k
	var c := b.cls()
	if STORAGE_CLASSES.has(c) or c == "tank":
		# What the player did not choose for a store stays off the belts; the crew carries it away.
		var only: Array = b.data.get("filter", [])
		for k in b.inv:
			if int(b.inv[k]) > 0 and (kind == "" or is_fluid(k) == (kind == "pipe")) and (only.is_empty() or only.has(k)):
				return k
	return ""


## The goods in a store that the player's choice of items leaves out. They lie there from before the choice.
func strays(b: Building) -> Array:
	var only: Array = b.data.get("filter", [])
	if only.is_empty() or b.cls() != "storage":
		return []
	return b.inv.keys().filter(func(k: String) -> bool: return not only.has(k) and int(b.inv[k]) > 0)


## Who uses a store: crew and belts, or belts only. `data.belts_only` is missing until somebody has chosen; the first
## time belts run into the store and out of it, it becomes true by itself (see systems/storage.gd). Belts use either kind.
func belts_only(b: Building) -> bool:
	return b.data.get("belts_only", false)


## Chooses who uses a store. `by_itself`: not the player's choice, kept in `data.by_itself` for the card.
func set_belts_only(b: Building, on: bool, by_itself: bool = false) -> void:
	b.data["belts_only"] = on
	b.data.erase("by_itself")
	if by_itself:
		b.data["by_itself"] = true
	building_changed.emit(b)


## Whether the crew brings an item to a store by hand when it has room ("" = goods in general). Never to a crusher, and
## to a store on a belt only what the player chose for it, or whatever lies about would end up on the belt. With belts
## only they still put food and water away there.
func brings_to(b: Building, item: String = "") -> bool:
	if crushes(b) or (belts_only(b) and not NEEDS.has(item)):
		return false
	return not b.data.get("filter", []).is_empty() or not on_belt(b)


## Whether the crew takes an item out of a store by hand for whatever it likes ("" = goods in general). From a store
## for belts only it takes food and water, what the player's choice of items leaves out, and everything once the store
## is to be emptied. What a building site, the hub or the tower waits for may be taken from any store: ask nobody then.
func hauled(b: Building, item: String = "") -> bool:
	return not belts_only(b) or b.data.get("clearing", false) or NEEDS.has(item) or (item != "" and strays(b).has(item))


## A crusher: a store that destroys what a belt brings. Nothing is ever in it, and nobody brings anything by hand.
## `data.crushed` counts what went in.
func crushes(b: Building) -> bool:
	return b.def["params"].get("crush", false)


## Takes up to n of an item out of a building's output buffer or store. Returns how many came out.
func take(b: Building, item: String, n: int = 1) -> int:
	var buf: Dictionary = b.outbuf if int(b.outbuf.get(item, 0)) > 0 else b.inv
	var got := mini(n, int(buf.get(item, 0)))
	if got > 0:
		buf[item] = int(buf[item]) - got
		if int(buf[item]) <= 0:
			buf.erase(item)
		if b.def_id == PILE and b.inv.is_empty():
			remove(b, false)
	return got


# ---------------------------------------------------------------- colony stock

func _storages() -> Array:
	if _stores_stale:
		_stores_stale = false
		_stores = []
		for id in buildings:
			var b: Building = buildings[id]
			if b.built and STORAGE_CLASSES.has(b.cls()):
				_stores.append(b)
	return _stores


## How many of an item the colony holds: in storage, left of the landing supplies in the hub, and on the ground. All of
## it can go to building sites, to the hub and to the tower, so this is what a cost is compared with.
func stock(item: String) -> int:
	var n := 0
	for b in _storages():
		n += int(b.inv.get(item, 0))
	return n


## What the crew may fetch of an item for machines and for themselves: stock without what lies in stores for belts only.
func stock_free(item: String) -> int:
	var n := 0
	for b in _storages():
		if hauled(b, item):
			n += int(b.inv.get(item, 0))
	return n


func has_stock(cost: Dictionary) -> bool:
	for k in cost:
		if stock(k) < int(cost[k]):
			return false
	return true


## Removes items from storage at once, for what the player pays or hands over: a swap, a choice in an event, a train, a
## gift. It may come out of any store, those for belts only last. What the crew does by itself goes through
## crew/work.gd and leaves these alone. Returns false and takes nothing if there are too few.
func stock_take(cost: Dictionary) -> bool:
	if not has_stock(cost):
		return false
	for k in cost:
		var left := int(cost[k])
		for free in [true, false]:
			for b in _storages().duplicate():
				if left > 0 and hauled(b, k) == free:
					left -= take(b, k, left)
	return true


## Puts items into storage, the nearest to `near` first when it is given. Storage that belts use comes last, so
## nothing strange ends up on them, and storage for belts only is left out. Returns how many did not fit.
func stock_add(item: String, n: int, near: Vector2i = NOWHERE) -> int:
	var left := n
	var places: Array = _storages().filter(func(b: Building) -> bool: return room_in(b, item) > 0 and not belts_only(b) and not crushes(b))
	if places.size() > 1:
		var rank := {}
		for b in places:
			rank[b] = (1e9 if on_belt(b) else 0.0) + (b.centre().distance_to(Vector2(near)) if near != NOWHERE else float(b.id) * 0.001)
		places.sort_custom(func(x: Building, y: Building) -> bool: return rank[x] < rank[y])
	for b in places:
		left -= insert(b, item, left)
		if left <= 0:
			break
	return left


## Gives solid items back to the colony. What finds no room in storage lies on the ground at `at` (beside the
## hub when not given) until the crew can put it away. Fluids are gone.
func refund(item: String, n: int, at: Vector2i = NOWHERE) -> void:
	if n <= 0 or is_fluid(item):
		return
	if at == NOWHERE:
		at = start_cell
	drop_loose(item, stock_add(item, n, at), at)


## Lays goods on the ground: on a pile close by, else on a new one on the nearest free cell.
func drop_loose(item: String, n: int, at: Vector2i) -> void:
	if n <= 0 or is_fluid(item):
		return
	var pile: Building = null
	var far := 1 << 30
	for b in _storages():
		if b.def_id == PILE:
			var d := maxi(absi(b.cell.x - at.x), absi(b.cell.y - at.y))
			if d < far:
				far = d; pile = b
	if pile == null or far > PILE_REACH:
		var fresh := _new_pile(at)
		if fresh != null:
			pile = fresh
	if pile == null:
		# Not one free cell anywhere near: rather too much in some store than lost.
		if _storages().is_empty():
			return
		pile = _storages()[0]
	pile.inv[item] = int(pile.inv.get(item, 0)) + n
	if tick - _pile_said >= PILE_SAID_EVERY or tick < _pile_said:
		_pile_said = tick
		say("stock", "No room in storage. Goods are lying on the ground.", pile.cell)


func _new_pile(at: Vector2i) -> Building:
	if not Defs.buildings.has(PILE):
		return null
	for r in 16:
		var best := NOWHERE
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var c := at + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == r and (best == NOWHERE or (c - at).length_squared() < (best - at).length_squared()) \
						and object_at(c) == null and can_place(PILE, c)["ok"] and not at_door(c):
					best = c
		if best != NOWHERE:
			return place(PILE, best, 0, 0, true)
	return null


## Nearest built storage holding at least one of `item`, or null.
func nearest_storage_with(item: String, from: Vector2i) -> Building:
	var best: Building = null
	var best_d := 1e12
	for b in _storages():
		if int(b.inv.get(item, 0)) > 0:
			var d := Vector2(b.cell - from).length_squared()
			if d < best_d:
				best_d = d; best = b
	return best


## Nearest built storage that would accept `item`, or null.
func nearest_storage_for(item: String, from: Vector2i) -> Building:
	var best: Building = null
	var best_d := 1e12
	for b in _storages():
		if accepts(b, item):
			var d := Vector2(b.cell - from).length_squared()
			if d < best_d:
				best_d = d; best = b
	return best


## All buildings of a class. Pass built_only = false to include blueprints.
func of_class(c: String, built_only: bool = true) -> Array:
	var out: Array = []
	for id in buildings:
		var b: Building = buildings[id]
		if b.cls() == c and (b.built or not built_only):
			out.append(b)
	return out


# ---------------------------------------------------------------- unlocks

func is_unlocked(def_id: String) -> bool:
	return unlocked_buildings.has(def_id)


func unlock_building(def_id: String) -> void:
	unlocked_buildings[def_id] = true
	unlocks_changed.emit()


func unlock_recipe(recipe_id: String) -> void:
	unlocked_recipes[recipe_id] = true
	unlocks_changed.emit()


func say(kind: String, text: String, cell: Vector2i = Vector2i(-1, -1)) -> void:
	alert.emit(kind, text, cell)


# ---------------------------------------------------------------- saving

## Vector2i <-> "x,y" for JSON keys and values.
static func pack(c: Vector2i) -> String:
	return "%d,%d" % [c.x, c.y]


static func unpack(s: String) -> Vector2i:
	var p := s.split(",")
	return Vector2i(int(p[0]), int(p[1]))


func save_dict() -> Dictionary:
	# Deposits as item -> list of cell index * 16 + quality * 4 + quality_known * 2 + found.
	var deps := {}
	for c in deposits:
		var dep: Dictionary = deposits[c]
		if not deps.has(dep["item"]):
			deps[dep["item"]] = []
		deps[dep["item"]].append(idx(c) * 16 + int(dep["quality"]) * 4 + (2 if dep.get("quality_known", false) else 0) + (1 if dep.get("found", false) else 0))
	var bs: Array = []
	for id in buildings:
		var b: Building = buildings[id]
		bs.append({"id": b.id, "def": b.def_id, "cell": pack(b.cell), "facing": b.facing, "level": b.level, "built": b.built,
			"progress": b.progress, "rm": b.remove_marked, "wants": b.wants, "delivered": b.delivered, "inv": b.inv,
			"inbuf": b.inbuf, "outbuf": b.outbuf, "recipe": b.recipe, "data": b.data})
	var systems := {}
	for s in Sim.systems:
		if s["obj"].has_method("save_state"):
			systems[s["name"]] = s["obj"].save_state()
	return {"v": 2, "seed": seed_value, "tick": tick, "time": Sim.time, "start": pack(start_cell),
		"terrain": Marshalls.raw_to_base64(terrain.compress(FileAccess.COMPRESSION_DEFLATE)),
		"biome": Marshalls.raw_to_base64(biome.compress(FileAccess.COMPRESSION_DEFLATE)),
		"seen": Marshalls.raw_to_base64(seen.compress(FileAccess.COMPRESSION_DEFLATE)),
		"deposits": deps, "buildings": bs, "next_id": _next_id,
		"ub": unlocked_buildings.keys(), "ur": unlocked_recipes.keys(), "md": milestones_done.keys(), "flags": flags,
		"systems": systems}


func load_dict(d: Dictionary) -> bool:
	if int(d.get("v", 0)) != 2:
		return false
	d = OldSaves.upgrade(d)
	reset(int(d["seed"]))
	tick = int(d["tick"])
	Sim.time = float(d.get("time", 0.0))
	start_cell = unpack(d["start"])
	var n := W * H
	terrain = Marshalls.base64_to_raw(d["terrain"]).decompress(n, FileAccess.COMPRESSION_DEFLATE)
	biome = Marshalls.base64_to_raw(d["biome"]).decompress(n, FileAccess.COMPRESSION_DEFLATE)
	seen = Marshalls.base64_to_raw(d["seen"]).decompress(n, FileAccess.COMPRESSION_DEFLATE)
	for k in d["deposits"]:
		for v in d["deposits"][k]:
			var code := int(v)
			var i := code >> 4
			deposits[Vector2i(i % W, i / W)] = {"item": k, "quality": (code >> 2) & 3, "found": (code & 1) == 1, "quality_known": (code & 2) == 2}
	for e in d["buildings"]:
		if not Defs.buildings.has(e["def"]):
			continue
		var b := Building.new()
		b.id = int(e["id"]); b.def_id = e["def"]; b.def = Defs.buildings[b.def_id]
		b.cell = unpack(e["cell"]); b.facing = int(e["facing"]); b.level = int(e["level"])
		b.built = e["built"]; b.progress = float(e["progress"]); b.remove_marked = e.get("rm", false)
		b.wants = _ints(e["wants"]); b.delivered = _ints(e["delivered"]); b.inv = _ints(e["inv"])
		b.inbuf = _ints(e["inbuf"]); b.outbuf = _ints(e["outbuf"]); b.recipe = e["recipe"]; b.data = e["data"]
		buildings[b.id] = b
		_stamp(b, b.id)
	_next_id = int(d["next_id"])
	for k in d["ub"]: unlocked_buildings[k] = true
	for k in d["ur"]: unlocked_recipes[k] = true
	for k in d["md"]:
		milestones_done[k] = true
		# A piece added to a milestone later is there for colonies that passed it long ago.
		for id in Defs.milestones.get(k, {}).get("buildings", []):
			unlocked_buildings[id] = true
	flags = d.get("flags", {})
	var systems: Dictionary = d.get("systems", {})
	for s in Sim.systems:
		if s["obj"].has_method("load_state") and systems.has(s["name"]):
			s["obj"].load_state(systems[s["name"]])
	unlocks_changed.emit()
	world_loaded.emit()
	return true


## JSON turns every number into a float; item counts must be ints again.
func _ints(src: Dictionary) -> Dictionary:
	var out := {}
	for k in src:
		out[k] = int(src[k])
	return out
