extends Node
## System "firsts": the first instrument, and the first set, of each kind the colony finishes. It counts what is
## made and shipped, and when something is made for the first time it writes the log, lifts the mood of those who
## stand near, and asks fx, audio and crew for a small show: the camera goes there, four notes that the tower answers, a
## banner, a look up.
##
## For others (reach it through Sim.sys("firsts") and expect null):
##   items() -> Array           every item that counts, in the order of Defs.items
##   is_instrument(id) -> bool  by its shape, or because a building of the category "instruments" makes it
##   day_of(id) -> int          the day it was first made; 0 never; UNKNOWN before the colony kept count
##   made(id), shipped(id)      how many so far
##   signal first_made(id, b)   on the tick after it was finished
##
## The record is written at once; only the show waits for its turn, and it is not saved.

signal first_made(id: String, b: Building)

const Tokens := preload("res://src/view/tokens.gd")
const Instruments := preload("res://src/data/instruments.gd")
const Progress := preload("res://src/systems/progress.gd")
const Tower := preload("res://src/systems/progress/tower.gd")
const Words := preload("res://src/systems/production/words.gd")
const UNKNOWN := -1
## Cells within which people notice.
const NEAR := 12.0
const MOOD := 0.05
const MOOD_DAYS := 1.0
const GLIDE := 1.0
const BANNER := 4.0
## The banner takes the middle of the screen, so the machine comes to rest this many pixels under it.
const BELOW := 210.0
## Seconds from one show to the next, and how long one may wait before it is dropped.
const APART := 6.0
const STALE := 45.0

## Item id -> {day: int, n: int}
var _made: Dictionary = {}
## Item id -> int
var _shipped: Dictionary = {}
## Finished since the last tick: [item, building id]
var _fresh: Array = []
## Shows still to come: {item, id: building, day, cell, machine, waited}
var _shows: Array = []
var _rest: float = 0.0
## False after reading a save without a record.
var _kept: bool = false
var _items: Array = []
var _counted: int = -1


func _ready() -> void:
	World.world_reset.connect(_clear)
	World.world_loaded.connect(_on_loaded)
	var machines := Sim.sys("machines")
	if machines != null and machines.has_signal("made"):
		machines.connect("made", _on_made)
	var progress := Sim.sys("progress")
	if progress != null and progress.has_signal("shipment_sent"):
		progress.connect("shipment_sent", _on_shipment)
	if progress != null and progress.has_signal("cabin_sent"):
		progress.connect("cabin_sent", _on_cabin)
		progress.connect("small_sent", func(item: String, n: int) -> void: _count_shipment({item: n}))


func _clear() -> void:
	_made.clear()
	_shipped.clear()
	_fresh.clear()
	_shows.clear()
	_rest = 0.0
	_kept = false


# ---------------------------------------------------------------- what counts

func items() -> Array:
	# Looked up again when items were added.
	if _counted != Defs.items.size():
		_counted = Defs.items.size()
		var benches := {}
		for id in Defs.buildings:
			if Defs.buildings[id].get("category", "") == "instruments" and Defs.buildings[id].has("machine"):
				benches[Defs.buildings[id]["machine"]] = true
		var from_bench := {}
		for r in Defs.recipes.values():
			if benches.has(r["machine"]):
				from_bench.merge(r["out"])
		_items = Defs.items.keys().filter(func(id: String) -> bool:
			return Tokens.is_instrument(id) or Tokens.is_set(id) or from_bench.has(id))
	return _items


func is_instrument(id: String) -> bool:
	return items().has(id)


func day_of(id: String) -> int:
	return int(_made[id]["day"]) if _made.has(id) else 0


func made(id: String) -> int:
	return int(_made[id]["n"]) if _made.has(id) else 0


func shipped(id: String) -> int:
	return int(_shipped.get(id, 0))


# ---------------------------------------------------------------- counting

func _on_made(b: Building, item: String, n: int) -> void:
	if _made.has(item):
		_made[item]["n"] += n
	elif is_instrument(item):
		_made[item] = {"day": int(Sim.time / Sim.DAY) + 1, "n": n}
		_fresh.append([item, b.id])


func _on_shipment(index: int) -> void:
	if index < Defs.elevator.size():
		_on_cabin(index, Progress.cabins_of(Defs.elevator[index]) - 1)


## Each load counts when it goes up; the last one is the shipment.
func _on_cabin(index: int, part: int, _parts: int = 0) -> void:
	_count_shipment(Progress.load_of(Defs.elevator[index], part))


func _count_shipment(ship: Dictionary) -> void:
	for id in ship:
		if is_instrument(id):
			_shipped[id] = shipped(id) + int(ship[id])


func tick(dt: float) -> void:
	_rest = maxf(0.0, _rest - dt)
	if not _fresh.is_empty():
		var now := _fresh
		_fresh = []
		for f in now:
			if World.buildings.has(f[1]):
				_first(f[0], World.buildings[f[1]])
	if not _shows.is_empty():
		_run_show(dt)


func _first(item: String, b: Building) -> void:
	var name_of := Words.lower_first(Defs.item_name(item))
	var events := Sim.sys("events")
	if events != null and events.has_method("log"):
		events.call("log", "First %s. Built by the crew." % name_of, "good")
	var crew := Sim.sys("crew")
	var finds := Sim.sys("finds")
	if crew != null and finds != null and finds.has_method("add_mood"):
		for a in crew.astronauts:
			if a.alive and int(a.get("inside") if a.get("inside") != null else 0) == 0 and a.pos.distance_to(b.centre()) <= NEAR:
				finds.add_mood("Saw the first %s." % name_of, MOOD, MOOD_DAYS, a.name)
	_shows.append({"item": item, "id": b.id, "day": day_of(item), "at": b.centre(), "machine": b.def.get("machine", ""), "waited": 0.0})
	first_made.emit(item, b)


# ---------------------------------------------------------------- the show

func _run_show(dt: float) -> void:
	for s in _shows:
		s["waited"] += dt
	while not _shows.is_empty() and _shows[0]["waited"] > STALE:
		_shows.pop_front()
	var fx := Sim.sys("fx")
	if _shows.is_empty() or _rest > 0.0 or (fx != null and (fx.busy() or fx.holds_win())):
		return
	var s: Dictionary = _shows.pop_front()
	_rest = APART
	if fx != null:
		if _camera_free(fx):
			var view: WorldView = Sim.main.view
			fx.glide_to(Vector2(s["at"]) - Iso.to_cell(Vector2(0, BELOW / view.zoom), view.rot), GLIDE)
		fx.burst(s["at"], "sparkle")
		fx.first_rings(s["at"], _colour(s))
		fx.stage_show("First %s" % Words.lower_first(Defs.item_name(s["item"])), "Built by the crew on day %d." % s["day"], _colour(s), BANNER, false)
	var audio := Sim.sys("audio")
	if audio != null and audio.has_method("play_first"):
		audio.play_first(s["item"], s["machine"])
	var crew := Sim.sys("crew")
	if crew != null and crew.has_method("watch"):
		crew.watch(s["at"], BANNER)


## The camera is the player's while they place something, read something or want no moves at all.
func _camera_free(fx: Object) -> bool:
	if fx.reduce_motion or fx.busy():
		return false
	var hud: Object = Sim.main.get("hud") if Sim.main != null else null
	if hud == null:
		return true
	return hud.get("tool") == null and not (hud.get("dialog") != null and hud.dialog.visible) and not (hud.has_method("open_panel") and hud.open_panel() != null)


func _colour(s: Dictionary) -> Color:
	var item: String = s["item"]
	return Tower.colour_of(Instruments.TABLE[item]["family"]) if Instruments.has(item) else (Defs.items[item]["color"] as Color).lightened(0.3)


# ---------------------------------------------------------------- saving

func save_state() -> Dictionary:
	return {"made": _made.duplicate(true), "shipped": _shipped.duplicate(), "fresh": _fresh.duplicate(true)}


func load_state(d: Dictionary) -> void:
	_clear()
	_kept = true
	var was: Dictionary = d.get("made", {})
	for id in was:
		_made[id] = {"day": int(was[id]["day"]), "n": int(was[id]["n"])}
	var sent: Dictionary = d.get("shipped", {})
	for id in sent:
		_shipped[id] = int(sent[id])
	for f in d.get("fresh", []):
		_fresh.append([f[0], int(f[1])])


## A colony from before this record: whatever it holds or has sent up was made at some time.
func _on_loaded() -> void:
	if _kept:
		return
	var progress := Sim.sys("progress")
	if progress != null and progress.get("section") != null:
		for i in mini(int(progress.section), Defs.elevator.size()):
			_count_shipment(Defs.elevator[i].get("ship", {}))
		if int(progress.section) < Defs.elevator.size():
			for k in int(progress.get("cabin") if progress.get("cabin") != null else 0):
				_on_cabin(int(progress.section), k)
	var have: Dictionary = _shipped.duplicate()
	for b: Building in World.buildings.values():
		for buf: Dictionary in [b.inv, b.inbuf, b.outbuf]:
			for id in buf:
				if int(buf[id]) > 0 and is_instrument(id):
					have[id] = int(have.get(id, 0)) + int(buf[id])
	for id in have:
		_made[id] = {"day": UNKNOWN, "n": have[id]}
