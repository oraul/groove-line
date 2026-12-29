extends RefCounted
## Moves a building to another place: the same direction, recipe, filter, settings and contents, at no cost. It is
## taken out and placed again through World, so every system sees one piece leave and another arrive. Its goods are
## carried across by hand and never pass through storage. The moved building has a new id.
## A store, a tank or a canteen that holds something only goes as far as the crew carries by hand, or a whole warehouse
## would jump across the map; the few pieces in a machine always go with it.

const Reach := preload("res://src/systems/crew/reach.gd")
const HOLDS := ["storage", "tank", "canteen"]
## Lines are laid as routes, one piece of them is not worth moving.
const LINES := ["belt", "pipe", "track", "cable"]
## The colony stands around these; loose goods are cleared by the crew.
const FIXED := ["hub", "elevator", "pile"]
const CONTENTS := ["data", "inv", "inbuf", "outbuf", "wants", "delivered"]


## Whether the card offers Move.
static func offers(b: Building) -> bool:
	return not b.remove_marked and not LINES.has(b.cls()) and not FIXED.has(b.cls())


## Whether the card offers Copy: only for what could also be picked in Build.
static func offers_copy(b: Building) -> bool:
	return offers(b) and World.is_unlocked(b.def_id) and not b.def.get("retired", false)


## Whether a building can be picked up now. Returns {ok, reason}.
static func can_lift(b: Building) -> Dictionary:
	if not offers(b) or World.buildings.get(b.id) != b:
		return {"ok": false, "reason": "This one cannot be moved."}
	var band := Sim.sys("band")
	if band != null and band.sessions.on() and band.sessions.now["b"] == b:
		return {"ok": false, "reason": "They are playing here. Wait for the last tune."}
	return World.can_remove(b)


## " It will need a new cable." for a building that has one, else "".
static func cable_note(b: Building) -> String:
	var power := Sim.sys("power")
	return " It will need a new cable." if power != null and power.has_method("has_cable") and World.flags.get("power_grid", false) and power.has_cable(b) else ""


## Whether a building fits somewhere else. The place it leaves counts as free. Returns {ok, reason}.
static func check(b: Building, cell: Vector2i, facing: int, level: int) -> Dictionary:
	var lift := can_lift(b)
	if not lift["ok"]:
		return lift
	if HOLDS.has(b.cls()) and b.count(b.inv) > 0 and Iso.centre(cell, b.size(), facing).distance_to(b.centre()) > Reach.CELLS:
		return _no("Empty it first to move it this far.")
	var r := World.can_place(b.def_id, cell, facing, level)
	if r["ok"] or level != b.level or not _touches(b, cell, facing):
		return r
	return _check_without(b, cell, facing, level)


## Whether the new place overlaps the old one or the cell in front of its own door.
static func _touches(b: Building, cell: Vector2i, facing: int) -> bool:
	var old := b.cells()
	var door := b.door()
	return Iso.cells(cell, b.size(), facing).any(func(c: Vector2i) -> bool:
		return old.has(c) or (not door.is_empty() and door["to"] == c))


## The rules of World.can_place() as if `b` were not there. World.place() has the last word, see apply().
static func _check_without(b: Building, cell: Vector2i, facing: int, level: int) -> Dictionary:
	var def := b.def
	var is_floor: bool = def["height"] == "floor"
	var is_tall: bool = def["height"] == "tall"
	var needs: Array = def.get("needs_deposit", [])
	var on_deposit := false
	for c in Iso.cells(cell, b.size(), facing):
		if not World.in_bounds(c):
			return _no("Outside the map.")
		if not World.is_seen(c):
			return _no("Unexplored. Send an astronaut there first.")
		var here := World.floor_at(c, level) if is_floor else World.object_at(c, level)
		if here != null and here != b and here.def_id != World.PILE:
			return _no("Something is already here.")
		var t := World.terrain_at(c)
		if level == 0:
			if t == World.T.ROCK or (t == World.T.CLIFF and b.cls() != "stairs"):
				return _no("Rock in the way.")
			if World.buried_at(c) != null and not World.goes_over(def):
				return _no("A cable runs here. Take it out first.")
			var on := World.object_at(c)
			if is_floor and on != null and on.def_id != World.PILE:
				return _no("Something is already here.")
			if not is_floor and (t == World.T.ROUGH or t == World.T.PIT) and World.floor_at(c) == null and not def.get("on_rough", false):
				return _no("Rough ground. Lay a foundation first.")
			if is_tall and World.floor_at(c, 1) != null:
				return _no("Too tall to fit under the platform.")
		elif is_floor:
			var below := World.object_at(c)
			if below != null and below.def["height"] == "tall":
				return _no("A tall building is underneath.")
		elif World.floor_at(c, 1) == null:
			return _no("Needs a platform underneath.")
		if is_tall and _before_door(c, level, b):
			return _no("That would block a door.")
		on_deposit = on_deposit or (World.deposits.get(c, {}).get("found", false) and needs.has(World.deposits[c]["item"]))
	if def.has("needs_deposit") and not on_deposit:
		return _no("Must stand on a deposit you have found.")
	return {"ok": true, "reason": ""}


static func _no(why: String) -> Dictionary:
	return {"ok": false, "reason": why}


static func _before_door(c: Vector2i, level: int, but: Building) -> bool:
	for d in Iso.DIRS:
		var o := World.object_at(c + d, level)
		if o != null and o != but:
			var door := o.door()
			if not door.is_empty() and door["to"] == c:
				return true
	return false


## Moves a building. Returns the building at its new place, or null when it does not fit; then nothing changed.
static func apply(b: Building, cell: Vector2i, facing: int, level: int) -> Building:
	if not check(b, cell, facing, level)["ok"]:
		return null
	var keep := {}
	for k in CONTENTS:
		keep[k] = b.get(k)
	var built := b.built
	var crew := Sim.sys("crew")
	var at_home: Array = crew.residents(b) if crew != null and crew.has_method("residents") else []
	# Emptied first, so that leaving gives nothing back: the goods are in `keep` alone.
	for k in CONTENTS:
		b.set(k, {})
	World.remove(b, false)
	var n := World.place(b.def_id, cell, facing, level)
	if n == null:
		n = World.place(b.def_id, b.cell, b.facing, b.level)
	if n == null:
		_give_back(b, keep)
		return null
	for k in CONTENTS:
		n.set(k, keep[k])
	n.recipe = b.recipe
	n.progress = b.progress
	n.powered = b.powered
	if n.cls() == "radar":
		# It looks around its new place from the start.
		n.data.erase("sweep_for")
	if built:
		World.finish(n)
	for a in at_home:
		a.home = n.id
	var dug: String = n.data.get("item", "")
	World.building_moved.emit(n)
	if n.cls() == "miner" and n.data.get("item", "") != dug:
		n.data["prog"] = 0.0
	World.building_changed.emit(n)
	return n


## Neither place takes the building any more: everything it was made of and held goes back to the colony.
static func _give_back(b: Building, keep: Dictionary) -> void:
	var parts: Array = [b.def["cost"] if b.built else keep["delivered"], keep["inv"], keep["inbuf"], keep["outbuf"]]
	if keep["data"].get("busy", false) and Defs.recipes.has(b.recipe):
		parts.append(Defs.recipes[b.recipe]["in"])
	for key in ["items", "items2"]:
		for it: Array in keep["data"].get(key, []):
			World.refund(it[0], 1, b.cell)
	for buf in parts:
		for k in buf:
			World.refund(k, int(buf[k]), b.cell)
