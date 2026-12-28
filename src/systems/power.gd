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
## `def.gen` are watts. Networks are worked out again only when a piece appears, disappears or is switched, and at most
## once every PERIOD while the crew finishes one piece of cable after another.
##
## For others: way_to(b), unserved(), apart() and lay(line) find and lay the cable a building lacks (coach, tests); seek(b) is
## way_to() a little at a time; `changes` counts up whenever what a cable could lead to is another, and freed_in(rect, since)
## tells whether room was made somewhere; switched_off(b) whether only a closed switch keeps power from a building; net_line(b)
## says how the network of a building does; is_end(b) whether a piece of cable can be laid on from.
##
## CONNECT POWER. can_connect(b) tells whether the card offers it, plan_connect(list) thinks out the cables for some
## buildings as a power/plan.gd, and connect_up(plan) lays them. The preview is src/ui/connect_tool.gd.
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
##   keeps        planned boxes: the cable they take the place of, see power/grid.gd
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
const Plan := preload("res://src/systems/power/plan.gd")
## Places where room was made that are kept in mind.
const FREED_KEPT := 60
## Cells looked at and cables laid for an old save: at once, and then in every tick or frame.
const OLD_AT_ONCE := [1200, 30]
const OLD_A_STEP := [300, 5]
const NONE := Vector2i(-1, -1)

var grid := Grid.new()
## See Grid.networks().
var _nets: Array = []
var _net_of: Dictionary = {}
var _consumers: Array = []
var _known: Dictionary = {}
var _dirty := true
## Only pieces of cable were finished: that can wait until PERIOD after the last time.
var _later := false
var _rebuilt_at := -1e9
## Counts up when a cable, box, generator or battery comes, goes or is switched.
var changes: int = 0
## [[number of the change, Rect2i], ...] where something went or ground was uncovered.
var _freed: Array = []
var _freed_n: int = 0
## Cables are being thought out for a save from the time of the power poles.
var _job: OldPoles = null
## What is left of that in the save that was read in.
var _laying: Dictionary = {}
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
	World.revealed.connect(_on_revealed)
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
	_later = false
	_rebuilt_at = -1e9
	_since = 0.0
	_last_alert = -1e9
	_was_on = false
	_grace = 0.0
	_old_save = false
	if _job != null:
		_job.drop()
	_job = null
	changes += 1
	_freed.clear()
	_known.clear(); _nets.clear(); _net_of.clear(); _consumers.clear()
	grid.reset()


func _on_added(b: Building) -> void:
	if Grid.matters(b):
		grid.added(b)
		_dirty = true
		if not Grid.is_consumer(b):
			changes += 1


func _on_changed(b: Building) -> void:
	if not b.built or _known.has(b.id) or not Grid.matters(b):
		return
	if b.data.has("keeps"):
		# The box stands: the cable that was there comes back.
		var was: Dictionary = Defs.buildings.get(b.data["keeps"]["cable"], {}).get("cost", {})
		b.data.erase("keeps")
		for k in was:
			World.refund(k, int(was[k]), b.cell)
	if Grid.is_cable(b) or Grid.is_box(b):
		_later = true
	else:
		_dirty = true


func _on_removed(b: Building) -> void:
	_made_room(Rect2i(b.cell, Iso.footprint(b.size(), b.facing)))
	if not Grid.matters(b):
		return
	grid.removed(b)
	_dirty = true
	if not Grid.is_consumer(b):
		changes += 1
	if not b.built and b.data.has("keeps"):
		# After everybody has heard that the plan is gone.
		grid.put_back.call_deferred(b.cell, b.data["keeps"])


func _on_moved(b: Building) -> void:
	_made_room(Rect2i(b.cell, Iso.footprint(b.size(), b.facing)).grow(maxi(b.size().x, b.size().y)))
	if Grid.matters(b):
		b.data.erase("keeps")
		grid.stale()
		_dirty = true
		changes += 1


func _on_revealed(cells: Array) -> void:
	var r := Rect2i(cells[0], Vector2i.ONE)
	for c: Vector2i in cells:
		r = r.expand(c)
	_made_room(r.grow(1))


func _made_room(r: Rect2i) -> void:
	_freed_n += 1
	_freed.append([_freed_n, r])
	if _freed.size() > FREED_KEPT:
		_freed.pop_front()


## A number for freed_in().
func freed_mark() -> int:
	return _freed_n


## Whether anything went, or ground was uncovered, in or beside `r` since freed_mark() gave `since`.
func freed_in(r: Rect2i, since: int) -> bool:
	if since == _freed_n:
		return false
	if _freed.is_empty() or _freed[0][0] > since + 1:
		return true
	var near := r.grow(2)
	return _freed.any(func(e: Array) -> bool: return e[0] > since and near.intersects(e[1]))


## A colony from the time of the power poles gets its cables laid for it, once.
func _on_loaded() -> void:
	_dirty = true
	changes += 1
	grid.reread()
	if not _old_save:
		return
	_old_save = false
	if not World.flags.get("power_grid", false):
		return
	_job = OldPoles.new()
	if not _laying.is_empty():
		_job.go_on(_laying)
		_laying = {}
	elif not _job.start():
		_job = null
		return
	if _work_on_job(OLD_AT_ONCE):
		return
	World.say("power", "Laying cables for your power network.", World.start_cell)


## Thinks out more of the cables of an old save, and lays all of them once that is done. Until then everything has power.
func _work_on_job(most: Array) -> bool:
	if _job.laid < 0 and not _job.go(most[0]) or not _job.lay(most[1]):
		return false
	var left: int = _job.left(self)
	_job = null
	var text := "Power runs through cables in the ground now. Yours have been laid for you."
	if left > 0:
		_grace = GRACE
		text += " %s could not be reached. Use Connect power on %s. Everything has power for another %d minutes." % [
			"1 machine" if left == 1 else "%d machines" % left, "it" if left == 1 else "them", int(GRACE / 60.0)]
	World.say("power", text, World.start_cell)
	return true


## The game may be paused.
func _process(_delta: float) -> void:
	if _job != null:
		_work_on_job(OLD_A_STEP)


func save_state() -> Dictionary:
	var out := {"since": _since, "last_alert": maxf(_last_alert, -1000.0), "grace": _grace, "cables": _job == null}
	if _job != null and _job.laid >= 0:
		# Some of the cables lie already: it goes on from there.
		out["laying"] = _job.rest()
	return out


func load_state(d: Dictionary) -> void:
	_since = float(d.get("since", 0.0))
	_last_alert = float(d.get("last_alert", -1000.0))
	_grace = float(d.get("grace", 0.0))
	_old_save = not d.get("cables", false)
	_laying = d.get("laying", {})
	_dirty = true


func grid_active() -> bool:
	return bool(World.flags.get("power_grid", false)) and _grace <= 0.0 and _job == null


# ---------------------------------------------------------------- networks

func _rebuild() -> void:
	_dirty = false
	_later = false
	_rebuilt_at = Sim.time
	_known.clear()
	for b: Building in grid.all().values():
		if b.built:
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


## The same as a search that can be done a little at a time, see power/seeker.gd. null when there is nothing to join.
func seek(b: Building, most: int) -> RefCounted:
	return grid.seek(b, [], most)


## Whether a building has a cable, and only a switch box that is off keeps power from it.
func switched_off(b: Building) -> bool:
	return grid.planned()["cut"].has(b.id)


## Lays a line of cable from belts.plan_route(). Returns the pieces.
func lay(line: Array, instant: bool = false) -> Array:
	return Grid.lay(line, instant)


# ---------------------------------------------------------------- connect power

## Cells looked at for one building before "Connect power" gives up.
const CONNECT_SEARCH := 6000
## And for the others once one of them could not be reached, so that "Connect all" does not take long.
const CONNECT_AFTER := 1000


## The first unlocked building of a class, "" when there is none yet.
static func _piece(cls: String) -> String:
	for id in World.unlocked_buildings:
		var def: Dictionary = Defs.buildings.get(id, {})
		if def.get("class", "") == cls and not def.get("retired", false):
			return id
	return ""


## Whether a building could do with a cable: it stands, uses power and is on no network that has a generator. Or it is a
## generator or battery that serves nobody, though somebody is there to serve.
func can_connect(b: Building) -> bool:
	if not b.built or b.remove_marked or not Grid.matters(b) or not World.flags.get("power_grid", false) or _job != null or _piece("cable") == "":
		return false
	if Grid.is_consumer(b):
		return unserved().has(b)
	return Grid.is_source(b) and grid.planned()["of"].get(b.id, {}).get("consumers", []).is_empty() and not grid.planned()["users"].is_empty()


## The buildings that "Connect all" is for.
func _dark() -> Array:
	return unserved().filter(func(b: Building) -> bool: return b.built and not b.remove_marked)


## Thinks out the cables for some buildings, one after another. Returns {plan, cable, box, failed: [Building], reason}: the reason
## is why the first of `failed` cannot be reached.
func plan_connect(list: Array) -> Dictionary:
	var out := {"plan": Plan.new(), "cable": _piece("cable"), "box": _piece("pole"), "failed": [], "reason": "", "names": list}
	for b: Building in list:
		if World.buildings.get(b.id) != b:
			continue
		var why := _plan_one(out["plan"], b, out["box"] != "", CONNECT_SEARCH if out["failed"].is_empty() else CONNECT_AFTER)
		if why != "":
			out["failed"].append(b)
			if out["reason"] == "":
				out["reason"] = why
	return out


## "" when a building is joined in the plan, else what is in the way.
func _plan_one(plan: Plan, b: Building, split: bool, most: int) -> String:
	if plan.served.has(b.id):
		return ""
	var on := grid.to_join(b)
	var name := Words.lower_first(b.def["name"])
	if Grid.is_source(b):
		var nets: Array = grid.planned()["nets"].filter(func(n: Dictionary) -> bool: return not n["consumers"].is_empty())
		on = {} if nets.is_empty() else grid.to_join(b, nets)
		if on.is_empty():
			return _plan_to_user(plan, b, split)
	if on.is_empty():
		return "There is no power plant yet. Build one first."
	if plan.join(b, on, most, split):
		return ""
	match plan.seeker.why:
		"here":
			return "The %s is closed in. A cable needs a free cell beside it." % name
		"there":
			return "The power plant is closed in. A cable needs a free cell beside it."
	return "No way for a cable to the %s. Cables cannot cross each other or run under machines." % name


## A generator that nobody has a cable to yet: from the nearest machine that waits for one.
func _plan_to_user(plan: Plan, b: Building, split: bool) -> String:
	var list := _dark()
	list.sort_custom(func(x: Building, y: Building) -> bool: return x.centre().distance_squared_to(b.centre()) < y.centre().distance_squared_to(b.centre()))
	var on := grid.to_join(b, [grid.planned()["of"][b.id]])
	for u: Building in list.slice(0, 4):
		if plan.join(u, on, CONNECT_SEARCH, split):
			plan.served[u.id] = true
			return ""
	if list.is_empty():
		return "No machine waits for power."
	return "No way for a cable to the machines. Cables cannot cross each other or run under machines."


## Lays what plan_connect() thought out. What storage lacks the crew brings later. Returns the pieces.
func connect_up(way: Dictionary) -> Array:
	var out: Array = []
	for i in way["plan"].steps.size():
		out += way["plan"].lay(i, way["cable"], way["box"])
	return out


# ---------------------------------------------------------------- balance

func tick(dt: float) -> void:
	if _job != null:
		_work_on_job(OLD_A_STEP)
	if _later and Sim.time - _rebuilt_at >= PERIOD - EPS:
		_dirty = true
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
		lines = ["Uses %s.%s" % [Words.watts(b.def["power"]), _how_fed(b)]]
	elif Grid.is_source(b):
		lines = [_about_source(b)]
	elif not Grid.is_on(b):
		return "Switched off."
	lines.append(net_line(b))
	if _grace > 0.0 and not Grid.is_cable(b):
		lines.append("The first supply lasts another %d:%02d." % [int(_grace) / 60, int(_grace) % 60])
	return "\n".join(lines.filter(func(l: String) -> bool: return l != ""))


## " No cable reaches this." and the like, or "" when a cable does.
func _how_fed(b: Building) -> String:
	if switched_off(b):
		return " Its switch box is off."
	if _net_of.has(b.id):
		return " The junction box beside it gives it power, no cable needed." if not has_cable(b) else ""
	return " A cable is on its way." if grid.planned()["of"].has(b.id) else " No cable reaches this."


## Whether a cable ends at a building, plans included.
func has_cable(b: Building) -> bool:
	for c in b.cells():
		for d in Iso.DIRS:
			var k := Grid.cable_at(c + d)
			if k != null and grid._beside(k).has(b):
				return true
	return false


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
	for c in net["consumers"]:
		asked += _demand(c)
	if asked <= made + EPS:
		return "Power: %s of %s used." % [Words.number(asked), Words.watts(made)]
	var s := "Power: needs %s, has %s." % [Words.watts(asked), Words.watts(made)]
	if net["batteries"].any(func(bat: Building) -> bool: return charge_of(bat) > EPS):
		s += " The batteries give the rest."
	return s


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
	if can_connect(b):
		var many := _dark().size()
		return [{"id": "connect", "label": "Connect power"}] + ([{"id": "connect_all", "label": "Connect all (%d)" % many}] if many > 1 else [])
	if b.cls() != "switch" or not b.built:
		return []
	return [{"id": "toggle", "label": "Switch off" if Grid.is_on(b) else "Switch on"}]


func do_action(b: Building, id: String) -> void:
	if id == "remove_line":
		for piece in grid.line_of(b):
			if not piece.remove_marked:
				World.mark_remove(piece)
	if id.begins_with("connect") and Sim.main != null and Sim.main.hud != null:
		Sim.main.hud.start_connect(([b] if Grid.is_source(b) else []) + _dark() if id == "connect_all" else [b])
	if id == "toggle" and b.cls() == "switch":
		set_on(b, not Grid.is_on(b))


func set_on(b: Building, on: bool) -> void:
	if b.cls() != "switch" or Grid.is_on(b) == on:
		return
	b.data["on"] = on
	grid.stale()
	_dirty = true
	changes += 1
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
