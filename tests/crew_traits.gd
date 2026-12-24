extends RefCounted
## What makes astronauts different: traits, skills, health, mood, and choosing who comes.

const Nav := preload("res://src/systems/crew/nav.gd")
const Traits := preload("res://src/data/traits.gd")
const Conditions := preload("res://src/data/conditions.gd")
const O := Vector2i(150, 150)

var fails: int = 0
var crew: Node


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func content() -> void:
	for id in ["ration", "meal", "drinking_water"]:
		if not Defs.items.has(id):
			Defs.add_item(id, {"shape": "food"})
	Defs.add_item("t_plate", {"name": "Test plate", "shape": "plate"})
	Defs.add_building("t_store", {"class": "storage", "height": "low", "capacity": 1000})
	Defs.add_building("t_hub", {"class": "hub", "size": Vector2i(2, 2), "capacity": 1000})
	Defs.add_building("t_wall", {"class": "deco", "build_time": 20.0})
	Defs.add_building("t_site", {"class": "deco", "cost": {"t_plate": 12}, "build_time": 1.0})
	Defs.add_building("t_low", {"class": "deco", "height": "low"})
	Defs.add_building("t_track", {"class": "track", "height": "low"})
	Defs.add_building("t_house", {"class": "habitat", "params": {"beds": 3}})
	Defs.add_building("t_medbay", {"class": "medbay", "params": {"beds": 1}})
	Defs.add_building("t_still", {"class": "machine", "machine": "purifier"})
	Defs.add_building("t_miner", {"class": "miner", "capacity": 10, "ports": [{"io": "out", "kind": "belt", "cell": Vector2i.ZERO, "dir": 0}], "params": {"rate": 0.0}})


## Flat, empty, lit ground with `n` plain astronauts and a hub with two beds.
func fresh(n: int, hub: bool = true) -> Building:
	World.reset(1)
	World.seen.fill(1)
	# Past the first minutes, in which accidents are held back.
	Sim.time = 4.0 * Sim.DAY
	crew.auto_choose = false
	for i in n:
		crew.spawn(O + Vector2i(-2 - i, 0), "T%d" % i)
		crew.astronauts[i].awake = 0.0
	return World.place("t_hub", O, 0, 0, true) if hub else null


func until(cond: Callable, seconds: float) -> float:
	for i in int(seconds * 10):
		if cond.call():
			return i * 0.1
		Sim.step(1)
	return seconds if cond.call() else -1.0


func give(a: Object, traits: Array) -> void:
	a.traits = traits
	a.changed()


func run(_main: Node) -> bool:
	crew = Sim.sys("crew")
	if crew == null:
		printerr("  FAIL: no crew system")
		return false
	_starting_pair()
	var systems: Array = Sim.systems
	Sim.systems = systems.filter(func(s: Dictionary) -> bool: return s["name"] == "crew")
	Sim.running = false
	content()
	for t in ["rolling", "carrying", "building", "walking", "needs", "sleeping", "sight", "care", "skills", "injury", "resting",
			"collapse", "accidents", "water", "cold", "mood", "mood_speed", "floor", "candidates", "saving", "old_save"]:
		var before := fails
		call("t_" + t)
		if fails > before:
			printerr("  in ", t)
	crew.auto_choose = false
	Sim.systems = systems
	return fails == 0


func _starting_pair() -> void:
	for seed_value in 12:
		Sim.main.new_game(seed_value + 1)
		var a: Object = crew.astronauts[0]
		var b: Object = crew.astronauts[1]
		var all: Array = a.traits + b.traits
		for id in ["slow_walker", "frail", "clumsy", "two_left_hands", "weak_arms", "big_appetite", "dry_throat"]:
			check(not all.has(id), "the first two are spared %s" % id)
		check(a.skills["building"] >= 2.0 and b.skills["hauling"] >= 2.0 and a.traits[0] != b.traits[0], "one builds and one carries")
		check(a.mod("carry", 4) >= 4 and a.mod("pace") >= 1.0, "nothing holds them back")
	Sim.main.new_game(1)
	var first: Array = [crew.astronauts[0].traits, crew.astronauts[0].skills, crew.astronauts[1].name]
	Sim.main.new_game(1)
	check([crew.astronauts[0].traits, crew.astronauts[0].skills, crew.astronauts[1].name] == first, "the same seed gives the same crew")


func t_rolling() -> void:
	fresh(0)
	var seen := {}
	for i in 500:
		var a: Object = crew.Astronaut.new()
		crew.recruits.shape(a)
		var good: int = a.traits.filter(func(id: String) -> bool: return Traits.ALL[id]["good"]).size()
		check(a.traits.size() in [2, 3] and good >= 1 and good < a.traits.size(), "a strength and a weakness: %s" % [a.traits])
		for j in a.traits.size():
			seen[a.traits[j]] = true
			for k in j:
				check(not Traits.clash(a.traits[j], a.traits[k]), "no contradiction: %s" % [a.traits])
		for s in a.skills:
			check(a.skills[s] >= 0.0 and a.skills[s] <= 3.0, "beginners start between 0 and 3")
	check(seen.size() == Traits.ALL.size(), "every trait turns up, %d of %d" % [seen.size(), Traits.ALL.size()])
	for id in Traits.ALL:
		var t: Dictionary = Traits.ALL[id]
		check(t["desc"].ends_with(".") and not t["effects"].is_empty(), "%s says what it does" % id)
		for c in t["conflicts"]:
			check(Traits.ALL.has(c), "%s conflicts with something that exists" % id)


## The largest load seen on the way to a site that needs twelve plates.
func biggest_load(traits: Array) -> int:
	var hub := fresh(1)
	hub.inv = {"t_plate": 12}
	give(crew.astronauts[0], traits)
	var site := World.place("t_site", O + Vector2i(8, 0))
	var most := 0
	for i in 600:
		Sim.step(1)
		most = maxi(most, crew.astronauts[0].carried_count())
	check(site.built and World.stock("t_plate") == 0, "the site gets exactly its parts")
	return most


func t_carrying() -> void:
	check(biggest_load([]) == 4, "four items at a time")
	check(biggest_load(["strong_back"]) == 6, "six with a strong back")
	check(biggest_load(["weak_arms"]) == 3, "three with weak arms")
	fresh(1)
	give(crew.astronauts[0], ["strong_back"])
	var miner := World.place("t_miner", O + Vector2i(6, 0), 0, 0, true)
	var store := World.place("t_store", O + Vector2i(3, 0), 0, 0, true)
	miner.outbuf = {"t_plate": 6}
	check(until(func() -> bool: return crew.astronauts[0].carried_count() == 6, 20.0) > 0.0, "hauls six too")
	check(until(func() -> bool: return int(store.inv.get("t_plate", 0)) == 6, 20.0) > 0.0, "and delivers them")


func build_time(traits: Array, skill: float = 0.0) -> float:
	fresh(1)
	var a: Object = crew.astronauts[0]
	give(a, traits)
	a.skills["building"] = skill
	var site := World.place("t_wall", O + Vector2i(-3, 1))
	until(func() -> bool: return site.progress > 0.0, 10.0)
	return until(func() -> bool: return site.built, 60.0)


func t_building() -> void:
	var plain := build_time([])
	check(absf(build_time(["quick_hands"]) - plain / 1.3) < 0.5, "quick hands build faster")
	check(absf(build_time(["two_left_hands"]) - plain / 0.8) < 0.6, "two left hands build slower")
	check(absf(build_time([], 10.0) - plain / 1.5) < 0.5, "a veteran builds half as fast again")


func walk_time(traits: Array, rough: bool = false, carry: bool = false, skill: float = 0.0) -> float:
	fresh(1, false)
	if rough:
		World.terrain.fill(World.T.ROUGH)
	var a: Object = crew.astronauts[0]
	give(a, traits)
	a.skills["hauling"] = skill
	if carry:
		a.carry = {"t_plate": 2}
	a.put_at(Nav.node(O))
	crew.send_to(a, O + Vector2i(24, 0))
	return until(func() -> bool: return a.pos.x >= O.x + 24, 40.0)


func t_walking() -> void:
	var plain := walk_time([])
	check(absf(walk_time(["slow_walker"]) - plain / 0.8) < 0.4, "a slow walker takes longer")
	check(absf(walk_time(["long_legs"]) - plain / 1.15) < 0.4, "long legs help")
	var rough := walk_time([], true)
	check(rough > plain * 1.8 and walk_time(["pathfinder"], true) < plain * 1.1, "rough ground does not slow a pathfinder")
	check(absf(walk_time([], false, true, 10.0) - plain / 1.5) < 0.4, "a practised hauler is quick with a load")


func t_needs() -> void:
	fresh(4)
	var a: Array = crew.astronauts
	give(a[1], ["light_eater"]); give(a[2], ["big_appetite"]); give(a[3], ["dry_throat"])
	Sim.step(1000)
	var used: float = 1.0 - a[0].food
	check(is_equal_approx((1.0 - a[1].food) / used, 0.75) and is_equal_approx((1.0 - a[2].food) / used, 1.25), "hunger comes slower or faster")
	check(is_equal_approx((1.0 - a[3].water) / (1.0 - a[0].water), 1.2), "and thirst")


func sleep_time(traits: Array) -> float:
	fresh(1)
	var a: Object = crew.astronauts[0]
	give(a, traits)
	a.awake = Sim.DAY
	until(func() -> bool: return a.job.get("kind", "") == "sleep" and a.busy > 0.0, 15.0)
	return until(func() -> bool: return a.job.is_empty(), 60.0)


func t_sleeping() -> void:
	check(absf(sleep_time([]) - 20.0) < 0.5 and absf(sleep_time(["night_owl"]) - 10.0) < 0.5, "a night owl sleeps half as long")
	check(absf(sleep_time(["heavy_sleeper"]) - 40.0) < 0.5, "a heavy sleeper twice as long")


func t_sight() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	check(a.sight(8.0) == 8.0, "eight cells")
	give(a, ["pathfinder"])
	check(a.sight(8.0) == 11.0, "three more for a pathfinder")
	give(a, [])
	a.skills["scouting"] = 10.0
	check(a.sight(8.0) == 12.0, "half as far again for a veteran scout")
	var explore := Sim.sys("explore")
	if explore == null:
		return
	World.seen.fill(0)
	a.skills["scouting"] = 0.0
	give(a, ["pathfinder"])
	explore._last.clear()
	for i in 3:
		World.tick += 1
		explore._watch_crew()
	var c: Vector2i = a.cell()
	check(World.is_seen(c + Vector2i(0, 11)) and not World.is_seen(c + Vector2i(0, 12)), "and the shadow lifts that far")
	check(a.skills["scouting"] > 0.3, "uncovering land is practice")


func t_care() -> void:
	var took: Array = []
	for traits in [[], ["medic"]]:
		fresh(2)
		var v: Object = crew.astronauts[0]
		var helper: Object = crew.astronauts[1]
		give(helper, traits)
		crew.health.afflict(v, "bruised_ribs", "", 0.95)
		check(until(func() -> bool: return helper.job.get("kind", "") == "treat" and helper.busy > 0.0, 20.0) > 0.0, "someone looks after the injured")
		took.append(until(func() -> bool: return v.care_left > 0.0, 20.0))
		check(helper.skills["medicine"] > 0.3, "and learns from it")
		took.append(v.care)
	check(took[0] > took[2] * 1.8 and took[3] == took[1] * 2.0, "a medic is twice as fast: %s" % [took])


func t_skills() -> void:
	var hub := fresh(1)
	hub.inv = {"t_plate": 12}
	var a: Object = crew.astronauts[0]
	var site := World.place("t_site", O + Vector2i(8, 0))
	var wall := World.place("t_wall", O + Vector2i(8, 3))
	until(func() -> bool: return site.built and wall.built, 90.0)
	check(a.skills["building"] > 0.3 and a.skills["hauling"] >= 0.09, "work is practice: %s" % a.skills)
	for i in 2000:
		a.practise("building", 1.0)
	check(a.skills["building"] == 10.0, "ten is the top")
	a.skills["hauling"] = 0.0
	give(a, ["quick_study"])
	a.practise("hauling", 0.1)
	check(is_equal_approx(a.skills["hauling"], 0.15), "a quick study learns faster")


## Seconds until a sprained ankle lets them get up again, by where they can rest.
func healing(place: String) -> float:
	fresh(1, place != "")
	var a: Object = crew.astronauts[0]
	if place == "medbay":
		World.place("t_medbay", O + Vector2i(-4, 0), 0, 0, true)
	crew.health.afflict(a, "sprained_ankle", "", 0.9)
	a.health = 0.4
	return until(func() -> bool: return not crew.Health.needs_rest(a), 600.0)


func t_injury() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	crew.health.afflict(a, "sprained_ankle", "", 0.5)
	check(is_equal_approx(crew.pace(a), 0.7) and a.health < 0.9, "a sprained ankle slows and costs health")
	check(a.job.is_empty() and not crew.Health.needs_rest(a), "a minor one does not stop work")
	give(a, ["frail"])
	var before: float = a.health
	crew.health.hurt(a, 0.1)
	check(absf(before - a.health - 0.143) < 0.001, "the frail lose more")
	for i in int(Sim.DAY * 2):
		a.food = 1.0; a.water = 1.0
		Sim.step(10)
	check(a.conditions.is_empty() and crew.pace(a) == 1.0, "it heals by itself in time")


func t_resting() -> void:
	var floor_time := healing("")
	var bed := healing("bed")
	var bay := healing("medbay")
	check(bay > 0.0 and bed > bay * 1.8 and floor_time > bed * 1.8, "a medical bay heals fastest, then a bed: %s %s %s" % [bay, bed, floor_time])
	fresh(1)
	var a: Object = crew.astronauts[0]
	crew.health.afflict(a, "bruised_ribs", "", 0.95)
	Sim.step(2)
	check(a.job.get("kind", "") == "rest", "the badly hurt lie down on their own")
	a.water = 0.2
	World.of_class("hub")[0].inv = {"drinking_water": 5}
	check(until(func() -> bool: return a.water > 0.9, 20.0) > 0.0, "but get up to drink")
	check(until(func() -> bool: return a.job.get("kind", "") == "rest", 10.0) >= 0.0, "and lie down again")
	# Too few beds: the one who needs it gets it.
	fresh(3)
	crew.health.afflict(crew.astronauts[2], "bruised_ribs", "", 0.95)
	Sim.step(1)
	check(crew.astronauts[2].has_bed and not crew.astronauts[1].has_bed, "the injured get a bed first")


func t_collapse() -> void:
	var hub := fresh(2)
	hub.inv = {"drinking_water": 9, "ration": 9}
	var a: Object = crew.astronauts[0]
	crew.health.afflict(a, "bruised_ribs", "", 0.9)
	# A player who keeps sending them on wears them down.
	var start: float = a.health
	crew.send_to(a, O + Vector2i(60, 0))
	Sim.step(150)
	check(a.health < start, "a serious injury drains health without rest")
	crew.health.hurt(a, 2.0)
	check(a.state == "collapsed" and a.health == 0.0, "no health, no strength to stand")
	check(until(func() -> bool: return a.state == "fine", 60.0) > 0.0, "the usual rescue helps")
	check(a.health >= 0.39 and not crew.Health.has_serious(a), "enough to walk to a bed")
	Sim.step(3)
	check(a.job.get("kind", "") == "rest", "where they go next")
	check(until(func() -> bool: return crew.Health.rested(a), 200.0) > 0.0, "and get well")


class Trains extends Node:
	var here := false

	func train_near(_c: Vector2i, _n: int) -> bool:
		return false

	func train_at(_c: Vector2i, _l: int = 0) -> bool:
		return here


func t_accidents() -> void:
	# Hops: harmless when rested, risky when exhausted, twice as much for the clumsy.
	var falls: Array = []
	for who in [[[], 0.5], [[], 1.8], [["clumsy"], 1.8]]:
		fresh(1)
		var a: Object = crew.astronauts[0]
		give(a, who[0])
		a.awake = who[1] * Sim.DAY
		var n := 0
		for i in 3000:
			crew.health.landed(a)
			if not a.conditions.is_empty():
				n += 1
				a.conditions.clear()
				a.changed()
				a.health = 1.0
		falls.append(n)
	check(falls[0] == 0 and falls[1] > 80 and falls[1] < 170 and falls[2] > falls[1] * 1.5, "bad landings: %s" % [falls])
	# A train comes while someone is on the track.
	var fake := Trains.new()
	var real: Variant = Sim._by_name.get("trains")
	Sim._by_name["trains"] = fake
	fresh(1)
	var b: Object = crew.astronauts[0]
	for y in range(-9, 10):
		World.place("t_track", O + Vector2i(-6, y), 0, 0, true)
	crew.send_to(b, O + Vector2i(-9, 0))
	check(until(func() -> bool: return b.lift > 20.0, 5.0) > 0.0 and b.conditions.is_empty(), "test setup: over the track")
	fake.here = true
	Sim.step(1)
	check(b.conditions.size() == 1 and b.conditions[0]["id"] == "bruised_ribs" and b.able(), "a train that comes hurts them, once: %s" % [b.conditions])
	Sim.step(5)
	check(b.conditions.size() == 1 and b.health > 0.55, "but does not kill")
	if real == null: Sim._by_name.erase("trains")
	else: Sim._by_name["trains"] = real
	fake.free()
	# Working on and on without sleep.
	fresh(1)
	b = crew.astronauts[0]
	b.job = {"kind": "build", "steps": []}
	b.awake = 1.5 * Sim.DAY
	for i in 2000:
		crew.health.tick(b, 1.0)
	check(b.conditions.is_empty(), "a long day is no danger")
	b.awake = 2.1 * Sim.DAY
	for i in 2000:
		if b.conditions.is_empty():
			crew.health.tick(b, 1.0)
	check(not b.condition("strained_back").is_empty() and b.hands(4) == 2, "two days and more strain the back")


func t_water() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	check(not crew.health.unclean(), "the packed water is clean")
	var still := World.place("t_still", O + Vector2i(6, 6), 0, 0, true)
	still.recipe = "drinking_water"
	check(crew.health.unclean() and crew.describe(still) != "", "water from a still is not, and its card says so")
	var bugs := 0
	for i in 2000:
		crew.health.drank(a)
		if not a.conditions.is_empty():
			bugs += 1
			a.conditions.clear()
			a.changed()
			a.health = 1.0
	check(bugs > 30 and bugs < 95, "a small chance each time: %d in 2000" % bugs)
	give(a, ["iron_stomach"])
	var few := 0
	for i in 2000:
		crew.health.drank(a)
		if not a.conditions.is_empty():
			few += 1
			a.conditions.clear()
			a.changed()
			a.health = 1.0
	check(few < bugs / 2, "an iron stomach helps: %d" % few)


func t_cold() -> void:
	fresh(2)
	World.biome.fill(3)
	# The middle of a clear day.
	Sim.time = 4.3 * Sim.DAY
	var a: Object = crew.astronauts[0]
	var b: Object = crew.astronauts[1]
	give(b, ["feels_cold"])
	for x in [a, b]:
		x.put_at(Nav.node(O + Vector2i(60, 2 * crew.astronauts.find(x))))
		for i in 90:
			crew.health.tick(x, 1.0)
	check(a.conditions.is_empty() and not b.condition("frostnip").is_empty(), "the cold gets to some sooner")
	var so_far: float = a.cold
	a.cold = 0.0
	crew.health.tick(a, 1.0)
	var by_day: float = a.cold
	Sim.time = 4.85 * Sim.DAY
	a.cold = 0.0
	crew.health.tick(a, 1.0)
	check(is_equal_approx(by_day, 1.0) and a.cold > 2.0, "and nights are colder: %.2f and %.2f" % [by_day, a.cold])
	a.cold = so_far
	Sim.time = 4.3 * Sim.DAY
	for i in 70:
		crew.health.tick(a, 1.0)
	check(not a.condition("frostnip").is_empty(), "and to everyone in the end")
	fresh(1)
	World.biome.fill(3)
	for i in 200:
		crew.health.tick(crew.astronauts[0], 1.0)
	check(crew.astronauts[0].conditions.is_empty(), "not near a bed")


## The mood an astronaut settles at.
func settle(a: Object) -> float:
	for i in 600:
		a.ate_ago = 0.0
		a.toil = 0.0
		crew.mood.tick(a, 1.0)
	return a.mood


func t_mood() -> void:
	fresh(2)
	Sim.step(1)
	var a: Object = crew.astronauts[0]
	var base := settle(a)
	a.ate = "meal"
	var fed := settle(a)
	a.ate = "ration"
	check(fed > base and settle(a) < base, "hot meals cheer, rations do not")
	a.ate = ""
	a.has_bed = false
	check(settle(a) < base - 0.15 and a.mood_why[0][0] == "Sleeping on the floor", "the floor is the first thing they mention: %s" % [a.mood_why])
	a.has_bed = true
	crew.cheer_left = 1000.0
	var cheered := settle(a)
	give(a, ["music_lover"])
	check(cheered > base and settle(a) > cheered + 0.05, "a shipment lifts everyone, a music lover most")
	crew.cheer_left = 0.0
	give(a, ["gloomy"])
	check(settle(a) < base, "some are gloomy by nature")
	give(a, ["homesick"])
	check(is_equal_approx(snappedf(settle(a), 0.01), snappedf(base, 0.01)), "at home the homesick are fine")
	a.pos = Vector2(World.start_cell) + Vector2(50, 0)
	check(settle(a) < base - 0.2, "far away they are not")
	a.put_at(Nav.node(O + Vector2i(-2, 0)))
	give(a, [])
	crew.crowded = true
	var tight := settle(a)
	give(a, ["loner"])
	check(tight < base and settle(a) < tight - 0.15, "a loner minds a full house most")
	crew.crowded = false
	give(a, [])
	crew.health.afflict(a, "sprained_ankle", "", 0.5)
	check(settle(a) < base, "pain spoils the mood")
	fresh(2)
	crew.astronauts[1].water = 0.0
	Sim.step(1)
	crew.astronauts[1].countdown = 0.0
	Sim.step(1)
	crew.mood.look(crew.astronauts[0])
	check(crew.astronauts[0].mood_why.any(func(w: Array) -> bool: return w[0] == "Misses T1" and w[1] < 0.0), "a death is mourned")


func t_mood_speed() -> void:
	fresh(1)
	Sim.step(1)
	var a: Object = crew.astronauts[0]
	a.mood = 0.5
	var usual: float = crew.work_speed(a)
	a.mood = 1.0
	check(is_equal_approx(crew.work_speed(a), usual * 1.1), "the happy work a tenth faster")
	a.mood = 0.0
	check(is_equal_approx(crew.work_speed(a), usual * 0.8), "the miserable a fifth slower")
	a.awake = Sim.DAY
	until(func() -> bool: return a.job.get("kind", "") == "sleep" and a.busy > 0.0, 15.0)
	check(a.busy > 27.0, "and take longer breaks")


func t_floor() -> void:
	fresh(1, false)
	var a: Object = crew.astronauts[0]
	a.awake = 1.5 * Sim.DAY
	Sim.step(3)
	check(a.job_text == "No free bed: sleeping on the floor", "without a bed or a hub they rest where they are: " + a.job_text)
	Sim.step(230)
	check(a.awake < 0.5 * Sim.DAY and a.awake > 0.25 * Sim.DAY, "but not as well")


func t_candidates() -> void:
	var hub := fresh(2)
	World.place("t_house", O + Vector2i(5, 5), 0, 0, true)
	hub.inv = {"meal": 40, "drinking_water": 60}
	var offers: Array = []
	var note := func(list: Array) -> void: offers.append(list.size())
	crew.candidates_ready.connect(note)
	Sim.step(950)
	check(offers == [2] and crew.candidates.size() == 2 and crew.living() == 2, "two offer to come and nobody lands yet: %s" % [offers])
	var list: Array = crew.candidates
	if list.size() == 2:
		check(list[0].name != list[1].name and list[0].traits[0] != list[1].traits[0], "two different people")
	for a in crew.astronauts:
		a.food = 1.0; a.water = 1.0
	Sim.step(1200)
	check(offers == [2] and crew.candidates == list and crew.living() == 2, "they wait as long as it takes")
	check(not crew.choose_candidate(2) and not crew.choose_candidate(-1), "there is no third")
	var water := World.stock("drinking_water")
	hub.inv["drinking_water"] = 0
	check(not crew.choose_candidate(1) and crew.candidates.size() == 2, "nobody lands without supplies")
	hub.inv["drinking_water"] = water
	var food := World.stock("meal")
	check(crew.choose_candidate(1), "choosing works")
	check(crew.living() == 3 and crew.astronauts[2] == list[1] and crew.candidates.is_empty(), "the chosen one lands, the other is gone")
	check(World.stock("meal") == food - 2 and World.stock("drinking_water") == water - 2, "for the usual price")
	crew.auto_choose = true
	Sim.step(1300)
	check(crew.living() == 4 and crew.candidates.is_empty(), "with anyone welcome the next one simply lands")
	check(crew.astronauts[3].traits.size() >= 2, "with traits of their own")
	crew.auto_choose = false
	crew.candidates_ready.disconnect(note)


func t_saving() -> void:
	fresh(2)
	var a: Object = crew.astronauts[0]
	crew.recruits.shape(a)
	a.skills["hauling"] = 7.25
	a.ate = "meal"; a.ate_ago = 12.0; a.toil = 33.0; a.cold = 5.0; a.slept = true
	a.mood = 0.72
	crew.health.afflict(a, "sprained_ankle", "", 0.5)
	crew.health.treat(a, 1.4)
	crew.candidates = crew.recruits.pair()
	crew.cheer_left = 50.0; crew.grief_left = 20.0; crew.grief_name = "Gone"
	crew.auto_choose = true
	var keep: Dictionary = crew._person(a)
	var waiting: Array = crew.candidates.map(crew._person)
	var d: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	crew.auto_choose = false
	check(World.load_dict(d), "the save loads")
	var b: Object = crew.astronauts[0]
	check(b != a and str(crew._person(b)) == str(keep), "everything about them is kept:\n    %s\n    %s" % [crew._person(b), keep])
	check(is_equal_approx(b.mod("pace"), a.mod("pace")), "with its effects")
	check(str(crew.candidates.map(crew._person)) == str(waiting), "the candidates still wait")
	check(crew.auto_choose and crew.cheer_left == 50.0 and crew.grief_left == 20.0 and crew.grief_name == "Gone", "and the colony remembers")
	crew.auto_choose = false


func t_old_save() -> void:
	fresh(3)
	crew.astronauts[2].alive = false
	crew.astronauts[2].state = "dead"
	var d: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	var old: Dictionary = d["systems"]["crew"]
	for k in ["candidates", "auto_choose", "cheer_left", "grief_left", "grief_name"]:
		old.erase(k)
	for e in old["astronauts"]:
		for k in ["traits", "skills", "health", "conditions", "mood", "ate", "ate_ago", "slept", "toil", "cold", "care", "care_left"]:
			e.erase(k)
	check(World.load_dict(d), "a save from before loads")
	for i in 2:
		var a: Object = crew.astronauts[i]
		check(a.name == "T%d" % i and a.traits.size() >= 2 and a.health == 1.0 and a.conditions.is_empty(), "%s gets traits and good health" % a.name)
	check(crew.candidates.is_empty() and not crew.auto_choose, "and nobody waits")
	Sim.step(50)
