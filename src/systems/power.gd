extends Node
## System "power": generators, batteries, cables, junction boxes and switches. It decides Building.powered; the machines
## system slows down whatever is not powered. Nothing here runs until World.flags has "power_grid".
## When that flag comes with a milestone the supply from the landing lasts GRACE seconds longer, so there is
## time to build a grid; it ends early once a generator runs and everything is connected.
##
## NETWORKS. A building has power only when a cable reaches it. The player lays cables in the ground, one line with two
## ends each. A cable splits only at a junction box and never crosses another. All cables and boxes that hang together,
## with the generators and batteries they end at, are one network, and what its generators make is added up. What uses
## power and passes it on to nothing else is a consumer. The rules of joining are in power/grid.gd. `def.power` and
## `def.gen` are watts. Networks are worked out again only when a piece appears, disappears or is switched.
##
## For others: way_to(b), unserved(), apart() and lay(line) find and lay the cable a building lacks (coach, tests); net_line(b) says
## how the network of a building does; is_end(b) whether a piece of cable can be laid on from.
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
##   sides, tie   cables: what they are joined to, see power/grid.gd
##   fuel, burn   generators: the fuel now burning and the seconds left of that unit
##   running      generators: burning since the last balance
##   charge       batteries: energy stored (power units x seconds)
##   flow         batteries: change per second since the last balance
##   on           switches: false when switched off

const Words := preload("res://src/systems/production/words.gd")
const Marks := preload("res://src/systems/production/marks.gd")

const PERIOD := 1.0
const GRACE := 420.0
const FUEL_BUFFER := 8
const ALERT_EVERY := 60.0
const EPS := 1e-6
const Grid := preload("res://src/systems/power/grid.gd")
const Painter := preload("res://src/systems/power/painter.gd")
const OldPoles := preload("res://src/systems/power/old_poles.gd")
const NONE := Vector2i(-1, -1)

var grid := Grid.new()
## See Grid.networks().
var _nets: Array = []
var _net_of: Dictionary = {}
var _consumers: Array = []
var _known: Dictionary = {}
var _dirty := true
var _since := 0.0
var _last_alert := -1e9
var _was_on := false
## Seconds the first supply still lasts.
var _grace := 0.0
## The save that was read in is from the time of the power poles.
var _old_save := false


## Whether night and dust storms weaken solar panels. Tests of the grid alone switch it off.
var use_weather: bool = true

func _ready() -> void:
	World.building_added.connect(_on_added)
	World.building_changed.connect(_on_changed)
	World.building_removed.connect(_on_removed)
	# A turned building covers other cells, which may touch another cable.
	World.building_moved.connect(_on_moved)
	World.world_reset.connect(_on_reset)
	World.world_loaded.connect(_on_loaded)
	_listen.call_deferred()


func _listen() -> void:
	var progress := Sim.sys("progress")
	if progress != null and progress.has_signal("milestone_bought"):
		progress.connect("milestone_bought", _on_milestone)


func _on_milestone(id: String) -> void:
	if Defs.milestones.get(id, {}).get("flags", []).has("power_grid"):
		_grace = GRACE
		_was_on = false
		World.say("power", "The first supply runs out in %d minutes. Build a generator and lay cables." % int(GRACE / 60.0), World.start_cell)


func _on_reset() -> void:
	_dirty = true
	_since = 0.0
	_last_alert = -1e9
	_was_on = false
	_grace = 0.0
	_old_save = false
	_known.clear(); _nets.clear(); _net_of.clear(); _consumers.clear()
	grid.reset()


func _on_added(b: Building) -> void:
	if Grid.matters(b):
		grid.added(b)
		_dirty = true


func _on_changed(b: Building) -> void:
	if b.built and not _known.has(b.id) and Grid.matters(b):
		_dirty = true


func _on_removed(b: Building) -> void:
	if Grid.matters(b):
		grid.removed(b)
		_dirty = true


func _on_moved(b: Building) -> void:
	if Grid.matters(b):
		grid.stale()
		_dirty = true


## A colony from the time of the power poles gets its cables laid for it, once.
func _on_loaded() -> void:
	_dirty = true
	grid.stale()
	if not _old_save:
		return
	_old_save = false
	if not World.flags.get("power_grid", false):
		return
	var left: int = OldPoles.replace(self)
	if left < 0:
		return
	var text := "Power runs through cables in the ground now. Yours have been laid for you."
	if left > 0:
		_grace = GRACE
		text += " %d %s still without one. Everything has power for another %d minutes." % [left, "building is" if left == 1 else "buildings are", int(GRACE / 60.0)]
	World.say("power", text, World.start_cell)


func save_state() -> Dictionary:
	return {"since": _since, "last_alert": maxf(_last_alert, -1000.0), "grace": _grace, "cables": true}


func load_state(d: Dictionary) -> void:
	_since = float(d.get("since", 0.0))
	_last_alert = float(d.get("last_alert", -1000.0))
	_grace = float(d.get("grace", 0.0))
	_old_save = not d.get("cables", false)
	_dirty = true


func grid_active() -> bool:
	return bool(World.flags.get("power_grid", false)) and _grace <= 0.0


# ---------------------------------------------------------------- networks

func _rebuild() -> void:
	_dirty = false
	_known.clear()
	for id in World.buildings:
		var b: Building = World.buildings[id]
		if b.built and Grid.matters(b):
			_known[b.id] = true
	var made: Dictionary = grid.networks()
	_nets = made["nets"]
	_net_of = made["of"]
	_consumers = made["users"]


## Whether a piece of cable is an open end, which can be laid on from.
func is_end(b: Building) -> bool:
	return Grid.is_cable(b) and Grid.is_open(b)


## The buildings that use power and are on no network with a generator, plans included.
func unserved() -> Array:
	return grid.unserved()


## Generators that work apart from the largest network, plans included.
func apart() -> Array:
	return grid.apart()


## How to bring power to a building, see Grid.way_to(). `cable` is the piece in hand.
func way_to(b: Building, cable: String = "cable") -> Dictionary:
	return grid.way_to(b, cable)


## Lays a line of cable from belts.plan_route(). Returns the pieces.
func lay(line: Array, instant: bool = false) -> Array:
	return Grid.lay(line, instant)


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


## Watts a generator can make right now: nothing without fuel, less from the sun at night.
func watts_of(g: Building) -> float:
	if not _has_fuel(g):
		return 0.0
	var weather: Node = Sim.sys("weather") if use_weather and _fuels(g).is_empty() else null
	return float(g.def.get("gen", 0.0)) * (weather.solar_factor() if weather != null else 1.0)


func _balance(net: Dictionary) -> void:
	var free := 0.0
	var gen := 0.0
	for g in net["gens"]:
		_top_up(g)
		if _has_fuel(g):
			if _fuels(g).is_empty():
				free += watts_of(g)
			gen += watts_of(g)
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
	if not _dirty:
		return
	if grid_active():
		_update()
	else:
		_rebuild()


# ---------------------------------------------------------------- words for the HUD

func describe(b: Building) -> String:
	if not b.built or not Grid.matters(b) or not World.flags.get("power_grid", false):
		return "Power is not in use yet." if b.built and (Grid.is_source(b) or Grid.is_box(b)) else ""
	_catch_up()
	var lines: Array = []
	if Grid.is_consumer(b):
		lines = ["Uses %s." % Words.watts(b.def["power"]) if _net_of.has(b.id) else "Uses %s. No cable reaches this." % Words.watts(b.def["power"])]
	elif Grid.is_source(b):
		lines = [_about_source(b)]
	elif not Grid.is_on(b):
		return "Switched off."
	lines.append(net_line(b))
	if _grace > 0.0 and not Grid.is_cable(b):
		lines.append("The first supply lasts another %d:%02d." % [int(_grace) / 60, int(_grace) % 60])
	return "\n".join(lines.filter(func(l: String) -> bool: return l != ""))


func _about_source(b: Building) -> String:
	if b.cls() == "battery":
		var flow: float = b.data.get("flow", 0.0)
		var what := "Charging." if flow > EPS else ("Draining." if flow < -EPS else "")
		return ("Stored %s of %s. %s" % [Words.number(charge_of(b)), Words.number(store_of(b)), what]).strip_edges()
	var fuels := _fuels(b)
	if fuels.is_empty():
		return "Makes %s now." % Words.watts(watts_of(b))
	if not _has_fuel(b):
		return "Makes %s. Out of fuel, needs %s." % [Words.watts(b.def.get("gen", 0.0)), " or ".join(fuels.keys().map(Words.many))]
	if not b.data.get("running", false):
		return "Makes %s. Standing by." % Words.watts(b.def.get("gen", 0.0))
	return "Makes %s. Burning %s." % [Words.watts(b.def.get("gen", 0.0)), Words.many(_burning(b))]


## How the network of a building does: what its generators make, what it uses and whether that is enough. "" without one.
func net_line(b: Building) -> String:
	_catch_up()
	var net: Dictionary = _net_of.get(b.id, {})
	if net.is_empty():
		return ""
	var users: int = net["consumers"].size()
	if net["cables"].is_empty() and net["poles"].is_empty():
		return "No cable leads away from it."
	if net["gens"].is_empty() and net["batteries"].is_empty():
		return "No power plant is on this cable." if Grid.is_consumer(b) or users == 0 else "%d %s joined, but no power plant." % [users, "machine" if users == 1 else "machines"]
	var made := 0.0
	for g in net["gens"]:
		made += watts_of(g)
	var asked := 0.0
	var most := 0.0
	for c in net["consumers"]:
		asked += _demand(c)
		most += float(c.def["power"])
	var plants: int = net["gens"].size()
	var s := "Whole network: %s %s %s, %d %s %s %s." % ["1 power plant" if plants == 1 else "%d power plants" % plants, "makes" if plants == 1 else "make",
		Words.watts(made), users, "machine" if users == 1 else "machines", "uses" if users == 1 else "use", Words.watts(asked)]
	if most > asked + EPS:
		s = s.trim_suffix(".") + " now and %s at full work." % Words.watts(most)
	if asked <= made + EPS:
		return s + " That is enough."
	if net["batteries"].any(func(bat: Building) -> bool: return charge_of(bat) > EPS):
		return s + " The batteries give the rest."
	return s + " Not enough: %s short." % Words.watts(asked - made)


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
	if Grid.is_cable(b) and not b.remove_marked:
		var n: int = grid.line_of(b).size()
		return [] if n < 2 else [{"id": "remove_line", "label": "Remove all %d pieces" % n}]
	if b.cls() != "switch" or not b.built:
		return []
	return [{"id": "toggle", "label": "Switch off" if Grid.is_on(b) else "Switch on"}]


func do_action(b: Building, id: String) -> void:
	if id == "remove_line":
		for piece in grid.line_of(b):
			if not piece.remove_marked:
				World.mark_remove(piece)
	if id == "toggle" and b.cls() == "switch":
		set_on(b, not Grid.is_on(b))


func set_on(b: Building, on: bool) -> void:
	if b.cls() != "switch" or Grid.is_on(b) == on:
		return
	b.data["on"] = on
	grid.stale()
	_dirty = true
	World.building_changed.emit(b)


# ---------------------------------------------------------------- drawing

func collect_draw(view: WorldView, out: Array) -> void:
	var cables: Array = []
	var bolts: Array = []
	var active := grid_active()
	if active:
		_catch_up()
	elif _dirty:
		_rebuild()
	for net in _nets:
		net["live"] = net["gens"].any(_has_fuel) or net["batteries"].any(func(b: Building) -> bool: return charge_of(b) > EPS)
	for b in view.visible_buildings:
		if Grid.is_cable(b):
			cables.append([b, grid.shape.get(b.id, []), _is_live(b)])
		elif Grid.is_box(b):
			if b.def.get("sprite", "") == "":
				view.add_custom(out, b.centre(), float(b.level), _paint_box.bind(view, b))
		# The machines system marks its own buildings.
		elif active and b.built and not b.powered and b.cls() != "machine" and b.cls() != "miner" and Grid.is_consumer(b):
			bolts.append(b)
	if not cables.is_empty():
		view.add_custom(out, Vector2.ZERO, 0.0, Painter.cables.bind(view, cables), Painter.DEPTH)
	if not bolts.is_empty():
		view.add_sign(_paint_bolts.bind(view, bolts))


func _is_live(b: Building) -> bool:
	return _net_of.get(b.id, {}).get("live", false)


func _paint_box(ci: CanvasItem, view: WorldView, b: Building) -> void:
	Painter.box(ci, view.cell_pos(b.centre(), float(b.level)), b.def, 1.0, _is_live(b), Grid.is_on(b),
		Color(0.55, 0.8, 1.0, 0.6) if not b.built else Color(1.0, 0.5, 0.45) if b.remove_marked else Color.WHITE)


func _paint_bolts(ci: CanvasItem, view: WorldView, list: Array) -> void:
	var s := Marks.scale_for(view.zoom)
	var pulse := 0.5 + 0.5 * sin(view.clock * 4.0)
	for b in list:
		Marks.bolt(ci, view.cell_pos(b.centre(), float(b.level)) + Vector2(0, Marks.top_of(b, view.rot) - 16.0 * s), s, pulse)
