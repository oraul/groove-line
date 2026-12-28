extends Node
## System "power": generators, batteries, poles and switches. It decides Building.powered; the machines
## system slows down whatever is not powered. Nothing here runs until World.flags has "power_grid".
## When that flag comes with a milestone the supply from the landing lasts GRACE seconds longer, so there is
## time to build a grid; it ends early once a generator runs and everything is connected.
##
## NETWORKS. Nodes are poles, switches that are on, generators and batteries. Distances are counted in
## cells along the longer axis (1 = touching), so a range is a square of cells, a diamond on screen.
##   Two poles join when they are within `link` of each other (the shorter of the two links counts).
##   A pole joins a generator or battery within its `range`. Generators and batteries act as poles of
##   range SOURCE_RANGE themselves, but have no link.
##   A consumer (any building with def.power > 0) uses the nearest node that reaches it, preferring a
##   network that has a generator or battery. Consumers never join two networks together.
## Networks are rebuilt only when a node or consumer appears, disappears or is switched.
##
## BALANCE, once every PERIOD seconds. Fuel is burned only while something needs it, free generators go
## first. Batteries fill from what is left over and drain when generators fall short. If demand still
## does not fit, the newest consumers lose power first.
##
## FUEL. A generator keeps its fuel in b.inv. World.accepts() only lets a built, recipe-less building
## take what is in b.wants, so each balance tops b.wants up until inv + wants reaches FUEL_BUFFER for
## every fuel it can burn. Belts, pipes and astronauts then deliver through World.insert() as usual.
##
## State kept in Building.data:
##   fuel, burn   generators: the fuel now burning and the seconds left of that unit
##   running      generators: burning since the last balance
##   charge       batteries: energy stored (power units x seconds)
##   flow         batteries: change per second since the last balance
##   on           switches: false when switched off

const Words := preload("res://src/systems/production/words.gd")
const Marks := preload("res://src/systems/production/marks.gd")

const PERIOD := 1.0
const GRACE := 420.0
const SOURCE_RANGE := 3
const FUEL_BUFFER := 8
const ALERT_EVERY := 60.0
const EPS := 1e-6
## Width of the squares used to look up nearby nodes.
const BUCKET := 8

## The HUD sets this while the player places poles or powered buildings.
var show_ranges := false

## Each: {gens, batteries, consumers, poles: Array[Building], gen, use, need: float}
var _nets: Array = []
var _net_of: Dictionary = {}
var _consumers: Array[Building] = []
var _known: Dictionary = {}
## Building id -> [Building] poles its wires run to; each wire is stored once.
var _wires: Dictionary = {}
## Building id -> the pole, generator or battery a consumer is fed from.
var _feeds: Dictionary = {}
var _dirty := true
var _since := 0.0
var _last_alert := -1e9
var _was_on := false
## Seconds the first supply still lasts.
var _grace := 0.0


## Whether night and dust storms weaken solar panels. Tests of the grid alone switch it off.
var use_weather: bool = true

func _ready() -> void:
	World.building_changed.connect(_on_changed)
	World.building_removed.connect(_on_removed)
	# A turned building covers other cells, which may be in or out of reach of a pole.
	World.building_moved.connect(_on_removed)
	World.world_reset.connect(_on_reset)
	_listen.call_deferred()


func _listen() -> void:
	var progress := Sim.sys("progress")
	if progress != null and progress.has_signal("milestone_bought"):
		progress.connect("milestone_bought", _on_milestone)


func _on_milestone(id: String) -> void:
	if Defs.milestones.get(id, {}).get("flags", []).has("power_grid"):
		_grace = GRACE
		_was_on = false
		World.say("power", "The first supply runs out in %d minutes. Build generators and poles." % int(GRACE / 60.0), World.start_cell)


func _on_reset() -> void:
	_dirty = true
	_since = 0.0
	_last_alert = -1e9
	_was_on = false
	_grace = 0.0
	_known.clear(); _nets.clear(); _net_of.clear(); _consumers.clear(); _wires.clear(); _feeds.clear()


func _on_changed(b: Building) -> void:
	if b.built and not _known.has(b.id) and _matters(b):
		_dirty = true


func _on_removed(b: Building) -> void:
	if _known.has(b.id):
		_dirty = true


func save_state() -> Dictionary:
	return {"since": _since, "last_alert": maxf(_last_alert, -1000.0), "grace": _grace}


func load_state(d: Dictionary) -> void:
	_since = float(d.get("since", 0.0))
	_last_alert = float(d.get("last_alert", -1000.0))
	_grace = float(d.get("grace", 0.0))
	_dirty = true


func _is_pole(b: Building) -> bool:
	return b.cls() == "pole" or b.cls() == "switch"


func _is_source(b: Building) -> bool:
	return b.cls() == "generator" or b.cls() == "battery"


func _is_consumer(b: Building) -> bool:
	return float(b.def.get("power", 0.0)) > 0.0 and not _is_pole(b) and not _is_source(b)


func _matters(b: Building) -> bool:
	return _is_pole(b) or _is_source(b) or _is_consumer(b)


func _is_on(b: Building) -> bool:
	return b.cls() != "switch" or bool(b.data.get("on", true))


func grid_active() -> bool:
	return bool(World.flags.get("power_grid", false)) and _grace <= 0.0


# ---------------------------------------------------------------- networks

func _param(b: Building, key: String, fallback: int) -> int:
	return int(b.def["params"].get(key, fallback))


## Cells a node powers around itself.
func range_of(b: Building) -> int:
	return SOURCE_RANGE if _is_source(b) else _param(b, "range", 3)


## Distance in cells between two footprints along the longer axis; 1 when they touch.
func gap(a: Building, b: Building) -> int:
	var sa := Iso.footprint(a.size(), a.facing)
	var sb := Iso.footprint(b.size(), b.facing)
	var dx := maxi(b.cell.x - (a.cell.x + sa.x - 1), a.cell.x - (b.cell.x + sb.x - 1))
	var dy := maxi(b.cell.y - (a.cell.y + sa.y - 1), a.cell.y - (b.cell.y + sb.y - 1))
	return maxi(0, maxi(dx, dy))


func _bucket(c: Vector2i) -> Vector2i:
	return Vector2i(c.x / BUCKET, c.y / BUCKET)


## Nodes whose origin bucket touches the footprint of `b` grown by `reach` cells.
func _near(buckets: Dictionary, b: Building, reach: int) -> Array:
	var out: Array = []
	var lo := _bucket((b.cell - Vector2i(reach, reach)).max(Vector2i.ZERO))
	var hi := _bucket(b.cell + Iso.footprint(b.size(), b.facing) + Vector2i(reach, reach))
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			out.append_array(buckets.get(Vector2i(x, y), []))
	return out


func _find(parent: Dictionary, id: int) -> int:
	while parent[id] != id:
		parent[id] = parent[parent[id]]
		id = parent[id]
	return id


func _join(parent: Dictionary, a: int, b: int) -> bool:
	a = _find(parent, a)
	b = _find(parent, b)
	parent[b] = a
	return a != b


func _rebuild() -> void:
	_dirty = false
	_nets.clear(); _net_of.clear(); _consumers.clear(); _wires.clear(); _feeds.clear(); _known.clear()
	var nodes: Array[Building] = []
	var parent := {}
	var buckets := {}
	var max_link := 1
	var max_range := SOURCE_RANGE
	var max_size := 1
	for id in World.buildings:
		var b: Building = World.buildings[id]
		if not b.built or not _matters(b):
			continue
		_known[b.id] = true
		if _is_consumer(b):
			_consumers.append(b)
		elif _is_on(b):
			nodes.append(b)
			parent[b.id] = b.id
			var k := _bucket(b.cell)
			if not buckets.has(k):
				buckets[k] = []
			buckets[k].append(b)
			max_range = maxi(max_range, range_of(b))
			max_size = maxi(max_size, maxi(b.size().x, b.size().y))
			if _is_pole(b):
				max_link = maxi(max_link, _param(b, "link", 6))
	# Pole to pole, shortest first, so that wires form a tidy tree instead of a web.
	var pairs: Array = []
	for a in nodes:
		if not _is_pole(a):
			continue
		var link := _param(a, "link", 6)
		for n in _near(buckets, a, link + max_size):
			if n.id > a.id and _is_pole(n):
				var d := gap(a, n)
				if d <= mini(link, _param(n, "link", 6)):
					pairs.append([(a.centre() - n.centre()).length_squared(), a, n])
	pairs.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for p in pairs:
		if _join(parent, p[1].id, p[2].id):
			if not _wires.has(p[1].id): _wires[p[1].id] = []
			if not _wires.has(p[2].id): _wires[p[2].id] = []
			_wires[p[1].id].append([p[1], p[2]])
			_wires[p[2].id].append([p[1], p[2]])
	for a in nodes:
		if _is_source(a):
			for n in _near(buckets, a, max_range + max_size):
				if n != a and gap(a, n) <= range_of(n):
					_join(parent, a.id, n.id)
	var net_at := {}
	for n in nodes:
		var root := _find(parent, n.id)
		if not net_at.has(root):
			net_at[root] = {"gens": [], "batteries": [], "consumers": [], "poles": [], "gen": 0.0, "use": 0.0, "need": 0.0}
			_nets.append(net_at[root])
		var net: Dictionary = net_at[root]
		_net_of[n.id] = net
		net["poles" if _is_pole(n) else ("gens" if n.cls() == "generator" else "batteries")].append(n)
	for c in _consumers:
		var best: Building = null
		var best_score := 1 << 30
		for n in _near(buckets, c, max_range + max_size):
			var d := gap(c, n)
			if d > range_of(n):
				continue
			var net: Dictionary = _net_of[n.id]
			var score := d + (0 if not net["gens"].is_empty() or not net["batteries"].is_empty() else 10000)
			if score < best_score:
				best_score = score; best = n
		if best != null:
			_feeds[c.id] = best
			_net_of[c.id] = _net_of[best.id]
			_net_of[c.id]["consumers"].append(c)


# ---------------------------------------------------------------- balance

func tick(dt: float) -> void:
	if _grace > 0.0:
		_use_grace(dt)
	if not grid_active():
		if _was_on:
			_was_on = false
			for b in _consumers:
				b.powered = true
		return
	_since += dt
	if _dirty or not _was_on or _since >= PERIOD - EPS:
		_update()


## Counts down the first supply.
func _use_grace(dt: float) -> void:
	var before := _grace
	_grace -= dt
	if fmod(before, 5.0) < dt:
		if _dirty:
			_rebuild()
		for net in _nets:
			for g in net["gens"]:
				_top_up(g)
		var ready := not _consumers.is_empty() and _consumers.all(func(b: Building) -> bool:
			return _net_of.has(b.id) and _net_of[b.id]["gens"].any(_has_fuel))
		if ready:
			_grace = 0.0
	if before > 60.0 and _grace <= 60.0:
		World.say("power", "The first supply runs out in one minute.", World.start_cell)


## One balance: settles the time since the last one, then decides who has power from now on.
func _update() -> void:
	_was_on = true
	if _dirty:
		_rebuild()
	for net in _nets:
		_settle(net, _since)
	_since = 0.0
	for b in _consumers:
		if not _net_of.has(b.id):
			b.powered = false
	for net in _nets:
		_balance(net)


## Burns fuel and moves battery charge for the time that has passed at the last decided rates.
func _settle(net: Dictionary, t: float) -> void:
	for g in net["gens"]:
		if g.data.get("running", false):
			_burn(g, t)
	for bat in net["batteries"]:
		var flow: float = bat.data.get("flow", 0.0)
		if flow != 0.0:
			bat.data["charge"] = clampf(charge_of(bat) + flow * t, 0.0, store_of(bat))


func _fuels(g: Building) -> Dictionary:
	return g.def["params"].get("fuel", {})


func _burn(g: Building, t: float) -> void:
	var left: float = float(g.data.get("burn", 0.0)) - t
	while left < -EPS and _light(g):
		left += float(_fuels(g)[g.data["fuel"]])
	g.data["burn"] = maxf(0.0, left)


## Takes one unit of fuel out of the buffer. Returns false when there is none.
func _light(g: Building) -> bool:
	for k in _fuels(g):
		if int(g.inv.get(k, 0)) > 0 and float(_fuels(g)[k]) > 0.0:
			World.take(g, k, 1)
			_count_fuel(k)
			g.data["fuel"] = k
			return true
	return false


## For the production page.
func _count_fuel(item: String) -> void:
	var stats := Sim.sys("stats")
	if stats != null:
		stats.note_used(item, 1)


func _has_fuel(g: Building) -> bool:
	if _fuels(g).is_empty() or float(g.data.get("burn", 0.0)) > EPS:
		return true
	for k in _fuels(g):
		if int(g.inv.get(k, 0)) > 0:
			return true
	return false


func _top_up(g: Building) -> void:
	for k in _fuels(g):
		var target := maxi(FUEL_BUFFER, ceili(3.0 * PERIOD / maxf(0.01, float(_fuels(g)[k]))))
		var short := target - int(g.inv.get(k, 0)) - int(g.wants.get(k, 0))
		if short > 0:
			g.wants[k] = int(g.wants.get(k, 0)) + short


func charge_of(b: Building) -> float:
	return float(b.data.get("charge", 0.0))


func store_of(b: Building) -> float:
	return float(b.def["params"].get("store", 0.0))


## Power a consumer asks for right now.
func _demand(b: Building) -> float:
	if b.cls() == "machine" or b.cls() == "miner":
		var machines := Sim.sys("machines")
		if machines != null:
			return machines.draw_of(b)
	return float(b.def.get("power", 0.0))


func _balance(net: Dictionary) -> void:
	var weather: Node = Sim.sys("weather") if use_weather else null
	var free := 0.0
	var gen := 0.0
	for g in net["gens"]:
		_top_up(g)
		if _has_fuel(g):
			if _fuels(g).is_empty():
				var sun: float = float(g.def.get("gen", 0.0)) * (weather.solar_factor() if weather != null else 1.0)
				gen += sun
				free += sun
			else:
				gen += float(g.def.get("gen", 0.0))
	var need := 0.0
	var asks: Array = []
	for c in net["consumers"]:
		var d := _demand(c)
		need += d
		asks.append([c, d])
	var stored := 0.0
	for bat in net["batteries"]:
		stored += charge_of(bat)
	var supply := gen + stored / PERIOD
	# Idle consumers stay lit as long as the network has any power at all.
	for a in asks:
		a[0].powered = supply > EPS
	var use := need
	if need > supply + EPS:
		asks.sort_custom(func(x: Array, y: Array) -> bool: return x[0].id > y[0].id)
		var cut: Building = null
		for a in asks:
			if use <= supply + EPS:
				break
			if a[1] > 0.0:
				a[0].powered = false
				use -= a[1]
				if cut == null:
					cut = a[0]
		use = maxf(0.0, use)
		if cut != null and (not net["gens"].is_empty() or not net["batteries"].is_empty()) and Sim.time - _last_alert >= ALERT_EVERY:
			_last_alert = Sim.time
			World.say("power", "Not enough power. Some machines are running slowly.", cut.cell)
	net["gen"] = gen
	net["need"] = need
	net["use"] = use
	# Batteries: fill only when everyone is served, so a shortage does not flicker on and off.
	var flow := 0.0
	if use > gen:
		flow = gen - use
	elif need <= gen:
		flow = gen - use
	flow = _share(net["batteries"], flow)
	# Light only as many fuel generators as the load calls for.
	var wanted := use + flow - free
	for g in net["gens"]:
		if _fuels(g).is_empty():
			g.data["running"] = true
			continue
		var on: bool = wanted > EPS and _has_fuel(g)
		g.data["running"] = on
		if on:
			wanted -= float(g.def.get("gen", 0.0))


## Splits a charge (+) or drain (-) per second over the batteries. Returns how much they took.
func _share(batteries: Array, flow: float) -> float:
	var left := flow
	for bat in batteries:
		var part := 0.0
		if left > 0.0:
			part = minf(left, (store_of(bat) - charge_of(bat)) / PERIOD)
		elif left < 0.0:
			part = maxf(left, -charge_of(bat) / PERIOD)
		bat.data["flow"] = part
		left -= part
	return flow - left


## Where to put the next pole so that power gets to a building: the free cell within reach of a fed network that
## comes closest to it. (-1, -1) when no generator stands or nothing is free.
func pole_spot(b: Building, pole: String) -> Vector2i:
	_catch_up()
	var params: Dictionary = Defs.buildings[pole]["params"]
	var link := int(params.get("link", 6))
	var from: Building = null
	var near := 1 << 30
	for net in _nets:
		if net["gens"].is_empty():
			continue
		for n in net["gens"] + net["poles"]:
			var d := gap(n, b)
			if d < near:
				near = d
				from = n
	var best := Vector2i(-1, -1)
	if from == null:
		return best
	# A pole reaches a generator with its own range, another pole with the shorter link.
	var reach := mini(link, _param(from, "link", 6)) if _is_pole(from) else maxi(int(params.get("range", 3)), SOURCE_RANGE)
	var size := Iso.footprint(from.size(), from.facing)
	var score := 1e9
	for y in range(-reach, size.y + reach):
		for x in range(-reach, size.x + reach):
			var c := from.cell + Vector2i(x, y)
			var away := Vector2(c).distance_to(b.centre())
			if away >= score or World.deposits.get(c, {}).get("found", false) or not World.can_place(pole, c)["ok"]:
				continue
			score = away
			best = c
	return best


## Totals over all networks: power available, power used, energy stored; `need` is what is asked for.
func summary() -> Dictionary:
	var s := {"gen": 0.0, "use": 0.0, "stored": 0.0, "need": 0.0}
	if not grid_active():
		return s
	_catch_up()
	for net in _nets:
		s["gen"] += net["gen"]
		s["use"] += net["use"]
		s["need"] += net["need"]
		for bat in net["batteries"]:
			s["stored"] += charge_of(bat)
	return s


## Brings the numbers up to date after a change, also while the game is paused and no tick comes.
func _catch_up() -> void:
	if _dirty:
		_update()


# ---------------------------------------------------------------- words for the HUD

func describe(b: Building) -> String:
	if not b.built or not (_is_pole(b) or _is_source(b)):
		return ""
	if not grid_active():
		return "Power is not in use yet." if _grace <= 0.0 else "The first supply lasts another %d:%02d." % [int(_grace) / 60, int(_grace) % 60]
	_catch_up()
	var net: Dictionary = _net_of.get(b.id, {})
	var used := "%s of %s power used." % [Words.number(net.get("use", 0.0)), Words.number(net.get("gen", 0.0))]
	if b.cls() == "battery":
		var flow: float = b.data.get("flow", 0.0)
		var what := "Charging." if flow > EPS else ("Draining." if flow < -EPS else "")
		return ("Stored %s of %s. %s" % [Words.number(charge_of(b)), Words.number(store_of(b)), what]).strip_edges()
	if b.cls() == "generator":
		var fuels := _fuels(b)
		if fuels.is_empty():
			return "Making power. " + used
		if not _has_fuel(b):
			return "Out of fuel. Needs %s." % " or ".join(fuels.keys().map(Words.many))
		if not b.data.get("running", false):
			return "Standing by. " + used
		return "Burning %s. %s" % [Words.many(_burning(b)), used]
	if not _is_on(b):
		return "Switched off."
	var n: int = net.get("consumers", []).size()
	var joined := "%d %s connected." % [n, "building" if n == 1 else "buildings"]
	if net.get("gens", []).is_empty() and net.get("batteries", []).is_empty():
		return "No generator connected. " + joined
	return used + " " + joined


## The state for the card, as machines.status().
func status(b: Building) -> Dictionary:
	if b.cls() != "generator" or not b.built or not grid_active():
		return {}
	var out := {"text": "Making power", "kind": "good", "why": "", "cause": null, "sheet": "", "label": ""}
	if not _has_fuel(b):
		out.merge({"text": "Stopped: out of fuel", "kind": "bad"}, true)
	elif not _fuels(b).is_empty() and not b.data.get("running", false):
		out["text"] = "Standing by"
	return out


func _burning(g: Building) -> String:
	if float(g.data.get("burn", 0.0)) > EPS and _fuels(g).has(g.data.get("fuel", "")):
		return g.data["fuel"]
	for k in _fuels(g):
		if int(g.inv.get(k, 0)) > 0:
			return k
	return _fuels(g).keys()[0]


func actions(b: Building) -> Array:
	if b.cls() != "switch" or not b.built:
		return []
	return [{"id": "toggle", "label": "Switch off" if _is_on(b) else "Switch on"}]


func do_action(b: Building, id: String) -> void:
	if id == "toggle" and b.cls() == "switch":
		set_on(b, not _is_on(b))


func set_on(b: Building, on: bool) -> void:
	if b.cls() != "switch" or _is_on(b) == on:
		return
	b.data["on"] = on
	_dirty = true
	World.building_changed.emit(b)


# ---------------------------------------------------------------- drawing

func collect_draw(view: WorldView, out: Array) -> void:
	var wires: Array = []
	var bolts: Array = []
	var drops: Array = []
	var grid := grid_active()
	if grid:
		_catch_up()
	elif _dirty:
		_rebuild()
	var drawn := {}
	for b in view.visible_buildings:
		if _is_pole(b):
			if b.def.get("sprite", "") == "":
				view.add_custom(out, b.centre(), float(b.level), _paint_pole.bind(view, b))
			for w in _wires.get(b.id, []):
				var key := Vector2i(w[0].id, w[1].id)
				if not drawn.has(key):
					drawn[key] = true
					wires.append(w)
		elif grid and b.built and _feeds.has(b.id) and is_instance_valid(_feeds[b.id]):
			drops.append([_feeds[b.id], b])
		if show_ranges and (_is_pole(b) or _is_source(b)):
			view.add_custom(out, Vector2.ZERO, 0.0, _paint_range.bind(view, b), -5000.0)
		# The machines system marks its own buildings.
		if grid and b.built and not b.powered and b.cls() != "machine" and b.cls() != "miner" and _is_consumer(b):
			bolts.append(b)
	if not wires.is_empty() or not drops.is_empty():
		view.add_custom(out, Vector2.ZERO, 0.0, _paint_wires.bind(view, wires, drops), 4000.0)
	if not bolts.is_empty():
		view.add_sign(_paint_bolts.bind(view, bolts))


func _pole_height(b: Building) -> float:
	if b.def.get("sprite", "") == "":
		return -110.0 if _param(b, "link", 6) > 10 else -78.0
	return 0.0


func _pole_top(view: WorldView, b: Building) -> Vector2:
	var up := _pole_height(b)
	if up == 0.0:
		up = Marks.top_of(b, view.rot) + 6.0
	return view.cell_pos(b.centre(), float(b.level)) + Vector2(0, up)


## A plain pole for definitions without a picture.
func _paint_pole(ci: CanvasItem, view: WorldView, b: Building) -> void:
	var a := 1.0 if b.built else 0.45
	var p := view.cell_pos(b.centre(), float(b.level))
	var top := _pole_top(view, b)
	var body := Color(0.62, 0.65, 0.7, a) if not b.remove_marked else Color(1.0, 0.45, 0.4, 0.75)
	ci.draw_colored_polygon(Art._ellipse(p, 15, 7.5), Color(0, 0, 0, 0.25))
	ci.draw_colored_polygon(Art._ellipse(p + Vector2(0, -3), 11, 5.5), body.darkened(0.3))
	ci.draw_line(p + Vector2(0, -3), top, body.darkened(0.2), 7.0)
	ci.draw_line(p + Vector2(-1.5, -3), top + Vector2(-1.5, 0), body.lightened(0.25), 2.5)
	ci.draw_line(top + Vector2(-15, 5), top + Vector2(15, 5), body, 5.0)
	ci.draw_circle(top, 5.0, Color(0.95, 0.75, 0.3, a))
	if b.cls() == "switch":
		ci.draw_rect(Rect2(p + Vector2(-9, -44), Vector2(18, 20)), Color(0.2, 0.2, 0.24, a))
		ci.draw_circle(p + Vector2(0, -34), 5.0, Color(0.45, 0.9, 0.5, a) if _is_on(b) else Color(0.9, 0.35, 0.3, a))


## Where a building takes its power: a small post at the left or right tip of its footprint as seen now, on the
## side of the pole that feeds it. Those two tips are never hidden behind the building itself.
func _power_point(view: WorldView, b: Building, from: Vector2) -> Vector2:
	var half := Vector2(Iso.footprint(b.size(), b.facing)) * 0.5 * 0.92
	var mid := b.centre()
	var left := Vector2.INF
	var right := -Vector2.INF
	for k in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var q := view.cell_pos(mid + half * k, float(b.level))
		if q.x < left.x:
			left = q
		if q.x > right.x:
			right = q
	return left if from.x < (left.x + right.x) * 0.5 else right


## A thinner wire from the pole down to the power point of each building it feeds, dull while that building gets
## no power.
func _paint_drops(ci: CanvasItem, view: WorldView, list: Array) -> void:
	for w in list:
		var a := _pole_top(view, w[0])
		var foot := _power_point(view, w[1], a)
		var c := foot + Vector2(0, -24)
		var on: bool = w[1].powered
		ci.draw_colored_polygon(Art._ellipse(foot, 7, 3.5), Color(0, 0, 0, 0.25))
		ci.draw_line(foot, c, Color(0.45, 0.36, 0.2), 4.0)
		ci.draw_line(foot + Vector2(-1, 0), c + Vector2(-1, 0), Color(0.85, 0.68, 0.35), 1.5)
		ci.draw_circle(c, 5.0, Color(0.2, 0.17, 0.18))
		ci.draw_circle(c, 3.6, Color(1.0, 0.82, 0.35) if on else Color(0.75, 0.3, 0.26))
		var sag := 4.0 + a.distance_to(c) * 0.05
		var pts := PackedVector2Array()
		for i in 7:
			var t := i / 6.0
			pts.append(a.lerp(c, t) + Vector2(0, sag * 4.0 * t * (1.0 - t)))
		var col := Color(0.1, 0.08, 0.1, 0.75) if on else Color(0.55, 0.2, 0.18, 0.75)
		ci.draw_polyline(pts, col, clampf(1.4 / view.zoom, 1.4, 3.0), true)


func _paint_wires(ci: CanvasItem, view: WorldView, list: Array, drops: Array = []) -> void:
	_paint_drops(ci, view, drops)
	for w in list:
		var a := _pole_top(view, w[0])
		var c := _pole_top(view, w[1])
		var sag := 6.0 + a.distance_to(c) * 0.07
		var pts := PackedVector2Array()
		for i in 9:
			var t := i / 8.0
			pts.append(a.lerp(c, t) + Vector2(0, sag * 4.0 * t * (1.0 - t)))
		ci.draw_polyline(pts, Color(0.1, 0.08, 0.1, 0.85), clampf(2.0 / view.zoom, 2.0, 4.0), true)


func _paint_range(ci: CanvasItem, view: WorldView, b: Building) -> void:
	var r := range_of(b) + 0.5
	var lo := Vector2(b.cell) - Vector2(r, r)
	var hi := Vector2(b.cell + Iso.footprint(b.size(), b.facing) - Vector2i.ONE) + Vector2(r, r)
	var pts := PackedVector2Array()
	for c in [lo, Vector2(hi.x, lo.y), hi, Vector2(lo.x, hi.y)]:
		pts.append(view.cell_pos(c, float(b.level)))
	var col := Color(0.6, 0.85, 1.0) if _is_on(b) else Color(0.7, 0.7, 0.7)
	ci.draw_colored_polygon(pts, Color(col, 0.13))
	pts.append(pts[0])
	ci.draw_polyline(pts, Color(col, 0.45), 2.0)


func _paint_bolts(ci: CanvasItem, view: WorldView, list: Array) -> void:
	var s := Marks.scale_for(view.zoom)
	var pulse := 0.5 + 0.5 * sin(view.clock * 4.0)
	for b in list:
		Marks.bolt(ci, view.cell_pos(b.centre(), float(b.level)) + Vector2(0, Marks.top_of(b, view.rot) - 16.0 * s), s, pulse)
