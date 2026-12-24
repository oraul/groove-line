extends Node
## Progression: the start of a colony, milestones, tier gates and the space elevator.
##
## The elevator works through the entries of Defs.elevator in order. Each entry first asks for its `cost`
## (stage "build"), then for its `ship` order (stage "ship"); both are handed to the elevator building as
## `wants`, so belts and crew deliver with World.insert. Entries past the five tower sections (rehearsal,
## final shipment) have no cost and wait for their `milestone` before they start.

signal milestone_bought(id: String)
## A tower section was finished. index counts from 0.
signal section_built(index: int)
## A shipment went up. index counts from 0; 5 is the rehearsal and 6 the final shipment.
signal shipment_sent(index: int)
signal game_won()

const Content := preload("res://src/data/content.gd")
const Tower := preload("res://src/systems/progress/tower.gd")
## Tower sections, not counting the rehearsal and final shipments.
const SECTIONS := 5
const START_VIEW := 12.0

## Entry of Defs.elevator being worked on; Defs.elevator.size() once everything was shipped.
var section: int = 0
## "build" or "ship".
var stage: String = "build"

var _tower := Tower.new()
var _elevator: Building = null
## The elevator has to be looked up again: a world was reset or loaded.
var _look: bool = true
## The game is won but game_won was not sent yet.
var _win_due: bool = false


func _ready() -> void:
	World.building_added.connect(_on_added)
	World.building_removed.connect(_on_removed)
	World.world_reset.connect(_on_reset)


func _on_reset() -> void:
	section = 0
	stage = "build"
	_elevator = null
	_look = true
	_win_due = false
	_tower.stop_ride()


func new_game() -> void:
	World.reveal(World.start_cell, START_VIEW)
	_find_first_ore()
	var hub := _place_hub()
	if hub == null:
		push_warning("No room for the hub near the start cell")
		return
	var stock := Content.start_stock()
	for item in stock:
		World.insert(hub, item, stock[item])


## The hub stands on the start cell, or on the nearest spot with room for it.
func _place_hub() -> Building:
	var size: Vector2i = Defs.buildings["hub"]["size"]
	var origin := World.start_cell - size / 2
	for r in range(0, 9):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) == r:
					var b := World.place("hub", origin + Vector2i(x, y), 0, 0, true)
					if b != null:
						return b
	return null


## The first dig site needs iron ore before the scanner exists. If the map does not show any near the
## hub, the nearest iron deposit is uncovered.
func _find_first_ore() -> void:
	var best := Vector2i(-1, -1)
	var best_d := 1e12
	for c in World.deposits:
		if World.deposits[c]["item"] != "iron_ore":
			continue
		var d := Vector2(c - World.start_cell).length()
		if d < 25.0 and World.deposits[c].get("found", false) and World.is_seen(c):
			return
		if d < best_d:
			best_d = d
			best = c
	if best.x < 0:
		return
	for y in range(-3, 4):
		for x in range(-3, 4):
			var dep: Dictionary = World.deposits.get(best + Vector2i(x, y), {})
			if dep.get("item", "") == "iron_ore":
				dep["found"] = true
	World.reveal(best, 5.0)
	if Sim.main != null and Sim.main.view != null:
		Sim.main.view.things_changed()


# ---------------------------------------------------------------- milestones

## Elevator sections built and shipped so far (0 to 5). The rehearsal does not count.
func sections_shipped() -> int:
	return mini(section, SECTIONS)


func tier_open(tier: int) -> bool:
	return _tier_block(tier) == ""


## Why a tier is still closed, or "".
func _tier_block(tier: int) -> String:
	if tier < 0 or tier >= Defs.tiers.size():
		return "There is no such tier."
	if tier == 0:
		return ""
	for id in Defs.milestone_order:
		if int(Defs.milestones[id]["tier"]) == 0 and not World.milestones_done.has(id):
			return "Finish the %s milestones first." % String(Defs.tiers[0]["name"]).to_lower()
	var need := int(Defs.tiers[tier]["sections"])
	if sections_shipped() < need:
		return "Send elevator shipment %d first." % need
	return ""


## Milestones that can be worked on now: everything left in the open tiers, and in tier 0 the next one.
func available() -> Array:
	var out: Array = []
	for id in Defs.milestone_order:
		if World.milestones_done.has(id):
			continue
		var tier := int(Defs.milestones[id]["tier"])
		if tier == 0:
			return [id]
		if tier_open(tier):
			out.append(id)
	return out


## { ok: bool, reason: String }. `reason` is a short sentence for the player.
func can_buy(id: String) -> Dictionary:
	if not Defs.milestones.has(id):
		return {"ok": false, "reason": "Unknown milestone."}
	if World.milestones_done.has(id):
		return {"ok": false, "reason": "Already done."}
	var m: Dictionary = Defs.milestones[id]
	var block := _tier_block(int(m["tier"]))
	if block != "":
		return {"ok": false, "reason": block}
	if int(m["tier"]) == 0:
		var next: String = available()[0]
		if next != id:
			return {"ok": false, "reason": "Finish %s first." % Defs.milestones[next]["name"]}
	var missing := {}
	for k in m.get("cost", {}):
		var short := int(m["cost"][k]) - World.stock(k)
		if short > 0:
			missing[k] = short
	if not missing.is_empty():
		return {"ok": false, "reason": "Still needs %s." % list_items(missing)}
	return {"ok": true, "reason": ""}


func buy(id: String) -> bool:
	if not can_buy(id)["ok"]:
		return false
	var m: Dictionary = Defs.milestones[id]
	if not World.stock_take(m.get("cost", {})):
		return false
	World.milestones_done[id] = true
	for f in m.get("flags", []):
		World.flags[f] = true
	for r in m.get("recipes", []):
		World.unlock_recipe(r)
	for b in m.get("buildings", []):
		World.unlock_building(b)
	if m.get("buildings", []).is_empty() and m.get("recipes", []).is_empty():
		World.unlocks_changed.emit()
	milestone_bought.emit(id)
	World.say("good", "Milestone reached: %s." % m["name"])
	return true


# ---------------------------------------------------------------- elevator

func tick(_dt: float) -> void:
	if _win_due:
		_announce_win()
	if _look:
		_find_elevator()
	var b := _elevator
	if b == null or not b.built or _blocked() != "":
		return
	var order := "%d %s" % [section, stage]
	if b.data.get("order", "") != order:
		b.data["order"] = order
		b.wants = Defs.elevator[section][_order_key()].duplicate()
		World.building_changed.emit(b)
	if b.wants.is_empty():
		_order_filled(b)


func _find_elevator() -> void:
	_look = false
	_elevator = null
	for id in World.buildings:
		if World.buildings[id].cls() == "elevator":
			_on_added(World.buildings[id])


func _order_key() -> String:
	return "ship" if stage == "ship" else "cost"


## Why the elevator cannot take an order right now, or "".
func _blocked() -> String:
	if section >= Defs.elevator.size():
		return "Everything has been shipped."
	var e: Dictionary = Defs.elevator[section]
	var block := _tier_block(int(e.get("tier", 0)))
	if block != "":
		return block
	var m: String = e.get("milestone", "")
	if m != "" and not World.milestones_done.has(m):
		return "Reach the milestone %s to go on." % Defs.milestones[m]["name"]
	return ""


func _order_filled(b: Building) -> void:
	var e: Dictionary = Defs.elevator[section]
	b.inv.clear()
	if stage == "build":
		stage = "ship"
		if not e["cost"].is_empty():
			section_built.emit(section)
			World.say("good", "Elevator section finished: %s." % e["name"], b.cell)
	else:
		var sent := section
		section += 1
		stage = "build"
		_tower.start_ride(sent)
		var audio := Sim.sys("audio")
		if audio != null and audio.has_method("play_phrase"):
			audio.play_phrase(sent)
		shipment_sent.emit(sent)
		World.say("good", "Shipment sent: %s." % list_items(e["ship"]), b.cell)
		if section >= Defs.elevator.size():
			World.flags["won"] = true
			_win_due = true
			_announce_win()
	World.building_changed.emit(b)


## The end is announced when the show of the last shipment is over; without a show, at once.
func _announce_win() -> void:
	var fx := Sim.sys("fx")
	if fx != null and fx.has_method("holds_win") and fx.holds_win():
		return
	_win_due = false
	game_won.emit()


## stage: "site" before the elevator stands, "build", "ship", or "done" after the last shipment.
## `wants` is what is still missing; it is empty while the next order waits for something, and then
## `note` says what for.
func elevator_status() -> Dictionary:
	if section >= Defs.elevator.size():
		return {"section": section, "name": "", "stage": "done", "wants": {}, "note": "Everything has been shipped."}
	var e: Dictionary = Defs.elevator[section]
	var out := {"section": section, "name": e["name"], "stage": stage, "wants": {}, "note": _blocked()}
	if _elevator == null or not _elevator.built:
		out["stage"] = "site"
		if _elevator != null:
			out["wants"] = _elevator.wants.duplicate()
	elif out["note"] == "":
		# Before the first tick after a change the building does not carry the new order yet.
		var ready: bool = _elevator.data.get("order", "") == "%d %s" % [section, stage]
		out["wants"] = (_elevator.wants if ready else e[_order_key()]).duplicate()
	if stage == "build" and e["cost"].is_empty() and out["stage"] == "build":
		out["stage"] = "ship"
		if out["note"] == "" and out["wants"].is_empty():
			out["wants"] = e["ship"].duplicate()
	return out


## Tower sections standing (0 to 5).
func sections_standing() -> int:
	return mini(section + (1 if stage == "ship" else 0), SECTIONS)


func _on_added(b: Building) -> void:
	if b.cls() != "elevator":
		return
	if _elevator == null:
		_elevator = b
	elif _elevator != b:
		# One tower per colony. Deferred, because World.place is still busy with this one.
		_drop_second.call_deferred(b)


func _drop_second(b: Building) -> void:
	if World.buildings.has(b.id) and b != _elevator:
		World.remove(b, true)
		World.say("info", "The colony has one elevator already.", b.cell)


func _on_removed(b: Building) -> void:
	if b == _elevator:
		_elevator = null


# ---------------------------------------------------------------- text

## The crew carries everything the tower wants to it as soon as it is made; the player can hold that back to
## keep parts for something else. Belts are not affected.
func actions(b: Building) -> Array:
	if b.cls() != "elevator" or not b.built or section >= Defs.elevator.size():
		return []
	return [{"id": "hold", "label": "Let the crew deliver" if b.data.get("hold", false) else "Hold crew deliveries"}]


func do_action(b: Building, id: String) -> void:
	if id == "hold" and b.cls() == "elevator":
		b.data["hold"] = not b.data.get("hold", false)
		World.building_changed.emit(b)


func describe(b: Building) -> String:
	match b.cls():
		"hub":
			return "Colony storage. Room for %d of each item." % int(b.def.get("capacity", 0)) + _full_of(b)
		"storage":
			return _full_of(b).strip_edges()
		"elevator":
			if not b.built:
				return "The site of the space elevator."
			var s := elevator_status()
			if s["stage"] == "done":
				return "The full orchestra is in space."
			if s["note"] != "":
				return "Next: %s. %s" % [String(s["name"]).to_lower(), s["note"]]
			if s["stage"] == "build":
				return "Building the %s. Still needs %s." % [String(s["name"]).to_lower(), list_items(s["wants"])]
			return "Ready to ship: needs %s." % list_items(s["wants"])
	return ""


## Which items this storage takes no more of: a mixed belt that ends here waits behind them.
static func _full_of(b: Building) -> String:
	if not b.built or not b.def["params"].get("each", false):
		return ""
	var cap := int(b.def.get("capacity", 0))
	var names: Array = b.inv.keys().filter(func(k: String) -> bool: return int(b.inv[k]) >= cap)
	if names.is_empty():
		return ""
	names = names.map(func(k: String) -> String: return Defs.item_name(k).to_lower())
	return "\nFull of %s." % (", ".join(names.slice(0, 3)) + (" and more" if names.size() > 3 else ""))


## "12 steel beams, 3 drums and 40 concrete"
static func list_items(d: Dictionary) -> String:
	var parts: Array = []
	for k in d:
		parts.append(count_item(k, int(d[k])))
	if parts.is_empty():
		return "nothing"
	if parts.size() == 1:
		return parts[0]
	return "%s and %s" % [", ".join(parts.slice(0, -1)), parts[-1]]


static func count_item(item: String, n: int) -> String:
	var word := Defs.item_name(item).to_lower()
	if n != 1 and not Defs.items.get(item, {}).get("mass", false):
		word += "es" if word.ends_with("ch") or word.ends_with("s") else "s"
	return "%d %s" % [n, word]


# ---------------------------------------------------------------- drawing and saving

func collect_draw(view: WorldView, out: Array) -> void:
	if _elevator != null and _elevator.built:
		_tower.collect(view, out, _elevator, sections_standing(), section_share(), section)


## How much of the tower section on order was delivered, 0..1, or -1 while no section is being built.
func section_share() -> float:
	if _elevator == null or not _elevator.built or stage != "build" or section >= mini(SECTIONS, Defs.elevator.size()) or _blocked() != "":
		return -1.0
	var cost: Dictionary = Defs.elevator[section]["cost"]
	if cost.is_empty() or _elevator.data.get("order", "") != "%d build" % section:
		return -1.0
	var all := 0
	var short := 0
	for k in cost:
		all += int(cost[k])
		short += int(_elevator.wants.get(k, 0))
	return 1.0 - float(short) / maxf(1.0, all)


## For the show: the elevator if it stands, and how high its tower reaches in map pixels.
func elevator() -> Building:
	return _elevator if _elevator != null and _elevator.built else null


func tower_height() -> float:
	return _tower.height(sections_standing())


func save_state() -> Dictionary:
	return {"section": section, "stage": stage, "win_due": _win_due}


func load_state(d: Dictionary) -> void:
	section = clampi(int(d.get("section", 0)), 0, Defs.elevator.size())
	stage = "ship" if d.get("stage", "build") == "ship" else "build"
	_win_due = bool(d.get("win_due", false))
	_find_elevator()
