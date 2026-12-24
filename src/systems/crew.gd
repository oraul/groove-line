extends Node
## The crew: astronauts, what they need, how they live and die, and who joins them.
##
## Walking is in crew/walker.gd (rules in crew/nav.gd), jobs in crew/work.gd, drawing in
## crew/painter.gd. Dead astronauts stay in `astronauts` with alive = false.

const Nav := preload("res://src/systems/crew/nav.gd")
const PathSearch := preload("res://src/systems/crew/path_search.gd")
const Astronaut := preload("res://src/systems/crew/astronaut.gd")
const Walker := preload("res://src/systems/crew/walker.gd")
const Work := preload("res://src/systems/crew/work.gd")
const Painter := preload("res://src/systems/crew/painter.gd")

signal astronaut_died(a: Object)
signal astronaut_arrived(a: Object)

const NAMES := ["Ada", "Amara", "Anouk", "Bao", "Bruno", "Carmen", "Chidi", "Dalia", "Dmitri", "Elena", "Emeka", "Farid",
	"Freya", "Goran", "Hana", "Hugo", "Ines", "Ivo", "Jaya", "Jonas", "Kaito", "Kemi", "Lars", "Leila", "Luca", "Mei",
	"Mateo", "Nadia", "Nilo", "Oksana", "Omar", "Petra", "Priya", "Rafael", "Rosa", "Sami", "Sefa", "Tomas", "Uma",
	"Viktor", "Wanda", "Yusuf", "Zoe"]

## Days a full tank of water and food lasts.
const WATER_DAYS := 1.0
const FOOD_DAYS := 3.0
const COLD_BIOME := 3
const COLD_DRAIN := 1.3
## Below SEEK they go and get something; below LOW they slow down.
const SEEK := 0.35
const LOW := 0.2
const COLLAPSE_TIME := 180.0
const RATION_FOOD := 0.6
const CREW_CAP := 24
const HUB_BEDS := 2
const ARRIVAL_CHECK := 30.0
const ARRIVAL_GAP := 90.0
const RELIEF_DELAY := 120.0
## Food and water the colony must hold for each astronaut before another one comes.
const FOOD_EACH := 2
const WATER_EACH := 4
const STUCK_AFTER := 30.0

var astronauts: Array = []
## [{cell: Vector2i, name: String}]
var graves: Array = []
## The astronaut the player picked; drawn with a ring. Set by the HUD.
var selected: Object = null

var walker: Walker
var work: Work
var painter: Painter
var _rng := RandomNumberGenerator.new()
var _arrival_in: float = ARRIVAL_CHECK
var _since_arrival: float = 0.0
var _empty_for: float = 0.0
var _stock_check: float = 5.0
var _food_said: float = 0.0
var _water_said: float = 0.0


func _init() -> void:
	walker = Walker.new(self)
	work = Work.new(self, walker)
	painter = Painter.new(self)


func _ready() -> void:
	World.building_added.connect(work.index)
	World.building_changed.connect(work.index)
	World.building_removed.connect(work.forget)
	World.world_reset.connect(_clear)
	_clear()


func _clear() -> void:
	# These point at each other; let go so they are freed.
	for a in astronauts:
		a.job = {}
		a.search = null
		a.carried_by = null
	astronauts.clear()
	graves.clear()
	selected = null
	walker.clear()
	work.clear()
	_rng.seed = World.seed_value * 7919 + 17
	_arrival_in = ARRIVAL_CHECK
	_since_arrival = 0.0
	_empty_for = 0.0
	_stock_check = 5.0
	_food_said = 0.0
	_water_said = 0.0


func _exit_tree() -> void:
	_clear()


func new_game() -> void:
	_clear()
	for offset in [Vector2i(-1, 0), Vector2i(-1, 1)]:
		spawn(World.start_cell + offset)


## Adds an astronaut on the nearest free cell.
func spawn(at: Vector2i, given_name: String = "") -> Astronaut:
	var a := Astronaut.new()
	a.name = given_name if given_name != "" else _pick_name()
	a.look = "astronautA" if astronauts.size() % 2 == 0 else "astronautB"
	var n := Nav.nearest_rest(Nav.node(at), 30, func(x: int) -> bool: return walker.claimed(x))
	a.put_at(n if n >= 0 else Nav.node(at))
	# Spread bedtimes out so the crew does not all rest at once.
	a.awake = fmod(astronauts.size() * 0.37, 0.8) * Sim.DAY
	astronauts.append(a)
	return a


func _pick_name() -> String:
	var used := {}
	for a in astronauts:
		used[a.name] = true
	var left: Array = NAMES.filter(func(n: String) -> bool: return not used.has(n))
	if not left.is_empty():
		return left[_rng.randi() % left.size()]
	var i := 2
	while used.has("%s %d" % [NAMES[0], i]):
		i += 1
	return "%s %d" % [NAMES[0], i]


# ---------------------------------------------------------------- what others may ask

## Sends an astronaut somewhere. They go as close as they can, stay a while, then go back to work.
func send_to(a: Object, cell: Vector2i, level: int = 0) -> void:
	if a == null or not a.able() or a.carried_by != null or not World.in_bounds(cell):
		return
	var n := Nav.node(cell, level)
	if not Nav.can_rest(n) or walker.claimed(n, a):
		var near := Nav.nearest_rest(n, 6, func(x: int) -> bool: return walker.claimed(x, a))
		if near >= 0:
			n = near
	work.order(a, n)


## The closest living astronaut within `radius` cells, or null.
func astronaut_near(cell: Vector2, radius: float) -> Object:
	var best: Object = null
	var best_d := radius * radius
	for a in astronauts:
		if a.alive:
			var d: float = (a.pos - cell).length_squared()
			if d <= best_d:
				best = a; best_d = d
	return best


func beds() -> int:
	work.index_all()
	var n := 0
	for id in work.bed_homes:
		var b: Building = work.bed_homes[id]
		n += HUB_BEDS if b.cls() == "hub" else int(b.def["params"].get("beds", 0))
	return n


## Cells of a walk on the ground from `from` to `to`, both included. Empty if there is none.
func find_path(from: Vector2i, to: Vector2i) -> Array:
	if not World.in_bounds(from) or not World.in_bounds(to) or not Nav.can_rest(Nav.node(to)):
		return []
	var s := PathSearch.new(Nav.node(from), {Nav.node(to): true}, Walker.NODE_CAP)
	s.run(Walker.NODE_CAP + 1)
	var out: Array = []
	for n in s.path():
		out.append(Nav.cell(n))
	return out


## Why a blueprint is not finished yet, as a sentence.
func site_status(b: Building) -> String:
	return work.site_status(b)


func living() -> int:
	var n := 0
	for a in astronauts:
		if a.alive:
			n += 1
	return n


## What the next arrival costs: some drinking water and as much food, of any kind.
func arrival_cost() -> Dictionary:
	var n := 2 + living() / 6
	var rations := mini(n, supply("ration"))
	var out := {Work.WATER: n}
	# Whichever food there is; the packed rations go first.
	if rations > 0:
		out["ration"] = rations
	if n > rations:
		out["meal"] = n - rations
	return out


func describe(b: Building) -> String:
	if not b.built:
		return ""
	match b.cls():
		"habitat": return "Beds for %d. Crew %d of %d." % [int(b.def["params"].get("beds", 0)), living(), beds()]
		"canteen":
			var food := 0
			for f in Work.FOODS:
				food += int(b.inv.get(f, 0))
			return "Food: %d. Drinking water: %d." % [food, int(b.inv.get(Work.WATER, 0))]
		"medbay": return "Collapsed astronauts are brought here." if World.flags.get("rescue", false) else "Rescue is not available yet."
		"landing_pad": return _arrival_text()
	return ""


func _arrival_text() -> String:
	if living() >= CREW_CAP:
		return "The crew is complete."
	if beds() <= living():
		return "New astronauts need a free bed."
	if not _supplies_allow():
		return "New astronauts need more food and drinking water."
	return "A new astronaut is on the way."


# ---------------------------------------------------------------- speed

## Walking speed factor.
func pace(a: Astronaut) -> float:
	var f := 1.0
	if a.state == "hungry" or a.state == "thirsty":
		f = 0.6
	if a.boost > 0.0:
		f *= 1.2
	return f


## Building speed factor.
func work_speed(a: Astronaut) -> float:
	return pace(a) * (1.0 if a.has_bed else 0.85)


# ---------------------------------------------------------------- tick

func tick(dt: float) -> void:
	work.index_all()
	_share_beds()
	for a in astronauts:
		a.prev_pos = a.pos
		a.prev_height = a.height
		a.prev_lift = a.lift
	for a in astronauts:
		if a.alive:
			_needs(a, dt)
	work.assign()
	for a in astronauts:
		if a.able() and a.landing <= 0.0:
			work.act(a, dt)
			if a.job.is_empty():
				_idle(a, dt)
	walker.run_searches()
	for a in astronauts:
		if not a.alive:
			continue
		a.landing = maxf(0.0, a.landing - dt)
		if a.carried_by == null:
			walker.move(a, dt)
	for a in astronauts:
		if a.carried_by != null:
			a.node = a.carried_by.node
			a.level = a.carried_by.level
			a.pos = a.carried_by.pos
			a.height = a.carried_by.height
			a.lift = a.carried_by.lift
	_watch_stock(dt)
	_arrivals(dt)


func _share_beds() -> void:
	var left := beds()
	for a in astronauts:
		if a.alive:
			a.has_bed = left > 0
			left -= 1


# ---------------------------------------------------------------- needs

func _needs(a: Astronaut, dt: float) -> void:
	a.need_retry -= dt
	a.warned -= dt
	a.boost = maxf(0.0, a.boost - dt)
	a.awake += dt
	if a.state == "collapsed":
		if a.carried_by == null:
			# The countdown is in the player's time, whatever the game speed.
			a.countdown -= dt / maxi(1, Sim.speed)
			if a.countdown <= 0.0:
				_die(a)
		return
	var drain := dt / Sim.DAY
	if World.biome_at(a.cell()) == COLD_BIOME:
		drain *= COLD_DRAIN
	a.water = maxf(0.0, a.water - drain / WATER_DAYS)
	a.food = maxf(0.0, a.food - drain / FOOD_DAYS)
	if a.water <= 0.0 or a.food <= 0.0:
		_collapse(a)
		return
	var was := a.state
	a.state = "fine"
	if a.water < LOW or a.food < LOW:
		a.state = "thirsty" if a.water <= a.food else "hungry"
	if a.state != "fine" and (was != a.state or a.warned <= 0.0) and not anything_for(a.state):
		if was != a.state or a.warned <= 0.0:
			a.warned = 60.0
			World.say("crew", "%s is %s and there is nothing to %s." % [a.name, a.state, "drink" if a.state == "thirsty" else "eat"], a.cell())


func anything_for(state: String) -> bool:
	for item in ([Work.WATER] if state == "thirsty" else Work.FOODS):
		if supply(item) > 0:
			return true
	return false


## How many of an item storage and canteens hold together.
func supply(item: String) -> int:
	var n := 0
	for id in work.stores:
		n += int(work.stores[id].inv.get(item, 0))
	for id in work.canteens:
		n += int(work.canteens[id].inv.get(item, 0))
	return n


## The effect of eating or drinking one item.
func nourish(a: Astronaut, item: String) -> void:
	match item:
		"drinking_water": a.water = 1.0
		"meal":
			a.food = 1.0
			if World.flags.get("better_meals", false):
				a.boost = Sim.DAY
		_: a.food = minf(1.0, a.food + RATION_FOOD)


func _collapse(a: Astronaut) -> void:
	work.drop(a)
	a.state = "collapsed"
	a.countdown = COLLAPSE_TIME
	a.job_text = "Collapsed"
	World.say("crew", "%s has collapsed." % a.name, a.cell())


## Brings a collapsed astronaut back with at least `amount` of food and water.
func revive(a: Astronaut, amount: float) -> void:
	a.food = maxf(a.food, amount)
	a.water = maxf(a.water, amount)
	a.state = "fine"
	a.countdown = 0.0
	a.need_retry = 0.0
	World.say("good", "%s is back on their feet." % a.name, a.cell())


## Puts down someone who was being carried.
func set_down(v: Astronaut, by: Astronaut) -> void:
	v.carried_by = null
	var n := Nav.nearest_rest(by.node, 12, func(x: int) -> bool: return walker.claimed(x, v))
	v.put_at(n if n >= 0 else by.node)


func _die(a: Astronaut) -> void:
	a.alive = false
	a.state = "dead"
	a.job_text = "Died"
	a.countdown = 0.0
	for item in a.carry:
		World.refund(item, int(a.carry[item]))
	a.carry = {}
	a.stuck = false
	graves.append({"cell": a.cell(), "name": a.name})
	if selected == a:
		selected = null
	World.say("crew", "%s has died." % a.name, a.cell())
	astronaut_died.emit(a)


func _watch_stock(dt: float) -> void:
	_food_said -= dt
	_water_said -= dt
	_stock_check -= dt
	if _stock_check > 0.0:
		return
	_stock_check = 2.0
	var n := living()
	if n == 0:
		return
	# One drink lasts from SEEK to full again, and so does a meal.
	var per_day := n / (1.0 - SEEK)
	if _water_said <= 0.0 and supply(Work.WATER) < per_day / WATER_DAYS:
		_water_said = 120.0
		World.say("crew", "Water is running low.", World.start_cell)
	if _food_said <= 0.0 and supply("meal") + supply("ration") * RATION_FOOD < per_day / FOOD_DAYS:
		_food_said = 120.0
		World.say("crew", "Food is running low.", World.start_cell)


# ---------------------------------------------------------------- idling

func _idle(a: Astronaut, dt: float) -> void:
	a.job_text = "Has no way out" if a.stuck else "Looking for work"
	if a.moving() or a.search != null:
		return
	if a.no_path:
		a.no_path = false
	_check_way_home(a, dt)
	a.wander_in -= dt
	if a.search != null:
		return
	if not Nav.can_rest(a.node):
		return
	if _shares_cell(a) or World.object_at(Nav.cell(a.node), a.level) != null:
		a.wander_in = minf(a.wander_in, 0.0)
	if a.wander_in > 0.0:
		return
	a.wander_in = _rng.randf_range(4.0, 10.0)
	var home := a.anchor if a.anchor.x >= 0 else World.start_cell
	if _rng.randf() < 0.3:
		# Drift back to the hub after a while.
		a.anchor = Vector2i(-1, -1)
	for i in 8:
		var c := home + Vector2i(_rng.randi_range(-4, 4), _rng.randi_range(-4, 4))
		if not World.in_bounds(c):
			continue
		var n := Nav.node(c)
		if Nav.can_rest(n) and World.object_at(c) == null and not walker.claimed(n, a):
			walker.request(a, {n: true}, 1500)
			return


func _shares_cell(a: Astronaut) -> bool:
	for o in astronauts:
		if o == a:
			return false
		if o.alive and o.carried_by == null and not o.moving() and o.node == a.node:
			return true
	return false


## An idle astronaut now and then looks for a way back to the hub.
func _check_way_home(a: Astronaut, dt: float) -> void:
	if a.cut_off >= 0.0:
		a.cut_off += dt
	a.hub_check -= dt
	if a.hub_check > 0.0:
		return
	a.hub_check = 5.0
	var hub: Building = null
	for id in work.stores:
		if work.stores[id].cls() == "hub":
			hub = work.stores[id]
			break
	if hub == null:
		a.cut_off = -1.0
		a.stuck = false
		return
	# Being shut in means the few cells around run out quickly, so a small search tells.
	var s := PathSearch.new(a.node, Nav.reach(hub, 0), 300)
	s.run(300)
	if s.status == PathSearch.NONE and not s.goals.is_empty():
		if a.cut_off < 0.0:
			a.cut_off = 0.0
		elif a.cut_off >= STUCK_AFTER and not a.stuck:
			a.stuck = true
			World.say("crew", "%s is walled in." % a.name, a.cell())
	else:
		a.cut_off = -1.0
		a.stuck = false


# ---------------------------------------------------------------- arrivals

func _arrivals(dt: float) -> void:
	_since_arrival += dt
	if living() == 0:
		_empty_for += dt
		if _empty_for >= RELIEF_DELAY:
			_empty_for = 0.0
			_relief_ship()
		return
	_empty_for = 0.0
	_arrival_in -= dt
	if _arrival_in > 0.0:
		return
	_arrival_in = ARRIVAL_CHECK
	if _since_arrival < ARRIVAL_GAP - 0.01 or living() >= CREW_CAP or living() >= beds() or not _supplies_allow():
		return
	_spend(arrival_cost())
	var a := _land()
	World.say("good", "%s has joined the crew." % a.name, a.cell())


## Enough for everyone, the newcomer included, for more than a day. Canteens count as much as storage.
func _supplies_allow() -> bool:
	var n := living() + 1
	return supply("meal") + supply("ration") >= FOOD_EACH * n and supply(Work.WATER) >= WATER_EACH * n


## Takes supplies out of storage and, for what is missing there, out of the canteens.
func _spend(cost: Dictionary) -> void:
	for item in cost:
		var left := int(cost[item])
		for places in [work.stores, work.canteens]:
			for id in places:
				left -= World.take(places[id], item, left)


func _land() -> Astronaut:
	_since_arrival = 0.0
	var at := World.start_cell
	var pads: Array = World.of_class("landing_pad")
	if pads.is_empty():
		pads = World.of_class("hub")
	if not pads.is_empty():
		at = Vector2i(pads[0].centre().round())
	var a := spawn(at)
	a.landing = 1.5
	astronaut_arrived.emit(a)
	return a


func _relief_ship() -> void:
	_land()
	for item in ["ration", Work.WATER]:
		if Defs.items.has(item):
			World.refund(item, 6)
	World.say("good", "A relief ship has landed.", World.start_cell)


# ---------------------------------------------------------------- drawing and saving

func collect_draw(view: WorldView, out: Array) -> void:
	painter.collect(view, out)


## Jobs are not saved: everyone finds new work after loading. A player's order is kept.
func save_state() -> Dictionary:
	var list: Array = []
	for a in astronauts:
		var goal := -1
		for s in a.job.get("steps", []):
			if s["do"] == "goto":
				goal = int(s["node"])
		list.append({"name": a.name, "node": a.next if a.next >= 0 else a.node, "alive": a.alive, "food": a.food, "water": a.water,
			"state": a.state, "carry": a.carry.duplicate(), "countdown": a.countdown, "awake": a.awake, "boost": a.boost,
			"facing": a.facing, "look": a.look, "stuck": a.stuck, "cut_off": a.cut_off, "goal": goal})
	var stones: Array = []
	for g in graves:
		stones.append({"cell": World.pack(g["cell"]), "name": g["name"]})
	return {"astronauts": list, "graves": stones, "arrival_in": _arrival_in, "since_arrival": _since_arrival,
		"empty_for": _empty_for, "food_said": _food_said, "water_said": _water_said, "rng": str(_rng.state)}


func load_state(d: Dictionary) -> void:
	_clear()
	for e in d.get("astronauts", []):
		var a := Astronaut.new()
		a.name = e["name"]
		a.alive = e["alive"]
		a.food = float(e["food"])
		a.water = float(e["water"])
		a.state = e["state"]
		for k in e["carry"]:
			a.carry[k] = int(e["carry"][k])
		a.countdown = float(e["countdown"])
		a.awake = float(e["awake"])
		a.boost = float(e["boost"])
		a.facing = int(e["facing"])
		a.look = e["look"]
		a.stuck = e["stuck"]
		a.cut_off = float(e["cut_off"])
		a.put_at(int(e["node"]))
		if a.state == "collapsed":
			a.job_text = "Collapsed"
		elif not a.alive:
			a.job_text = "Died"
		astronauts.append(a)
		if int(e["goal"]) >= 0 and a.able():
			work.order(a, int(e["goal"]))
	for g in d.get("graves", []):
		graves.append({"cell": World.unpack(g["cell"]), "name": g["name"]})
	_arrival_in = float(d["arrival_in"])
	_since_arrival = float(d["since_arrival"])
	_empty_for = float(d["empty_for"])
	_food_said = float(d["food_said"])
	_water_said = float(d["water_said"])
	_rng.state = int(d["rng"])
