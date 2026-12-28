extends Node
## Progression: the start of a colony, milestones, tier gates and the space elevator.
##
## One milestone at a time is worked on (`collecting`). The hub then has what is missing in its `wants`, so the crew
## delivers with World.insert, and keeps what came in its `delivered`, which is no stock. When nothing is
## missing any more the milestone is reached. In tier 0, which runs in order, the next one then starts by itself; the player
## starts the very first and all from tier 1 on.
##
## The elevator works through the entries of Defs.elevator in order. Each entry first asks for its `cost`
## (stage "build"), then for its `ship` order (stage "ship"); both are handed to the elevator building as
## `wants`, so belts and crew deliver with World.insert. Entries past the five tower sections (rehearsal,
## final shipment) have no cost and wait for their `milestone` before they start.
##
## An order with `cabins` goes up in that many equal loads; `cabin` counts them. Between and beside these the
## elevator asks for a few pieces of one instrument, see progress/orbit.gd. Both share the building's `wants`
## and `inv`: what is delivered counts for the tower first.

signal milestone_bought(id: String)
## A tower section was finished. index counts from 0.
signal section_built(index: int)
## A shipment went up. index counts from 0; 5 is the rehearsal and 6 the final shipment.
signal shipment_sent(index: int)
signal game_won()
## One load of a shipment that takes several went up; the last one is shipment_sent. part counts from 0.
signal cabin_sent(index: int, part: int, parts: int)
## A small request from orbit was filled.
signal small_sent(item: String, n: int)

const Content := preload("res://src/data/content.gd")
const Tower := preload("res://src/systems/progress/tower.gd")
const Orbit := preload("res://src/systems/progress/orbit.gd")
const Instruments := preload("res://src/data/instruments.gd")
## Tower sections, not counting the rehearsal and final shipments.
const SECTIONS := 5
const START_VIEW := 12.0
## Ticks between looks at whether orbit asks for something.
const ORBIT_EVERY := 10

## Id of the milestone whose parts are brought to the hub, or "".
var collecting: String = ""
## Entry of Defs.elevator being worked on; Defs.elevator.size() once everything was shipped.
var section: int = 0
## "build" or "ship".
var stage: String = "build"
## Loads of the current order that have gone up.
var cabin: int = 0
var orbit := Orbit.new()

var _tower := Tower.new()
var _elevator: Building = null
var _hub: Building = null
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
	cabin = 0
	orbit.clear()
	collecting = ""
	_hub = null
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
		hub.inv[item] = int(stock[item])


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


## Whether a milestone can be worked on now: { ok: bool, reason: String }. `reason` is a short sentence for the player.
func can_collect(id: String) -> Dictionary:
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
	return {"ok": true, "reason": ""}


## What the hub holds for a milestone: {item: n}, {} for one that is not being collected.
func delivered(id: String) -> Dictionary:
	var hub := _find_hub()
	return hub.delivered.duplicate() if hub != null and id != "" and id == collecting else {}


## What still has to be brought to the hub for a milestone.
func missing(id: String) -> Dictionary:
	var out := {}
	var got := delivered(id)
	var cost: Dictionary = Defs.milestones.get(id, {}).get("cost", {})
	for k in cost:
		var left := int(cost[k]) - int(got.get(k, 0))
		if left > 0:
			out[k] = left
	return out


## Has the parts of a milestone brought to the hub, in place of whatever was collected so far. One that costs nothing
## is reached at once, the others when the last part has come.
func collect(id: String) -> bool:
	if id == collecting and id != "":
		return true
	if not can_collect(id)["ok"]:
		return false
	var hub := _find_hub()
	if Defs.milestones[id].get("cost", {}).is_empty():
		_reach(id)
		return true
	if hub == null:
		return false
	stop_collecting()
	collecting = id
	hub.wants = missing(id)
	World.building_changed.emit(hub)
	return true


## Collects nothing any more. What the hub got for the milestone goes back into storage, or beside the hub.
func stop_collecting() -> void:
	if collecting == "":
		return
	var hub := _find_hub()
	var back := delivered(collecting)
	_clear_order()
	for k in back:
		World.refund(k, int(back[k]), hub.cell)


func _clear_order() -> void:
	collecting = ""
	var hub := _find_hub()
	if hub != null:
		hub.wants = {}
		hub.delivered = {}
		World.building_changed.emit(hub)


func _find_hub() -> Building:
	if _hub == null or World.buildings.get(_hub.id) != _hub:
		var all := World.of_class("hub")
		_hub = null if all.is_empty() else all[0]
	return _hub


## Whether what the hub has got and what lies in storage cover a milestone: { ok, reason }.
func can_buy(id: String) -> Dictionary:
	var can := can_collect(id)
	if not can["ok"]:
		return can
	var short := {}
	var left := missing(id)
	for k in left:
		if World.stock(k) < int(left[k]):
			short[k] = int(left[k]) - World.stock(k)
	if not short.is_empty():
		return {"ok": false, "reason": "Still needs %s." % list_items(short)}
	return {"ok": true, "reason": ""}


## Reaches a milestone at once with what storage holds, without anybody carrying it. For tests and scenarios: in the
## game the parts are brought to the hub, see collect().
func buy(id: String) -> bool:
	if not can_buy(id)["ok"] or not World.stock_take(missing(id)):
		return false
	if id == collecting:
		_clear_order()
	_reach(id)
	return true


func _reach(id: String) -> void:
	var m: Dictionary = Defs.milestones[id]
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
	if int(m["tier"]) == 0:
		_go_on()


## In tier 0 there is only one way on: the next milestone starts by itself.
func _go_on() -> void:
	var open := available()
	if collecting != "" or open.is_empty() or int(Defs.milestones[open[0]]["tier"]) != 0:
		return
	var next: Dictionary = Defs.milestones[open[0]]
	if not next.get("cost", {}).is_empty() and collect(open[0]):
		World.say("info", "Next: %s. The crew brings %s to the hub." % [next["name"], list_items(next["cost"])])


## Whether parts for the milestone that is collected lie in storage and are kept for building sites.
func held_back() -> bool:
	var crew := Sim.sys("crew")
	if collecting == "" or crew == null or crew.get("work") == null:
		return false
	return missing(collecting).keys().any(func(k: String) -> bool:
		return not World.NEEDS.has(k) and World.stock_free(k) > 0 and crew.work.to_spare(k) <= 0)


# ---------------------------------------------------------------- elevator

func tick(_dt: float) -> void:
	if _win_due:
		_announce_win()
	if collecting != "" and missing(collecting).is_empty():
		var id := collecting
		_clear_order()
		_reach(id)
	if _look:
		_find_elevator()
	var b := _elevator
	if b == null or not b.built:
		return
	var open := _blocked() == ""
	if World.tick % ORBIT_EVERY == 0 and sections_standing() > 0:
		orbit.look(order_now(), _orbit_got())
	_count_orbit(b)
	var key := "%s|%s" % ["%d %s %d" % [section, stage, cabin] if open else "", orbit.item]
	if b.data.get("order", "") != key:
		var asks: bool = orbit.item != "" and b.data.get("orbit", "") != orbit.item
		b.data["order"] = key
		b.data["orbit"] = orbit.item
		b.wants = _wants()
		World.building_changed.emit(b)
		if asks:
			World.say("info", "Orbit asks for %s." % count_item(orbit.item, orbit.n), b.cell)
	if open and left_now().is_empty():
		_order_filled(b)
	elif orbit.item != "" and _orbit_got() >= orbit.n:
		_send_small(b)


## What the tower asks for now: the parts of a section, or one load of a shipment. Empty while it waits.
func order_now() -> Dictionary:
	if _blocked() != "":
		return {}
	var e: Dictionary = Defs.elevator[section]
	return e["cost"] if stage == "build" else load_of(e, cabin)


static func cabins_of(e: Dictionary) -> int:
	return maxi(1, int(e.get("cabins", 1)))


## The part of a shipment that goes up in load `k`.
static func load_of(e: Dictionary, k: int) -> Dictionary:
	var parts := cabins_of(e)
	var out := {}
	for item in e["ship"]:
		var all := int(e["ship"][item])
		var share := all * (k + 1) / parts - all * k / parts
		if share > 0:
			out[item] = share
	return out


## What is still missing of order_now().
func left_now() -> Dictionary:
	var out := {}
	var order := order_now()
	for item in order:
		var left := int(order[item]) - _held(item)
		if left > 0:
			out[item] = left
	return out


## How many of an item the elevator holds for the tower's order.
func _held(item: String) -> int:
	if _elevator == null:
		return 0
	return int(_elevator.inv.get(item, 0)) - (_orbit_got() if item == orbit.item else 0)


func _orbit_got() -> int:
	return int(_elevator.data.get("orbit_got", 0)) if _elevator != null else 0


## Whatever came of the item orbit asks for beyond the tower's own order goes into the small cabin.
func _count_orbit(b: Building) -> void:
	if orbit.item == "":
		return
	var spare := _held(orbit.item) - int(order_now().get(orbit.item, 0))
	if spare > 0:
		b.data["orbit_got"] = _orbit_got() + spare
		orbit.since = Sim.time


func _wants() -> Dictionary:
	var out := left_now()
	var left := orbit.n - _orbit_got()
	if orbit.item != "" and left > 0:
		out[orbit.item] = int(out.get(orbit.item, 0)) + left
	return out


## Takes the pieces of a load out of the elevator; what belongs to the small cabin stays, and what is
## too much (a save from when an order was larger) goes back to the colony.
func _load_up(b: Building, order: Dictionary) -> void:
	for item in b.inv.keys():
		var keep := _orbit_got() if item == orbit.item else 0
		var over := int(b.inv[item]) - keep - int(order.get(item, 0))
		if over > 0:
			World.refund(item, over, b.cell)
		if keep > 0:
			b.inv[item] = keep
		else:
			b.inv.erase(item)


func _send_small(b: Building) -> void:
	var item := orbit.item
	var n := orbit.n
	# The rest of the same kind belongs to the tower.
	b.inv[item] = int(b.inv.get(item, 0)) - n
	if b.inv[item] <= 0:
		b.inv.erase(item)
	b.data["orbit_got"] = 0
	_tower.start_small(Instruments.TABLE[item]["family"])
	var audio := Sim.sys("audio")
	if audio != null and audio.has_method("play_own"):
		audio.play_own(item)
	orbit.done()
	small_sent.emit(item, n)


func _find_elevator() -> void:
	_look = false
	_elevator = null
	for id in World.buildings:
		if World.buildings[id].cls() == "elevator":
			_on_added(World.buildings[id])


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
	var order := order_now()
	_load_up(b, order)
	if stage == "build":
		stage = "ship"
		cabin = 0
		if not e["cost"].is_empty():
			section_built.emit(section)
			World.say("good", "Elevator section finished: %s." % e["name"], b.cell)
	else:
		var sent := section
		var part := cabin
		var parts := cabins_of(e)
		var last := part >= parts - 1
		if last:
			section += 1
			stage = "build"
			cabin = 0
		else:
			cabin += 1
		_tower.start_ride(sent, last)
		var audio := Sim.sys("audio")
		if audio != null and audio.has_method("play_phrase"):
			audio.play_phrase(sent, part, parts)
		if last:
			shipment_sent.emit(sent)
			World.say("good", "Shipment sent: %s." % list_items(e["ship"]), b.cell)
		else:
			_cabin_gone(sent, part, parts, order, b)
		if section >= Defs.elevator.size():
			World.flags["won"] = true
			_win_due = true
			_announce_win()
	World.building_changed.emit(b)


func _cabin_gone(sent: int, part: int, parts: int, order: Dictionary, b: Building) -> void:
	var finds := Sim.sys("finds")
	if finds != null:
		finds.add_mood("A cabin went up", 0.05, 1.0)
	cabin_sent.emit(sent, part, parts)
	World.say("good", "Cabin %d of %d went up: %s." % [part + 1, parts, list_items(order)], b.cell)


## The end is announced when the show of the last shipment is over; without a show, at once.
func _announce_win() -> void:
	var fx := Sim.sys("fx")
	if fx != null and fx.has_method("holds_win") and fx.holds_win():
		return
	_win_due = false
	game_won.emit()


## stage: "site" before the elevator stands, "build", "ship", or "done" after the last shipment.
## `wants` is what is still missing; it is empty while the next order waits for something, and then
## `note` says what for. A shipment that takes several loads shows the current one: `cabin` of `cabins`, from 1.
func elevator_status() -> Dictionary:
	if section >= Defs.elevator.size():
		return {"section": section, "name": "", "stage": "done", "wants": {}, "note": "Everything has been shipped."}
	var e: Dictionary = Defs.elevator[section]
	var out := {"section": section, "name": e["name"], "stage": stage, "wants": {}, "note": _blocked(), "cabin": cabin + 1, "cabins": cabins_of(e)}
	if _elevator == null or not _elevator.built:
		out["stage"] = "site"
		if _elevator != null:
			out["wants"] = _elevator.wants.duplicate()
	elif out["note"] == "":
		out["wants"] = left_now()
	if stage == "build" and e["cost"].is_empty() and out["stage"] == "build":
		out["stage"] = "ship"
		if out["note"] == "" and out["wants"].is_empty():
			out["wants"] = load_of(e, 0)
	return out


## What orbit asks for beside the tower's order: {item, n, left, sent}, or {} when it asks for nothing now.
func orbit_status() -> Dictionary:
	if orbit.item == "" or _elevator == null or not _elevator.built:
		return {}
	return {"item": orbit.item, "n": orbit.n, "left": maxi(0, orbit.n - _orbit_got()), "sent": orbit.sent}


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
			return _describe_hub()
		"elevator":
			if not b.built:
				return "The site of the space elevator."
			return _describe_order() + _describe_orbit()
	return ""


func _describe_hub() -> String:
	if collecting != "":
		var got := delivered(collecting)
		return "Collecting parts for %s. %s" % [Defs.milestones[collecting]["name"], "Nothing has arrived yet." if got.is_empty() else "Here so far: %s." % list_items(got)]
	return "" if available().is_empty() else "Start a milestone in Goals and the crew brings its parts here."


func _describe_order() -> String:
	var s := elevator_status()
	if s["stage"] == "done":
		return "The full orchestra is in space."
	if s["note"] != "":
		return "Next: %s. %s" % [String(s["name"]).to_lower(), s["note"]]
	if s["stage"] == "build":
		return "Building the %s. Still needs %s." % [String(s["name"]).to_lower(), list_items(s["wants"])]
	if s["cabins"] > 1:
		return "Loading cabin %d of %d: needs %s." % [s["cabin"], s["cabins"], list_items(s["wants"])]
	return "Ready to ship: needs %s." % list_items(s["wants"])


func _describe_orbit() -> String:
	var o := orbit_status()
	return "" if o.is_empty() else "\nOrbit also asks for %s." % count_item(o["item"], o["left"])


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
	var word := Defs.item_name(item).to_lower().replace("french", "French")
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
	if cost.is_empty():
		return -1.0
	var left := left_now()
	var all := 0
	var short := 0
	for k in cost:
		all += int(cost[k])
		short += int(left.get(k, 0))
	return 1.0 - float(short) / maxf(1.0, all)


## For the show: the elevator if it stands, and how high its tower reaches in map pixels.
func elevator() -> Building:
	return _elevator if _elevator != null and _elevator.built else null


func tower_height() -> float:
	return _tower.height(sections_standing())


func save_state() -> Dictionary:
	return {"collecting": collecting, "section": section, "stage": stage, "cabin": cabin, "win_due": _win_due, "orbit": orbit.save()}


func load_state(d: Dictionary) -> void:
	section = clampi(int(d.get("section", 0)), 0, Defs.elevator.size())
	stage = "ship" if d.get("stage", "build") == "ship" else "build"
	_win_due = bool(d.get("win_due", false))
	cabin = int(d.get("cabin", 0))
	if section < Defs.elevator.size():
		cabin = clampi(cabin, 0, cabins_of(Defs.elevator[section]) - 1)
	orbit.restore(d.get("orbit", {}))
	_find_elevator()
	if _elevator != null:
		# What it asks for is worked out anew: an order may have grown since the game was saved.
		_elevator.data.erase("order")
	_restore_order(d.get("collecting", ""))


## The hub asks again for what is missing. Costs may have changed since the game was saved: what is too much stays in
## the hub as stock.
func _restore_order(id: String) -> void:
	var hub := _find_hub()
	if hub == null:
		return
	collecting = id if Defs.milestones.has(id) and not World.milestones_done.has(id) else ""
	var cost: Dictionary = Defs.milestones[collecting].get("cost", {}) if collecting != "" else {}
	for k in hub.delivered.keys():
		var over := int(hub.delivered[k]) - int(cost.get(k, 0))
		if over > 0:
			hub.inv[k] = int(hub.inv.get(k, 0)) + over
			hub.delivered[k] = int(hub.delivered[k]) - over
			if hub.delivered[k] <= 0:
				hub.delivered.erase(k)
	hub.wants = missing(collecting)
