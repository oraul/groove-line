extends Node
## System "explore": lifting the shadow and finding deposits.
##
## SHADOW: every living astronaut clears SIGHT cells around them as they walk, more or less by trait
## and skill; a finished building of class "dish" clears params.radius (default 40) once.
##
## FINDING: a deposit is drawn once it is `found` and its cell is out of the shadow. Scans and radars
## reach into the shadow: a deposit found there is remembered, has a ping to walk towards, and appears
## when its land is uncovered.
##   scan() / scan_at()   hand scanner: every deposit of one item within SCAN_R cells
##   class "radar"        sweeps outward to params.radius (default 60) for the items in b.data.items
##                        (absent = everything that can be searched). Fluids need a deep radar.
##   params.deep = true   covers the radar's whole biome, always includes fluids, and shows quality
## Quality also shows when an astronaut stands on a found deposit.
##
## Radar state in b.data: items (Array, optional), sweep (cells swept so far), sweep_for (what the
## sweep is looking for; a change starts it again), hits (new deposits this sweep), done (bool).

signal deposits_found(item: String, cells: Array)

const SIGHT := 8.0
const SCAN_R := 15.0
const DISH_R := 40.0
const RADAR_R := 60.0
## Cells per second.
const SWEEP_SPEED := 1.0
const DEEP_SWEEP_SPEED := 3.0
## Ticks between radar steps.
const RADAR_EVERY := 10
## Seconds the ring is drawn, and how long a ping stays in `pings` for the HUD to point at.
const RING_TIME := 3.0
const PING_TIME := 30.0
const RING_R := 2.6
const BIOME_FLAGS := ["", "map_canyons", "map_tar", "map_frost", "map_highlands"]
const ITEM_ORDER := ["iron_ore", "copper_ore", "limestone", "coal", "water", "sulfur", "crude_oil", "bauxite", "tin_ore", "quartz"]

## [{ cell: Vector2i, item: String, born: float (Sim.time) }], one per deposit cluster a scan picked up.
var pings: Array = []

## Astronaut instance id -> last cell looked from.
var _last: Dictionary = {}
## Building id -> { cells: Array of [distance, cell] in order, next: int }
var _targets: Dictionary = {}
var _items_by_biome: Array = []
var _items_count: int = -1


func _ready() -> void:
	World.building_changed.connect(_on_building_changed)
	World.building_removed.connect(func(b: Building) -> void: _targets.erase(b.id))
	World.world_reset.connect(_forget)
	_listen.call_deferred()


func _listen() -> void:
	var progress := Sim.sys("progress")
	if progress != null and progress.has_signal("milestone_bought"):
		progress.connect("milestone_bought", _on_milestone)


## A milestone that opens a biome also shows the way: the nearest deposit of what that land is known for
## is found, lit up and pinged.
func _on_milestone(id: String) -> void:
	for f in Defs.milestones.get(id, {}).get("flags", []):
		var biome := BIOME_FLAGS.find(f)
		if biome > 0:
			show_way(biome)


func show_way(biome: int) -> void:
	if biome >= Defs.biomes.size():
		return
	var best := Vector2i(-1, -1)
	var best_d := 1e12
	var main_item := ""
	var most := 0
	var resources: Dictionary = Defs.biomes[biome].get("resources", {})
	for item in resources:
		if int(resources[item]) > most and _may_search(item):
			most = int(resources[item])
			main_item = item
	for c in World.deposits:
		if World.deposits[c]["item"] == main_item and World.biome_at(c) == biome:
			var d := float((c - World.start_cell).length_squared())
			if d < best_d:
				best = c
				best_d = d
	if best.x < 0:
		return
	var fresh: Array = []
	for c in cluster_at(best):
		if not World.deposits[c]["found"]:
			World.deposits[c]["found"] = true
			fresh.append(c)
	World.reveal(best, SIGHT)
	pings.append({"cell": best, "item": main_item, "born": Sim.time})
	_tell_view()
	if not fresh.is_empty():
		deposits_found.emit(main_item, fresh)
	World.say("good", "The %s: %s found %d tiles away. Tap to look." % [String(Defs.biomes[biome]["name"]).to_lower(),
		Defs.item_name(main_item).to_lower(), int(sqrt(best_d))], best)


func _forget() -> void:
	pings.clear()
	_last.clear()
	_targets.clear()
	_items_count = -1


func new_game() -> void:
	_forget()


func tick(_dt: float) -> void:
	_watch_crew()
	if World.tick % RADAR_EVERY == 0:
		for b in World.of_class("radar"):
			_run_radar(b)
	while not pings.is_empty() and Sim.time - float(pings[0]["born"]) > PING_TIME:
		pings.pop_front()


# ---------------------------------------------------------------- crew

func _watch_crew() -> void:
	var _weather := Sim.sys("weather")
	var crew := Sim.sys("crew")
	if crew == null:
		return
	var people: Variant = crew.get("astronauts")
	if typeof(people) != TYPE_ARRAY:
		return
	for i in people.size():
		# Each astronaut is looked at every third tick.
		if (World.tick + i) % 3 != 0:
			continue
		var a: Object = people[i]
		if a == null or not a.alive:
			continue
		var c := Vector2i(a.pos.round())
		var key := a.get_instance_id()
		if _last.get(key) != c:
			_last[key] = c
			var fresh := World.reveal(c, (a.sight(SIGHT) if a.has_method("sight") else SIGHT) * (_weather.sight_factor() if _weather != null else 1.0))
			if fresh > 0 and crew.has_method("scouted"):
				crew.scouted(a, fresh)
		var dep: Dictionary = World.deposits.get(c, {})
		if not dep.is_empty() and dep["found"] and not dep["quality_known"]:
			for k in cluster_at(c):
				World.deposits[k]["quality_known"] = true
			_tell_view()


## Every cell of the deposit that `c` belongs to: touching cells (corners count) with the same item.
func cluster_at(c: Vector2i) -> Array:
	if not World.deposits.has(c):
		return []
	var item: String = World.deposits[c]["item"]
	var out: Array = [c]
	var inside := {c: true}
	var i := 0
	while i < out.size():
		for y in range(-1, 2):
			for x in range(-1, 2):
				var to: Vector2i = out[i] + Vector2i(x, y)
				if not inside.has(to) and World.deposits.has(to) and World.deposits[to]["item"] == item:
					inside[to] = true
					out.append(to)
		i += 1
	return out


# ---------------------------------------------------------------- scanning

func _biome_open(b: int) -> bool:
	return b == 0 or (b < BIOME_FLAGS.size() and World.flags.get(BIOME_FLAGS[b], false))


## Item ids that can be searched for now: what lies in the biomes that are open and whose own milestone
## is done. Empty without a scanner.
func scannable() -> Array:
	if not World.flags.get("scanner", false):
		return []
	if _items_count != World.deposits.size():
		_items_count = World.deposits.size()
		_items_by_biome = []
		for b in Defs.biomes.size():
			_items_by_biome.append({})
		for c in World.deposits:
			_items_by_biome[World.biome_at(c)][World.deposits[c]["item"]] = true
	var have := {}
	for b in _items_by_biome.size():
		if _biome_open(b):
			have.merge(_items_by_biome[b])
	var out: Array = []
	for item in ITEM_ORDER:
		if have.erase(item) and _may_search(item):
			out.append(item)
	for item in have:
		if _may_search(item):
			out.append(item)
	return out


## Raw items name the milestone (`scan`) from which the scanner knows them.
func _may_search(item: String) -> bool:
	var m: String = Defs.items.get(item, {}).get("scan", "")
	return m == "" or World.milestones_done.has(m)


## Hand scan around an astronaut. See scan_at.
func scan(astronaut: Object, item: String) -> int:
	if astronaut == null:
		return 0
	return scan_at(Vector2i(astronaut.pos.round()), item)


## Finds every deposit cell of `item` within SCAN_R of `cell`, in the shadow or not, and pings each
## cluster in range (known ones too, so a repeated scan still points the way). Returns how many cells
## were newly found; 0 for items that cannot be searched yet.
func scan_at(cell: Vector2i, item: String) -> int:
	if not scannable().has(item):
		return 0
	var fresh: Array = []
	var near: Array = []
	var r := int(SCAN_R)
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if x * x + y * y > r * r:
				continue
			var c := cell + Vector2i(x, y)
			var dep: Dictionary = World.deposits.get(c, {})
			if dep.is_empty() or dep["item"] != item:
				continue
			near.append(c)
			if not dep["found"]:
				dep["found"] = true
				fresh.append(c)
	near.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - cell).length_squared() < (b - cell).length_squared())
	var pinged := {}
	for c in near:
		if pinged.has(c):
			continue
		for k in cluster_at(c):
			pinged[k] = true
		pings = pings.filter(func(p: Dictionary) -> bool: return p["cell"] != c)
		pings.append({"cell": c, "item": item, "born": Sim.time})
	if not fresh.is_empty():
		_tell_view()
		deposits_found.emit(item, fresh)
	return fresh.size()


func _tell_view() -> void:
	if Sim.main != null and Sim.main.get("view") != null:
		Sim.main.view.things_changed()


# ---------------------------------------------------------------- dishes and radars

func _on_building_changed(b: Building) -> void:
	if b.built and b.cls() == "dish" and not b.data.get("cleared", false):
		b.data["cleared"] = true
		World.reveal(Vector2i(b.centre().round()), float(b.def["params"].get("radius", DISH_R)))


func _is_fluid(item: String) -> bool:
	return item == "water" or item == "crude_oil" or Defs.items.get(item, {}).get("fluid", false)


func _is_deep(b: Building) -> bool:
	return b.def["params"].get("deep", false)


## Items the player can choose between on this radar.
func _choices(b: Building) -> Array:
	var deep := _is_deep(b)
	return scannable().filter(func(i: String) -> bool: return deep or not _is_fluid(i))


## Items this radar is looking for now.
func _wanted(b: Building) -> Array:
	var out := _choices(b)
	if b.data.has("items"):
		out = out.filter(func(i: String) -> bool: return b.data["items"].has(i))
	if _is_deep(b):
		for i in ["water", "crude_oil"]:
			if not out.has(i):
				out.append(i)
	return out


## Deposit cells in this radar's range, nearest first.
func _targets_of(b: Building) -> Dictionary:
	if not _targets.has(b.id):
		var mid := b.centre()
		var home := World.biome_at(b.cell)
		var deep := _is_deep(b)
		var limit := float(b.def["params"].get("radius", RADAR_R))
		var list: Array = []
		for c in World.deposits:
			var d := mid.distance_to(Vector2(c))
			if (World.biome_at(c) == home) if deep else (d <= limit):
				list.append([d, c])
		list.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		_targets[b.id] = {"cells": list, "next": 0}
	return _targets[b.id]


func _reach_of(b: Building) -> float:
	if not _is_deep(b):
		return float(b.def["params"].get("radius", RADAR_R))
	var cells: Array = _targets_of(b)["cells"]
	return cells[-1][0] if not cells.is_empty() else 0.0


func _run_radar(b: Building) -> void:
	if not b.powered or b.remove_marked:
		return
	var wanted := _wanted(b)
	var key := ",".join(wanted)
	if b.data.get("sweep_for", "") != key:
		b.data["sweep_for"] = key
		b.data["sweep"] = 0.0
		b.data["hits"] = 0
		b.data["done"] = false
		if _targets.has(b.id):
			_targets[b.id]["next"] = 0
	if b.data.get("done", false) or wanted.is_empty():
		return
	var deep := _is_deep(b)
	var speed := DEEP_SWEEP_SPEED if deep else SWEEP_SPEED
	var r := float(b.data.get("sweep", 0.0)) + speed * RADAR_EVERY * Sim.TICK
	b.data["sweep"] = r
	var t := _targets_of(b)
	var cells: Array = t["cells"]
	var i: int = t["next"]
	var changed := false
	while i < cells.size() and cells[i][0] <= r:
		var c: Vector2i = cells[i][1]
		i += 1
		var dep: Dictionary = World.deposits.get(c, {})
		if dep.is_empty():
			continue
		if not dep["found"] and wanted.has(dep["item"]):
			changed = true
			var cluster := cluster_at(c)
			if not cluster.any(func(k: Vector2i) -> bool: return World.deposits[k]["found"]):
				b.data["hits"] = int(b.data["hits"]) + 1
			dep["found"] = true
			deposits_found.emit(dep["item"], [c])
		if deep and dep["found"] and not dep["quality_known"]:
			dep["quality_known"] = true
			changed = true
	t["next"] = i
	if changed:
		_tell_view()
	if r >= _reach_of(b):
		b.data["done"] = true
		var hits := int(b.data["hits"])
		if hits > 0:
			World.say("good", "Radar sweep done: %d new deposit%s." % [hits, "" if hits == 1 else "s"], b.cell)


func describe(b: Building) -> String:
	if b.cls() == "dish":
		return "Clears the shadow within %d tiles." % int(b.def["params"].get("radius", DISH_R))
	if b.cls() != "radar":
		return ""
	if not b.built:
		return "Finds deposits once it is built."
	var wanted := _wanted(b)
	if wanted.is_empty():
		return "Nothing chosen to search for."
	var names := ", ".join(wanted.map(func(i: String) -> String: return Defs.item_name(i)))
	if b.data.get("done", false):
		return "Searched for: %s.\nSweep finished." % names
	if not b.powered:
		return "Searching for: %s.\nNo power." % names
	var part := clampf(float(b.data.get("sweep", 0.0)) / maxf(_reach_of(b), 1.0), 0.0, 1.0)
	return "Searching for: %s.\nSweep %d%% done." % [names, int(part * 100.0)]


func actions(b: Building) -> Array:
	if b.cls() != "radar" or not b.built:
		return []
	var out: Array = []
	var wanted := _wanted(b)
	for item in _choices(b):
		if _is_deep(b) and _is_fluid(item):
			continue
		out.append({"id": "item:" + item, "label": ("Skip %s" if wanted.has(item) else "Search %s") % Defs.item_name(item).to_lower()})
	if b.data.has("items"):
		out.append({"id": "all", "label": "Search everything"})
	return out


func do_action(b: Building, id: String) -> void:
	if b.cls() != "radar":
		return
	if id == "all":
		b.data.erase("items")
	elif id.begins_with("item:"):
		var item := id.trim_prefix("item:")
		var items := _wanted(b)
		if items.has(item):
			items.erase(item)
		else:
			items.append(item)
		b.data["items"] = items
	else:
		return
	World.building_changed.emit(b)


# ---------------------------------------------------------------- drawing

func collect_draw(view: WorldView, out: Array) -> void:
	for p in pings:
		var age := Sim.time - float(p["born"])
		if age < RING_TIME and view.is_cell_visible(Vector2(p["cell"])):
			view.add_custom(out, Vector2(p["cell"]), 0.0, _paint_ping.bind(view, p, age), 0.4)


func _paint_ping(ci: CanvasItem, view: WorldView, p: Dictionary, age: float) -> void:
	var mid := view.cell_pos(Vector2(p["cell"]))
	var col: Color = Defs.items.get(p["item"], {}).get("color", Color.WHITE)
	col = col.lightened(0.35)
	# Two rings, one behind the other, flattened to lie on the ground.
	for lag in [0.0, 0.7]:
		var f: float = (age - lag) / (RING_TIME - 0.7)
		if f <= 0.0 or f >= 1.0:
			continue
		var r := Iso.HALF_W * RING_R * (1.0 - (1.0 - f) * (1.0 - f))
		var pts: PackedVector2Array = Art._ellipse(mid, r, r * 0.5, 36)
		pts.append(pts[0])
		ci.draw_polyline(pts, Color(col, 1.0 - f), 7.0)


# ---------------------------------------------------------------- saving

func save_state() -> Dictionary:
	return {"pings": pings.map(func(p: Dictionary) -> Dictionary:
		return {"cell": World.pack(p["cell"]), "item": p["item"], "born": p["born"]})}


## Radar progress lives in each building's data; the sweep picks up from there.
func load_state(d: Dictionary) -> void:
	_forget()
	for p in d.get("pings", []):
		pings.append({"cell": World.unpack(p["cell"]), "item": p["item"], "born": float(p["born"])})
