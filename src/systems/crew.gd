extends Node
## The crew: astronauts, what they need, how they live and die, and who joins them.
##
## Walking is in crew/walker.gd (rules in crew/nav.gd), jobs in crew/work.gd, drawing in crew/painter.gd,
## injuries and illness in crew/health.gd, mood in crew/mood.gd, who comes with what traits in
## crew/recruits.gd. Who they were before is in crew/life.gd, what happened to them in crew/diary.gd, who gets on
## with whom in crew/bonds.gd, what they do without work in crew/pastime.gd and what they say in crew/talk.gd.
## Going into buildings and who has which bed is in crew/indoors.gd, what they do about their needs in words in
## crew/needs.gd, their roles, titles and nicknames in crew/roles.gd, the gear they wear in crew/gear.gd, how far they
## carry for machines in crew/reach.gd, and where water and food come from in crew/chain.gd.
## Dead astronauts stay in `astronauts` with alive = false.
##
## ARRIVALS: when there is a bed and enough supplies, two `candidates` wait for the player to pick one with
## choose_candidate(). With `auto_choose`, or without a HUD, the first one simply lands.

const Nav := preload("res://src/systems/crew/nav.gd")
const PathSearch := preload("res://src/systems/crew/path_search.gd")
const Astronaut := preload("res://src/systems/crew/astronaut.gd")
const Walker := preload("res://src/systems/crew/walker.gd")
const Work := preload("res://src/systems/crew/work.gd")
const Painter := preload("res://src/systems/crew/painter.gd")
const Health := preload("res://src/systems/crew/health.gd")
const Mood := preload("res://src/systems/crew/mood.gd")
const Recruits := preload("res://src/systems/crew/recruits.gd")
const Traits := preload("res://src/data/traits.gd")
const Conditions := preload("res://src/data/conditions.gd")

const Chatter := preload("res://src/data/chatter.gd")
const Life := preload("res://src/systems/crew/life.gd")
const Diary := preload("res://src/systems/crew/diary.gd")
const Bonds := preload("res://src/systems/crew/bonds.gd")
const Pastime := preload("res://src/systems/crew/pastime.gd")
const Talk := preload("res://src/systems/crew/talk.gd")
const Indoors := preload("res://src/systems/crew/indoors.gd")
const Needs := preload("res://src/systems/crew/needs.gd")
const Chain := preload("res://src/systems/crew/chain.gd")
const HouseSigns := preload("res://src/systems/crew/house_signs.gd")
const Roles := preload("res://src/systems/crew/roles.gd")
const GearDesk := preload("res://src/systems/crew/gear.gd")

signal astronaut_died(a: Object)
signal astronaut_arrived(a: Object)
## Two astronauts offer to come: the same list as `candidates`.
signal candidates_ready(list: Array)

static var NAMES: Array = Chatter.names()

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
## The same until the colony has cooked for the first time: packed rations run out.
const RATIONS_EACH := 6
const WATER_EACH := 4
const STUCK_AFTER := 30.0
## Ticks between looks at health and mood.
const SLOW := 10
## Drawn above floors and below everything that stands on the map.
const ON_GROUND := -1250.0
const SCOUTING_PER_CELL := 0.004

var astronauts: Array = []
## [{cell: Vector2i, name: String}]
var graves: Array = []
## The astronaut the player picked; drawn with a ring. Set by the HUD.
var selected: Object = null
## Who could come next: two astronauts who have not landed, or empty.
var candidates: Array = []
## The player lets anyone come. Kept for the next colony too.
var auto_choose: bool = false
## Seconds the lift from the last shipment and the grief over the last death go on.
var cheer_left: float = 0.0
## Speech bubbles are shown. A setting of the player, kept for the next colony.
var bubbles: bool = true
var grief_left: float = 0.0
var grief_name: String = ""
## Every bed is taken.
var crowded: bool = false

var health: Health
var mood: Mood
var recruits: Recruits
var walker: Walker
var work: Work
var painter: Painter
var life: Life
var diary: Diary
var bonds: Bonds
var pastime: Pastime
var talk: Talk
var indoors: Indoors
var needs: Needs
var chain: Chain
var signs: HouseSigns
var roles: Roles
var gear: GearDesk
## Chance for everything that is not a matter of life and death, apart from the other so neither disturbs it.
var fun := RandomNumberGenerator.new()
var _rng := RandomNumberGenerator.new()
var _arrival_in: float = ARRIVAL_CHECK
var _since_arrival: float = 0.0
var _empty_for: float = 0.0
var _stock_check: float = 5.0
var _food_said: float = 0.0
var _water_said: float = 0.0


func _init() -> void:
	roles = Roles.new(self)
	gear = GearDesk.new(self)
	walker = Walker.new(self)
	work = Work.new(self, walker)
	painter = Painter.new(self)
	health = Health.new(self)
	mood = Mood.new(self)
	recruits = Recruits.new(self)
	life = Life.new(self)
	diary = Diary.new(self)
	bonds = Bonds.new(self)
	pastime = Pastime.new(self)
	talk = Talk.new(self)
	indoors = Indoors.new(self)
	needs = Needs.new(self)
	chain = Chain.new(self)
	signs = HouseSigns.new(self)


func _ready() -> void:
	World.building_added.connect(work.index)
	World.building_changed.connect(work.index)
	World.building_removed.connect(work.forget)
	World.building_removed.connect(indoors.removed)
	World.building_moved.connect(indoors.moved)
	World.world_reset.connect(_clear)
	_clear()
	astronaut_arrived.connect(func(a: Object) -> void:
		diary.landed(a)
		roles.welcome(a))
	_listen.call_deferred()


func _listen() -> void:
	var progress := Sim.sys("progress")
	if progress != null and progress.has_signal("shipment_sent"):
		progress.connect("shipment_sent", _on_shipment)
	var explore := Sim.sys("explore")
	if explore != null and explore.has_signal("deposits_found"):
		explore.connect("deposits_found", func(item: String, cells: Array) -> void: diary.found(item, cells))
	var finds := Sim.sys("finds")
	if finds != null and finds.has_signal("site_done"):
		finds.connect("site_done", func(site: Dictionary) -> void: diary.visited(site))


func _on_shipment(index: int) -> void:
	cheer_left = Mood.SHIP_LASTS * Sim.DAY
	diary.shipped(index)


func _clear() -> void:
	# These point at each other; let go so they are freed.
	for a in astronauts:
		a.job = {}
		a.search = null
		a.carried_by = null
		a.inside = 0
	astronauts.clear()
	graves.clear()
	candidates.clear()
	cheer_left = 0.0
	grief_left = 0.0
	grief_name = ""
	crowded = false
	selected = null
	walker.clear()
	work.clear()
	diary.clear()
	bonds.clear()
	pastime.clear()
	talk.clear()
	roles.clear()
	gear.clear()
	_rng.seed = World.seed_value * 7919 + 17
	fun.seed = World.seed_value * 6271 + 5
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
	recruits.shape_pair(astronauts[0], astronauts[1])
	for a in astronauts:
		diary.landed(a)


## Adds a plain astronaut, without traits or skills, on the nearest free cell.
func spawn(at: Vector2i, given_name: String = "") -> Astronaut:
	var a := Astronaut.new()
	a.name = given_name if given_name != "" else _pick_name()
	_put_down(a, at)
	return a


## Someone who was not among the candidates joins: a capsule from orbit, or a person found out there. They come
## with traits and a life like anybody else. `found`: the first line of their story, when they did not land.
func join(at: Vector2i, given_name: String = "", from_sky: bool = false, found: String = "") -> Astronaut:
	var a := Astronaut.new()
	a.name = given_name if given_name != "" else _pick_name(candidates)
	recruits.shape(a, candidates)
	_put_down(a, at)
	a.landing = 1.5 if from_sky else 0.0
	if found != "":
		a.arrived = Life.today()
		diary.write(a, found, 4)
	_since_arrival = 0.0
	astronaut_arrived.emit(a)
	return a


func _put_down(a: Astronaut, at: Vector2i) -> void:
	var n := Nav.nearest_rest(Nav.node(at), 30, func(x: int) -> bool: return walker.claimed(x))
	a.put_at(n if n >= 0 else Nav.node(at))
	# Spread bedtimes out so the crew does not all rest at once.
	a.awake = fmod(astronauts.size() * 0.37, 0.8) * Sim.DAY
	if a.life.is_empty():
		life.give(a)
	a.lands = [World.biome_at(a.cell())]
	a.land_tick = World.tick
	astronauts.append(a)


func _pick_name(others: Array = []) -> String:
	var used := {}
	for a in astronauts + others:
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


## Those without work turn to look at something for a while, and those not far away come closer.
func watch(at: Vector2, seconds: float) -> void:
	pastime.watch(at, seconds)


## Puts a line into someone's own story, such as "Found an old lander.". The higher the weight (1 to 7), the more
## likely it is what they are proudest of; 0 for what they would rather not mention.
func remember(a: Object, text: String, weight: int = 2) -> void:
	if a != null and a.alive:
		diary.write(a, text, weight)


func is_night() -> bool:
	var weather := Sim.sys("weather")
	return weather != null and weather.has_method("is_night") and weather.call("is_night")


func is_storm() -> bool:
	var weather := Sim.sys("weather")
	return weather != null and weather.has_method("is_storm") and weather.call("is_storm")


## Who is inside a building just now.
func inside(b: Building) -> Array:
	return indoors.inside(b)


## "drinking", "eating", "sleeping", "getting well", "looking after someone", or "" for someone who is not inside.
func doing_inside(a: Object) -> String:
	return Indoors.WORDS.get(Indoors.doing(a), "")


## What an astronaut does about thirst, hunger and sleep, in one or two short sentences.
func outlook(a: Object) -> String:
	return needs.outlook(a)


## Who has their bed in a building.
func residents(b: Building) -> Array:
	return indoors.residents(b)


## The closest living astronaut within `radius` cells who is not inside a building, or null.
func astronaut_near(cell: Vector2, radius: float) -> Object:
	var best: Object = null
	var best_d := radius * radius
	for a in astronauts:
		if a.alive and a.inside == 0:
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
	var note := "\nDoor blocked. The crew squeezes in from another side." if Indoors.door_blocked(b) else ""
	match b.cls():
		"hub": return needs.at_hub(b) + note
		"habitat": return needs.at_home(b) + note
		"canteen": return needs.at_table(b) + note
		"medbay": return "The hurt walk in by themselves. Patients: %d of %d." % [work.patients_in(b), int(b.def["params"].get("beds", 1))] + note
		"landing_pad": return _arrival_text()
		"storage":
			return gear.at_locker(b) if gear.is_locker(b) else ""
		"machine", "miner", "generator":
			var by_hand: String = work.reach.text(b)
			if b.recipe == "drinking_water" and health.unclean():
				by_hand += ("\n" if by_hand != "" else "") + "Boiled water still makes someone sick now and then. A water purifier puts an end to that."
			return by_hand
	return ""


## The canteen has nothing to give: the way to the piece that is missing.
func actions(b: Building) -> Array:
	if b.built and b.cls() == "canteen" and needs.next_piece(b) != "":
		return [{"id": "show_piece", "label": "Show me"}]
	return []


func do_action(b: Building, id: String) -> void:
	var hud: Object = Sim.main.get("hud") if Sim.main != null else null
	var piece := needs.next_piece(b)
	if id == "show_piece" and piece != "" and hud != null and hud.has_method("show_piece"):
		hud.show_piece(piece)


func _arrival_text() -> String:
	var why := arrival_block()
	if why != "":
		return why
	return "A new astronaut is on the way." if candidates.is_empty() else "Two astronauts wait for your choice. Open Crew to pick one."


## Why nobody can land right now, or "".
func arrival_block() -> String:
	if living() >= CREW_CAP:
		return "The crew is complete."
	if beds() <= living():
		return "New astronauts need a free bed."
	if not _supplies_allow():
		return "New astronauts need more food and drinking water."
	if not feeds_itself() and supply("meal") + supply("ration") < RATIONS_EACH * (living() + 1):
		return "New astronauts come once the colony cooks its own meals."
	return ""


## The colony has cooked a meal at some time.
func feeds_itself() -> bool:
	if supply("meal") > 0:
		World.flags["cooked"] = true
	return World.flags.get("cooked", false)


# ---------------------------------------------------------------- speed

## How quick they are at anything: slower when hungry, faster after a good meal.
func _vigour(a: Astronaut) -> float:
	var f := 1.0
	if a.state == "hungry" or a.state == "thirsty":
		f = 0.6
	if a.boost > 0.0:
		f *= 1.2
	return f


## Walking speed factor. Practice at hauling shows when they carry something.
func pace(a: Astronaut) -> float:
	var f := _vigour(a) * a.mod("pace")
	if not a.carry.is_empty():
		f *= a.skill("hauling") * a.mod("work") * Mood.speed(a) * _spirit()
	return f


## Building speed factor.
func work_speed(a: Astronaut) -> float:
	return _vigour(a) * (1.0 if a.has_bed else 0.85) * a.mod("build") * a.mod("work") * a.skill("building") * Mood.speed(a) * _spirit()


## Everyone is a little quicker or slower for a while after some events.
func _spirit() -> float:
	var events := Sim.sys("events")
	return events.work_factor() if events != null and events.has_method("work_factor") else 1.0


## Speed of treating and reviving others.
func care_speed(a: Astronaut) -> float:
	return a.mod("heal") * a.skill("medicine")


## Explore reports how much shadow someone has just lifted.
func scouted(a: Object, cells: int) -> void:
	a.practise("scouting", SCOUTING_PER_CELL * cells)


# ---------------------------------------------------------------- tick

func tick(dt: float) -> void:
	work.index_all()
	_share_beds()
	indoors.share_homes()
	for a in astronauts:
		a.prev_pos = a.pos
		a.prev_height = a.height
		a.prev_lift = a.lift
		a.prev_indoor = a.indoor
	for a in astronauts:
		if a.alive:
			_needs(a, dt)
	cheer_left = maxf(0.0, cheer_left - dt)
	grief_left = maxf(0.0, grief_left - dt)
	for i in astronauts.size():
		if (World.tick + i) % SLOW == 0:
			if astronauts[i].able():
				health.tick(astronauts[i], dt * SLOW)
			if astronauts[i].able():
				mood.tick(astronauts[i], dt * SLOW)
	if World.tick % SLOW == 0:
		diary.tick()
		roles.tick()
		bonds.tick(dt * SLOW)
	pastime.tick(dt)
	work.assign()
	for a in astronauts:
		if a.able() and a.landing <= 0.0 and not indoors.leaving(a, dt):
			work.act(a, dt)
			if a.job.is_empty() and a.inside == 0:
				_idle(a, dt)
				continue
		a.pose = ""
		a.plan = {}
	walker.run_searches()
	for a in astronauts:
		if not a.alive:
			continue
		a.landing = maxf(0.0, a.landing - dt)
		if a.carried_by == null and a.inside == 0:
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
	var n := living()
	crowded = n >= Mood.CROWD_FROM and left <= n
	# When there are too few, those who need one to get well come first.
	for unwell in [true, false]:
		for a in astronauts:
			if a.alive and Health.needs_rest(a) == unwell:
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
		drain *= 1.0 + (COLD_DRAIN - 1.0) * a.mod("chill")
	a.water = maxf(0.0, a.water - drain * a.mod("water") / WATER_DAYS)
	a.food = maxf(0.0, a.food - drain * a.mod("food") / FOOD_DAYS)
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


## How many of an item people can get at to eat or drink: in canteens and stores, and ready in the machines that make it.
func supply(item: String) -> int:
	return work.in_reach(item)


## The effect of eating or drinking one item.
func nourish(a: Astronaut, item: String) -> void:
	match item:
		"drinking_water":
			a.water = 1.0
			health.drank(a)
		"meal":
			a.food = 1.0
			if World.flags.get("better_meals", false):
				a.boost = Sim.DAY
		_: a.food = minf(1.0, a.food + RATION_FOOD)
	if item != "drinking_water":
		a.ate = "meal" if item == "meal" else "ration"
		a.ate_ago = 0.0


func _collapse(a: Astronaut) -> void:
	work.drop(a)
	indoors.bring_out(a)
	a.cause = Diary.why(a)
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
	health.patch_up(a, clampf(amount, 0.4, 0.8))
	World.say("good", "%s is back on their feet." % a.name, a.cell())


## Puts down someone who was being carried.
func set_down(v: Astronaut, by: Astronaut) -> void:
	v.carried_by = null
	var n := Nav.nearest_rest(by.node, 12, func(x: int) -> bool: return walker.claimed(x, v))
	v.put_at(n if n >= 0 else by.node)


func _die(a: Astronaut) -> void:
	indoors.bring_out(a)
	diary.died(a)
	a.alive = false
	a.state = "dead"
	a.job_text = "Died"
	a.countdown = 0.0
	for item in a.carry:
		World.refund(item, int(a.carry[item]), a.cell())
	a.carry = {}
	gear.died(a)
	a.stuck = false
	graves.append({"cell": a.cell(), "name": a.name})
	grief_left = Mood.GRIEF_LASTS * Sim.DAY
	grief_name = a.name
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
	feeds_itself()
	var per_day := n / (1.0 - SEEK)
	if _water_said <= 0.0 and supply(Work.WATER) < per_day / WATER_DAYS:
		_water_said = 120.0
		World.say("crew", "Water is running low.", World.start_cell)
	if _food_said <= 0.0 and supply("meal") + supply("ration") * RATION_FOOD < per_day / FOOD_DAYS:
		_food_said = 120.0
		World.say("crew", "Food is running low.", World.start_cell)


# ---------------------------------------------------------------- idling

func _idle(a: Astronaut, dt: float) -> void:
	var doing := needs.want(a)
	if doing == "":
		doing = pastime.words(a)
	a.job_text = "Has no way out" if a.stuck else (doing if doing != "" else "Looking for work")
	if a.moving() or a.search != null:
		a.pose = ""
		return
	if a.plan.has("node"):
		pastime.arrive(a)
	if a.no_path:
		a.no_path = false
	_check_way_home(a, dt)
	a.wander_in -= dt
	if a.search != null:
		return
	if not Nav.can_rest(a.node):
		return
	var move: bool = _shares_cell(a) or World.object_at(Nav.cell(a.node), a.level) != null or World.at_door(Nav.cell(a.node), a.level)
	if move:
		a.wander_in = minf(a.wander_in, 0.0)
	if a.wander_in > 0.0:
		return
	pastime.choose(a, move)


func _shares_cell(a: Astronaut) -> bool:
	for o in astronauts:
		if o == a:
			return false
		if o.alive and o.carried_by == null and o.inside == 0 and not o.moving() and o.node == a.node:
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
	if _since_arrival < ARRIVAL_GAP - 0.01 or arrival_block() != "":
		return
	if candidates.is_empty():
		candidates = recruits.pair()
		if not _anyone_may_come():
			World.say("good", "Two astronauts are ready to join. Open Crew to pick one.", _landing_cell())
		candidates_ready.emit(candidates)
	if not candidates.is_empty() and _anyone_may_come():
		choose_candidate(0)


func _anyone_may_come() -> bool:
	return auto_choose or Sim.main == null or Sim.main.get("hud") == null


## Lets one of the candidates land and sends the other away. False when there is no such candidate, or no
## bed or not enough supplies any more; they go on waiting then.
func choose_candidate(index: int) -> bool:
	if index < 0 or index >= candidates.size() or arrival_block() != "":
		return false
	var who: Astronaut = candidates[index]
	candidates = []
	_spend(arrival_cost())
	_land(who)
	World.say("good", "%s has joined the crew." % who.name, who.cell())
	return true


## Enough for everyone, the newcomer included, for more than a day. Canteens count as much as storage.
func _supplies_allow() -> bool:
	var n := living() + 1
	return supply("meal") + supply("ration") >= FOOD_EACH * n and supply(Work.WATER) >= WATER_EACH * n


## Takes supplies out of storage and, for what is missing there, out of the canteens and the machines.
func _spend(cost: Dictionary) -> void:
	for item in cost:
		var left := int(cost[item])
		for places in [work.stores, work.canteens, work.tables()[-1]]:
			for id in places.keys():
				if left > 0:
					left -= World.take(places[id], item, left)


func _landing_cell() -> Vector2i:
	var at := World.start_cell
	var pads: Array = World.of_class("landing_pad")
	if pads.is_empty():
		pads = World.of_class("hub")
	if not pads.is_empty():
		at = Vector2i(pads[0].centre().round())
	return at


func _land(a: Astronaut) -> void:
	_since_arrival = 0.0
	_put_down(a, _landing_cell())
	a.landing = 1.5
	astronaut_arrived.emit(a)


func _relief_ship() -> void:
	var a := Astronaut.new()
	a.name = _pick_name()
	recruits.shape(a)
	_land(a)
	for item in ["ration", Work.WATER]:
		if Defs.items.has(item):
			World.refund(item, 6, a.cell())
	World.say("good", "A relief ship has landed.", World.start_cell)


# ---------------------------------------------------------------- drawing and saving

func collect_draw(view: WorldView, out: Array) -> void:
	var hud: Object = Sim.main.get("hud") if Sim.main != null else null
	var picked: Building = hud.card.building if hud != null and hud.get("card") != null else null
	if picked != null and work.reach.limited(picked):
		view.add_custom(out, Vector2.ZERO, 0.0, work.reach.paint.bind(view, picked), ON_GROUND)
	signs.collect(view, out)
	painter.collect(view, out)


## Jobs are not saved: everyone finds new work after loading. A player's order is kept, and those who are inside a
## building go on with what they do there.
func save_state() -> Dictionary:
	var list: Array = []
	for a in astronauts:
		var goal := -1
		var doing := {}
		if a.inside != 0 and indoors.doing(a) in ["drink", "eat", "sleep", "heal"]:
			var now: Dictionary = a.job["steps"][0]
			doing = {"kind": a.job["kind"], "do": now["do"], "item": now.get("item", ""), "taken": now.has("taken"),
				"paused": now.has("paused"), "busy": a.busy, "inside": a.inside, "indoor": a.indoor}
		for s in a.job.get("steps", []):
			if s["do"] == "goto":
				goal = int(s["node"])
		list.append(_person(a).merged({"node": a.next if a.next >= 0 else a.node, "alive": a.alive, "food": a.food, "water": a.water,
			"state": a.state, "carry": a.carry.duplicate(), "countdown": a.countdown, "awake": a.awake, "boost": a.boost,
			"facing": a.facing, "stuck": a.stuck, "cut_off": a.cut_off, "goal": goal, "doing": doing}))
	var stones: Array = []
	for g in graves:
		stones.append({"cell": World.pack(g["cell"]), "name": g["name"]})
	return {"astronauts": list, "graves": stones, "candidates": candidates.map(_person), "auto_choose": auto_choose,
		"roles_used": roles.used, "gear_heirs": gear.heirs.duplicate(true),
		"bubbles": bubbles, "bonds": bonds.save(), "fun": str(fun.state), "next_alert": diary._next_alert,
		"cheer_left": cheer_left, "grief_left": grief_left, "grief_name": grief_name, "arrival_in": _arrival_in, "since_arrival": _since_arrival,
		"empty_for": _empty_for, "food_said": _food_said, "water_said": _water_said, "rng": str(_rng.state)}


## What makes someone who they are, and how they are doing.
func _person(a: Astronaut) -> Dictionary:
	return {"name": a.name, "traits": a.traits.duplicate(), "skills": a.skills.duplicate(), "health": a.health,
		"conditions": a.conditions.duplicate(true), "mood": a.mood, "ate": a.ate, "ate_ago": a.ate_ago, "slept": a.slept,
		"toil": a.toil, "cold": a.cold, "care": a.care, "care_left": a.care_left,
		"look": a.look, "life": a.life.duplicate(), "born": a.born, "trim": a.trim, "arrived": a.arrived, "died": a.died, "cause": a.cause,
		"farewell": a.farewell.duplicate(true), "story": a.story.duplicate(true), "proud": a.proud.duplicate(), "builds": a.builds,
		"lands": a.lands.duplicate(), "home": a.home, "mourns": a.mourns, "mourns_left": a.mourns_left,
		"owns": a.owns.duplicate(), "music": a.music, "sessions": a.sessions,
		"role": a.role, "gear": a.gear.duplicate(), "gear_lock": a.gear_lock.duplicate(), "hair": a.hair, "nick": a.nick, "nicked": a.nicked}


func _load_person(a: Astronaut, e: Dictionary) -> void:
	a.name = e["name"]
	# Traits and conditions the game no longer knows are left out.
	a.traits = e.get("traits", []).filter(func(id: String) -> bool: return Traits.ALL.has(id))
	for s in a.skills:
		a.skills[s] = float(e.get("skills", {}).get(s, 0.0))
	for c in e.get("conditions", []):
		if Conditions.ALL.has(c["id"]):
			a.conditions.append({"id": c["id"], "severity": float(c["severity"])})
	a.health = float(e.get("health", 1.0))
	a.mood = float(e.get("mood", Mood.START))
	a.ate = e.get("ate", "")
	a.ate_ago = float(e.get("ate_ago", 0.0))
	a.slept = e.get("slept", false)
	a.toil = float(e.get("toil", 0.0))
	a.cold = float(e.get("cold", 0.0))
	a.care = float(e.get("care", 0.0))
	a.care_left = float(e.get("care_left", 0.0))
	var life_was: Dictionary = e.get("life", {})
	a.life = {}
	if life_was.has("line"):
		for k in ["line", "job", "hobby", "instrument"]:
			a.life[k] = str(life_was.get(k, ""))
		a.life["favourite"] = str(life_was.get("favourite", life_was.get("instrument", "")))
		a.life["plays"] = life_was.get("plays", false)
		Life.settle(a)
	a.sessions = int(e.get("sessions", 0))
	a.music = float(e.get("music", Life.first_skill(a)))
	var owned: Dictionary = e.get("owns", {})
	if Defs.items.has(owned.get("item", "")):
		a.owns = {"item": owned["item"], "day": int(owned.get("day", 1))}
	a.look = e.get("look", a.look)
	for k in ["born", "trim", "arrived", "died", "builds"]:
		a.set(k, int(e.get(k, 0)))
	a.role = e.get("role", "any")
	# Colonies from before hair had a colour: always the same one for a name.
	a.hair = int(e.get("hair", absi(hash(a.name)) % Life.Suit.Looks.HAIR.size()))
	a.nick = e.get("nick", "")
	a.nicked = e.get("nicked", false)
	a.gear = {}
	for slot in e.get("gear", {}):
		if GearDesk.is_gear(e["gear"][slot]):
			a.gear[slot] = e["gear"][slot]
	a.gear_lock = e.get("gear_lock", {}).duplicate()
	a.home = int(e.get("home", -1))
	a.cause = e.get("cause", "")
	a.farewell = e.get("farewell", [])
	a.story = e.get("story", []).map(_entry)
	a.proud = _entry(e["proud"]) if not e.get("proud", []).is_empty() else []
	a.lands = e.get("lands", []).map(func(i: float) -> int: return int(i))
	a.mourns = e.get("mourns", "")
	a.mourns_left = float(e.get("mourns_left", 0.0))
	a.changed()


## Takes up what someone was doing inside a building when the game was saved.
func _go_on(a: Astronaut, d: Dictionary) -> void:
	var b: Building = World.buildings.get(int(d.get("inside", 0)))
	if b == null or not a.able():
		return
	var step := {"do": d["do"], "b": b, "at": a.node}
	if d["item"] != "":
		step["item"] = d["item"]
	for k in ["taken", "paused"]:
		if d[k]:
			step[k] = true
	a.job = {"kind": d["kind"], "steps": [step]}
	a.busy = float(d["busy"])
	indoors.put_in(a, b, a.node)
	a.indoor = float(d["indoor"])


## Whole numbers come back from a save as fractions.
static func _entry(e: Array) -> Array:
	return [int(e[0]), e[1], int(e[2])]


func load_state(d: Dictionary) -> void:
	_clear()
	for e in d.get("candidates", []):
		var c := Astronaut.new()
		_load_person(c, e)
		candidates.append(c)
	auto_choose = d.get("auto_choose", false)
	bubbles = d.get("bubbles", true)
	roles.used = d.get("roles_used", false)
	gear.heirs = d.get("gear_heirs", {}).duplicate(true)
	gear.tidy()
	bonds.restore(d.get("bonds", {}))
	diary._next_alert = float(d.get("next_alert", 0.0))
	cheer_left = float(d.get("cheer_left", 0.0))
	grief_left = float(d.get("grief_left", 0.0))
	grief_name = d.get("grief_name", "")
	var plain: Array = []
	for e in d.get("astronauts", []):
		var a := Astronaut.new()
		_load_person(a, e)
		if not e.has("traits") and e["alive"]:
			plain.append(a)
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
		_go_on(a, e.get("doing", {}))
	for g in d.get("graves", []):
		graves.append({"cell": World.unpack(g["cell"]), "name": g["name"]})
	_arrival_in = float(d["arrival_in"])
	_since_arrival = float(d["since_arrival"])
	_empty_for = float(d["empty_for"])
	_food_said = float(d["food_said"])
	_water_said = float(d["water_said"])
	_rng.state = int(d["rng"])
	# A colony from before astronauts had traits.
	for a in plain:
		recruits.shape(a)
	# And one from before they had a life: what they did until now is lost, but not who they are.
	for a in astronauts + candidates:
		if a.life.is_empty():
			life.give(a)
		if a.lands.is_empty() and astronauts.has(a):
			a.lands = [World.biome_at(a.cell())]
	if d.has("fun"):
		fun.state = int(d["fun"])
	diary.look_up_stars()
	if astronauts.any(func(a: Astronaut) -> bool: return not a.alive):
		diary.open_memorial()
	_share_beds()
	for a in astronauts:
		mood.look(a)
