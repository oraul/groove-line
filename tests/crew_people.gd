extends RefCounted
## Who the astronauts are: lives, stories, bubbles, friends and rivals, pastimes and the memorial.

const Nav := preload("res://src/systems/crew/nav.gd")
const Chatter := preload("res://src/data/chatter.gd")
const O := Vector2i(150, 150)

var fails: int = 0
var crew: Node
var main: Node
var alerts: Array = []


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func content() -> void:
	for id in ["ration", "meal", "drinking_water"]:
		if not Defs.items.has(id):
			Defs.add_item(id, {"shape": "food"})
	Defs.add_item("t_plate", {"name": "Test plate", "shape": "plate"})
	Defs.add_building("t_hub", {"class": "hub", "size": Vector2i(2, 2), "capacity": 1000})
	Defs.add_building("t_small", {"name": "Test shed", "class": "deco", "cost": {"t_plate": 2}, "build_time": 1.0})
	Defs.add_building("t_big", {"name": "Test hall", "class": "deco", "cost": {"t_plate": 64}, "build_time": 9.0})
	Defs.add_building("t_house", {"class": "habitat", "params": {"beds": 6}})


func fresh(n: int, hub: bool = true) -> Building:
	World.reset(1)
	World.seen.fill(1)
	Sim.time = 0.0
	crew.auto_choose = false
	crew.bubbles = true
	alerts.clear()
	for i in n:
		crew.spawn(O + Vector2i(-2 - i, 0), "T%d" % i)
		var a: Object = crew.astronauts[i]
		a.awake = 0.0
		a.born = 0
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
	crew.bonds._paces.clear()


func bond(a: Object, b: Object, value: float) -> void:
	crew.bonds.all[crew.bonds.key(a, b)] = value


func tells(a: Object, part: String) -> bool:
	return a.story.any(func(e: Array) -> bool: return e[1].contains(part))


func feels(a: Object, part: String) -> bool:
	crew.mood.look(a)
	return a.mood_why.any(func(w: Array) -> bool: return w[0].contains(part))


func run(m: Node) -> bool:
	main = m
	crew = Sim.sys("crew")
	if crew == null:
		printerr("  FAIL: no crew system")
		return false
	_first_two()
	var systems: Array = Sim.systems
	Sim.systems = systems.filter(func(s: Dictionary) -> bool: return s["name"] == "crew")
	Sim.running = false
	content()
	World.alert.connect(_heard)
	for t in ["lives", "names", "texts", "colours", "building", "last_part", "hurt", "rescue", "finding", "shipment", "lands", "birthday",
			"log_length", "shared_log", "bonds", "traits_exist", "few_friends", "trait_pairs", "friends", "rivals", "beds", "memorial", "pools", "pool_moods", "bubble_rate",
			"bubble_hiding", "chat", "pastimes", "early_night", "watching", "saving", "old_save"]:
		var before := fails
		call("t_" + t)
		if fails > before:
			printerr("  in ", t)
	World.alert.disconnect(_heard)
	Sim.systems = systems
	return fails == 0


func _heard(_kind: String, text: String, _cell: Vector2i) -> void:
	alerts.append(text)


func _first_two() -> void:
	main.new_game(4)
	var tell := func() -> Array: return crew.astronauts.map(func(a: Object) -> Array: return [a.name, a.life, a.born, a.trim, a.story])
	var first: Array = tell.call()
	for a in crew.astronauts:
		check(a.life["line"].length() > 40 and a.arrived == 1 and tells(a, "Landed"), "%s has a life and a first entry" % a.name)
	check(crew.astronauts[0].trim != crew.astronauts[1].trim, "in different colours")
	main.new_game(4)
	check(str(tell.call()) == str(first), "the same seed gives the same people")
	main.new_game(1)


# ---------------------------------------------------------------- lives

func t_lives() -> void:
	fresh(0)
	var jobs := {}
	var players := 0
	for i in 300:
		var a: Object = crew.Astronaut.new()
		a.name = "Ada"
		crew.recruits.shape(a)
		var life: Dictionary = a.life
		var job: Dictionary = Chatter.JOBS.filter(func(j: Dictionary) -> bool: return j["name"] == life["job"])[0]
		jobs[life["job"]] = true
		check(not job.get("never", []).any(func(t: String) -> bool: return a.traits.has(t)), "no %s with %s" % [life["job"], a.traits])
		check(not job.has("only") or job["only"].any(func(t: String) -> bool: return a.traits.has(t)), "%s takes %s: %s" % [life["job"], job.get("only"), a.traits])
		if a.traits.has("medic"):
			check(job.get("only", []).has("medic"), "a medic worked as one, not as %s" % life["job"])
		if a.traits.has("music_lover"):
			check(life["plays"], "a music lover plays something")
		if job.has("plays"):
			check(life["plays"] and life["instrument"] == job["plays"], "a %s plays the %s" % [life["job"], job["plays"]])
		var hobby: Array = Chatter.HOBBIES.filter(func(h: Array) -> bool: return h[0] == life["hobby"])[0]
		check(not hobby[1].any(func(t: String) -> bool: return a.traits.has(t)), "hobby %s with %s" % [life["hobby"], a.traits])
		check(life["line"].contains(life["job"]) and life["line"].contains(life["instrument"]) and life["line"].ends_with(".") \
				and not life["line"].contains("{"), "the line tells it: " + life["line"])
		check(a.born >= 1 and a.born <= crew.Life.YEAR, "a birthday")
		players += int(life["plays"])
	check(jobs.size() > 30 and players > 90 and players < 220, "a varied crew: %d jobs, %d players" % [jobs.size(), players])


func t_names() -> void:
	fresh(0)
	check(crew.NAMES.size() >= 60, "enough names: %d" % crew.NAMES.size())
	var all := {}
	for n in crew.NAMES:
		all[n] = true
	check(all.size() == crew.NAMES.size(), "no name twice in the list")
	var used := {}
	for i in 60:
		used[crew.spawn(O + Vector2i(i % 10, 4 + i / 10)).name] = true
	check(used.size() == 60, "nobody shares a name, not even with the dead")


func t_texts() -> void:
	var n := 0
	for pool in Chatter.SAY:
		for t in Chatter.SAY[pool]:
			n += 1
			check(t.split(" ").size() <= 6 and not t.contains("!"), "short and calm: " + t)
	check(n >= 150, "%d things to say" % n)
	for list in [Chatter.CHATS, Chatter.BICKER]:
		for c in list:
			check(c.size() == 2 and c[0].split(" ").size() <= 6 and c[1].split(" ").size() <= 6, "a line and an answer: %s" % [c])


func t_colours() -> void:
	fresh(0)
	var worn := {}
	for i in crew.life.Suit.COLORS.size():
		worn[crew.spawn(O + Vector2i(i, 5)).trim] = true
	check(worn.size() == crew.life.Suit.COLORS.size(), "a colour each while there are enough")
	for s in crew.life.Suit.TALL:
		check(crew.life.Suit.frame(s) >= 0, "the coloured trim fits the picture %s" % s)
	check(crew.life.Suit.mask() != null and crew.life.Suit.mask().get_width() == 8 * crew.life.Suit.WIDE, "the trim can be read")
	check(crew.Life.face("Bruno") == "astronautB" and crew.Life.face("Ada") == "astronautA", "a face that goes with the name")


# ---------------------------------------------------------------- the log

func t_building() -> void:
	var hub := fresh(1)
	hub.inv = {"t_plate": 200}
	var a: Object = crew.astronauts[0]
	World.place("t_small", O + Vector2i(5, 0))
	check(until(func() -> bool: return a.builds == 1, 60.0) > 0.0 and tells(a, "First job done: the test shed."), "the first thing built is remembered: %s" % [a.story])
	World.place("t_small", O + Vector2i(5, 2))
	until(func() -> bool: return a.builds == 2, 60.0)
	check(a.story.size() == 1, "the next one is not")
	World.place("t_big", O + Vector2i(-5, 4))
	check(until(func() -> bool: return a.builds == 3, 200.0) > 0.0 and tells(a, "Finished the colony's first test hall."), "a first of something big is")


func t_last_part() -> void:
	var hub := fresh(1)
	hub.inv = {"t_plate": 200}
	var a: Object = crew.astronauts[0]
	World.place("t_big", O + Vector2i(5, 0))
	check(until(func() -> bool: return tells(a, "Carried the last test plate for the test hall."), 200.0) > 0.0, "the last part for something big: %s" % [a.story])
	check(a.proud[1].begins_with("Carried the last"), "is something to be proud of")


func t_hurt() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	crew.health.afflict(a, "sprained_ankle", "", 0.02)
	check(tells(a, "Got a sprained ankle."), "an injury is noted")
	check(until(func() -> bool: return a.conditions.is_empty(), 60.0) > 0.0 and tells(a, "after a sprained ankle."), "and getting over it: %s" % [a.story])


func t_rescue() -> void:
	var hub := fresh(3)
	hub.inv = {"ration": 5, "drinking_water": 5}
	var a: Array = crew.astronauts
	a[1].put_at(Nav.node(O + Vector2i(-6, 0)))
	a[2].put_at(Nav.node(O + Vector2i(-9, 0)))
	bond(a[0], a[2], 0.8)
	a[0].water = 0.0
	Sim.step(2)
	check(a[2].job.get("kind", "") == "rescue" and a[1].job.get("kind", "") != "rescue", "a friend comes first, even from further away")
	check(until(func() -> bool: return a[0].state == "fine", 60.0) > 0.0, "and helps")
	check(tells(a[0], "T2 came to help.") and tells(a[2], "Got to T0 in time.") and a[2].proud[2] == 7, "both remember it")
	fresh(2)
	World.of_class("hub")[0].inv = {"ration": 5, "drinking_water": 5}
	a = crew.astronauts
	a[0].water = 0.0
	until(func() -> bool: return a[0].state == "collapsed", 5.0)
	until(func() -> bool: return a[0].state == "fine", 60.0)
	check(crew.bonds.between(a[0], a[1]) >= 0.4, "a rescue brings people closer")


func t_finding() -> void:
	fresh(2)
	var a: Object = crew.astronauts[0]
	World.deposits.clear()
	var c := O + Vector2i(-2, 8)
	World.deposits[c] = {"item": "t_plate", "quality": 1, "found": true, "quality_known": false}
	crew.diary.found("t_plate", [c])
	check(tells(a, "Found the colony's first test plate."), "whoever is nearest found it: %s" % [a.story])
	var far := O + Vector2i(60, 60)
	World.deposits[far] = {"item": "t_plate", "quality": 1, "found": true, "quality_known": false}
	var before: int = a.story.size() + crew.astronauts[1].story.size()
	crew.diary.found("t_plate", [far])
	check(a.story.size() + crew.astronauts[1].story.size() == before, "what a radar finds far away is nobody's")
	crew.remember(a, "Saw something odd.", 5)
	check(tells(a, "Saw something odd.") and a.proud[1] == "Saw something odd.", "other systems can add to a story")


func t_shipment() -> void:
	fresh(1)
	crew._on_shipment(2)
	check(crew.cheer_left > 0.0 and tells(crew.astronauts[0], "shipment 3"), "a shipment is noted: %s" % [crew.astronauts[0].story])


func t_lands() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	Sim.step(20)
	check(a.story.is_empty(), "home is not news")
	World.biome.fill(3)
	Sim.step(20)
	check(tells(a, "First steps on the %s." % Defs.biomes[3]["name"].to_lower()) and a.lands == [0, 3], "new land is")
	check(crew.talk.contexts(a).has("land_3"), "and they talk about it")
	Sim.step(20)
	check(a.story.size() == 1, "once")


func t_birthday() -> void:
	fresh(2)
	var a: Array = crew.astronauts
	a[1].born = 3
	Sim.time = Sim.DAY * 1.99
	Sim.step(40)
	check(crew.diary.stars == ["T1"] and tells(a[1], "Had a birthday") and not tells(a[0], "Had a birthday"), "day 3 is a birthday: %s" % [crew.diary.stars])
	check(feels(a[1], "It is their birthday") and feels(a[0], "T1 has a birthday"), "everybody likes it")
	check(alerts.has("Today is the birthday of T1."), "and it is announced")
	check(crew.talk.contexts(a[1]).has("birthday") and crew.talk.contexts(a[0]).has("party"), "and talked about")
	check(crew.Life.next_birthday(a[1]) == 3, "today")
	Sim.time = Sim.DAY * 3.0
	Sim.step(10)
	check(crew.diary.stars.is_empty() and crew.Life.next_birthday(a[1]) == 3 + crew.Life.YEAR, "one day long")
	alerts.clear()
	crew.diary.announce("Again.", O)
	check(alerts.is_empty(), "alerts from here stay rare")


func t_log_length() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	crew.remember(a, "The best.", 7)
	for i in 30:
		crew.remember(a, "Entry %d." % i, 1)
	check(a.story.size() == 20 and a.story[-1][1] == "Entry 29." and a.proud[1] == "The best.", "twenty entries, and the best is never lost")
	crew.remember(a, "Entry 29.", 1)
	check(a.story.size() == 20 and a.story[-2][1] == "Entry 28.", "no entry twice on a day")


class Events extends Node:
	var got: Array = []

	func log(text: String, _kind: String) -> void:
		got.append(text)


func t_shared_log() -> void:
	fresh(2)
	var events := Events.new()
	var real: Variant = Sim._by_name.get("events")
	Sim._by_name["events"] = events
	crew.diary.befriended(crew.astronauts[0], crew.astronauts[1])
	crew.diary.hurt(crew.astronauts[0], "frostnip")
	check(events.got == ["T0 and T1 have become friends."], "the shared log gets what matters, once: %s" % [events.got])
	if real == null: Sim._by_name.erase("events")
	else: Sim._by_name["events"] = real
	events.free()


# ---------------------------------------------------------------- bonds

## The bond of two people after some seconds side by side.
func together(ta: Array, tb: Array, seconds: float, apart: int = 2, n: int = 2) -> float:
	fresh(n, false)
	var a: Array = crew.astronauts
	give(a[0], ta); give(a[1], tb)
	a[1].put_at(Nav.node(a[0].cell() + Vector2i(0, apart)))
	for i in int(seconds):
		crew.bonds.tick(1.0)
	return crew.bonds.between(a[0], a[1])


func t_bonds() -> void:
	var near := together([], [], 120.0)
	check(near > 0.05 and near < 0.5, "two minutes together: %.2f" % near)
	check(together([], [], 240.0) > near * 1.8, "more time, more of it")
	check(together([], [], 120.0, 9) == 0.0, "nothing across the yard")
	check(together([], [], 3000.0) <= 1.0, "never above one")
	var sour := 0
	fresh(24, false)
	for i in 24:
		for j in i:
			if crew.bonds.pace(crew.astronauts[i], crew.astronauts[j]) < 0.0:
				sour += 1
	check(sour > 20 and sour < 80, "some pairs of 276 do not get on: %d" % sour)
	check(together(["cheerful"], ["loner"], 100.0) > 0.0, "a crew of two sticks together whatever they are like")


func t_traits_exist() -> void:
	var known: Dictionary = load("res://src/data/traits.gd").ALL
	for p in crew.bonds.PAIRS + crew.bonds.GRATE:
		check(known.has(p[0]) and known.has(p[1]), "traits that exist: %s" % [p])
	for j in Chatter.JOBS:
		for k in ["fits", "never", "only"]:
			for t in j.get(k, []):
				check(known.has(t), "%s of %s" % [t, j["name"]])


func t_few_friends() -> void:
	fresh(6, false)
	var a: Array = crew.astronauts
	for x in a:
		x.put_at(Nav.node(O))
	for i in 3000:
		crew.bonds.tick(1.0)
	check(a.all(func(x: Object) -> bool: return crew.bonds.friends(x).size() <= 3) and a.any(func(x: Object) -> bool: return crew.bonds.friends(x).size() >= 2),
			"a few friends, not everyone: %s" % [a.map(func(x: Object) -> int: return crew.bonds.friends(x).size())])


func t_trait_pairs() -> void:
	var plain := together([], [], 100.0)
	check(together(["music_lover"], ["music_lover"], 100.0) > plain * 1.5, "two music lovers click")
	var alone := together(["loner"], [], 100.0)
	check(alone > 0.0 and alone < plain * 0.6, "a loner takes longer")
	check(together(["gloomy"], ["cheerful"], 0.0) < 0.0, "the gloomy and the cheerful begin on the wrong foot")
	check(together(["gloomy"], ["cheerful"], 900.0) > 0.0, "but it can pass")


func t_friends() -> void:
	fresh(3)
	var a: Array = crew.astronauts
	bond(a[0], a[1], 0.499)
	crew.bonds.add(a[0], a[1], 0.01)
	check(crew.bonds.friends(a[0]) == [a[1]] and crew.bonds.friends(a[2]).is_empty(), "friends")
	check(tells(a[0], "Made a friend: T1.") and tells(a[1], "Made a friend: T0."), "both write it down")
	check(alerts == ["T0 and T1 have become friends."], "one alert: %s" % [alerts])
	crew.bonds.tick(1.0)
	check(feels(a[0], "Good company: T1") and not feels(a[2], "Good company"), "a friend nearby lifts the mood")
	a[1].put_at(Nav.node(O + Vector2i(30, 0)))
	Sim.step(120)
	check(not feels(a[0], "Good company"), "far apart it does not")


func t_rivals() -> void:
	fresh(5)
	var home := World.place("t_house", O + Vector2i(5, 5), 0, 0, true)
	var a: Array = crew.astronauts
	bond(a[0], a[1], -0.395)
	crew.bonds.add(a[0], a[1], -0.01)
	check(crew.bonds.rivals(a[0]) == [a[1]] and tells(a[0], "T1"), "rivals")
	check(not feels(a[0], "Shares a home"), "that alone does no harm")
	Sim.step(1)
	var speed: float = crew.work_speed(a[0])
	a[0].home = home.id; a[1].home = home.id
	check(feels(a[0], "Shares a home with T1") and crew.work_speed(a[0]) == speed, "sharing a home spoils the mood a little, nothing more")
	a[1].home = -1
	check(not feels(a[0], "Shares a home"), "with their own homes it is fine")


func t_beds() -> void:
	fresh(2)
	var a: Array = crew.astronauts
	var near := World.place("t_house", O + Vector2i(-5, 2), 0, 0, true)
	var other := World.place("t_house", O + Vector2i(-9, 2), 0, 0, true)
	a[0].put_at(Nav.node(O + Vector2i(-5, 1)))
	crew.work.index_all()
	check(crew.work._bed_near(a[0]) == near, "the nearest bed")
	a[1].home = near.id
	bond(a[0], a[1], -0.7)
	check(crew.work._bed_near(a[0]) == other, "but not next to a rival")
	a[0].awake = Sim.DAY
	check(until(func() -> bool: return a[0].home == other.id, 30.0) > 0.0, "they move in there")


func t_memorial() -> void:
	fresh(3)
	var a: Array = crew.astronauts
	bond(a[0], a[1], 0.8)
	a[0].arrived = 1
	crew.remember(a[0], "Carried the last beam.", 6)
	Sim.time = Sim.DAY * 6.5
	a[0].water = 0.0
	Sim.step(1)
	a[0].countdown = 0.0
	Sim.step(1)
	check(not a[0].alive and a[0].died == 7 and a[0].cause == "Ran out of water.", "when and why: %d %s" % [a[0].died, a[0].cause])
	check(a[0].proud[1] == "Carried the last beam." and a[0].farewell.size() == 1 and a[0].farewell[0][0] == "T1", "their best moment and a word from a friend")
	check(tells(a[1], "Lost a friend, T0.") and not tells(a[2], "Lost a friend"), "a friend writes it down")
	for i in int(Sim.DAY * 2.5):
		for x in [a[1], a[2]]:
			x.food = 1.0; x.water = 1.0
		Sim.step(10)
	check(feels(a[1], "Misses T0") and not feels(a[2], "Misses T0"), "and mourns longer than the others")
	check(crew.graves.size() == 1, "the stone stays")
	var Sheet: Object = load("res://src/ui/crew/remembered.gd")
	var wall: Control = Sheet.new()
	wall.refresh(a)
	check(wall.visible and wall.get_child_count() == 2 and Sheet.when(a[0]) == "Day 1 to day 7", "one entry on the wall")
	wall.free()
	Defs.buildings.erase("memorial")
	World.unlocked_buildings.erase("memorial")
	crew.diary.open_memorial()
	check(not World.is_unlocked("memorial"), "no memorial to build when there is none")
	Defs.add_building("memorial", {"class": "deco"})
	crew.diary.open_memorial()
	check(World.is_unlocked("memorial"), "but as soon as there is, it opens")
	Defs.buildings.erase("memorial")
	World.unlocked_buildings.erase("memorial")


# ---------------------------------------------------------------- bubbles

## The real one with the sky the test asks for.
class Weather extends "res://src/systems/weather.gd":
	var dark := false
	var stormy := false

	func is_night() -> bool:
		return dark

	func is_storm() -> bool:
		return stormy


func with_weather(night: bool, storm: bool, what: Callable) -> void:
	var w := Weather.new()
	w.dark = night
	w.stormy = storm
	var real: Variant = Sim._by_name.get("weather")
	Sim._by_name["weather"] = w
	what.call()
	if real == null: Sim._by_name.erase("weather")
	else: Sim._by_name["weather"] = real
	w.free()


func t_pools() -> void:
	fresh(2)
	var a: Object = crew.astronauts[0]
	a.land_tick = -100000
	a.life = {}
	var pools := func() -> Array: return crew.talk.contexts(a).keys()
	Sim.step(1)
	check(pools.call() == ["idle"], "nothing special: %s" % [pools.call()])
	a.water = 0.3
	check(pools.call() == ["thirsty"], "thirst comes before small talk")
	a.food = 0.3
	check(pools.call() == ["thirsty", "hungry"], "with hunger")
	a.water = 1.0; a.food = 1.0
	a.awake = 1.3 * Sim.DAY
	check(pools.call() == ["tired"], "tired")
	a.awake = 0.0
	crew.health.afflict(a, "sprained_ankle", "", 0.3)
	check(pools.call() == ["hurt"], "hurt")
	a.conditions = [{"id": "stomach_bug", "severity": 0.3}]
	check(pools.call() == ["sick"], "sick")
	a.conditions = []
	a.changed()
	World.biome.fill(3)
	check(pools.call() == ["cold"], "cold")
	World.biome.fill(0)
	with_weather(true, false, func() -> void: check(pools.call() == ["idle", "night"], "night"))
	with_weather(true, true, func() -> void: check(pools.call() == ["storm"], "a storm is all they think of"))
	a.job = {"kind": "build", "steps": [{"do": "work", "at": 1}]}
	check(pools.call() == ["build"], "building")
	a.job = {"kind": "haul", "steps": [{"do": "give", "b": World.of_class("hub")[0]}]}
	a.carry = {"t_plate": 2}
	check(pools.call() == ["carry"], "carrying")
	a.job = {"kind": "sleep", "steps": [{"do": "sleep", "paused": true}]}
	a.food = 0.2
	check(pools.call() == ["sleep"], "asleep")
	a.food = 1.0
	a.job = {"kind": "treat", "steps": [{"do": "treat"}]}
	check(pools.call() == ["care"], "looking after someone")
	a.job = {}
	a.carry = {}
	a.state = "collapsed"
	check(not crew.talk._can_talk(a), "the collapsed say nothing")


func t_pool_moods() -> void:
	fresh(2)
	var a: Object = crew.astronauts[0]
	a.land_tick = -100000
	Sim.step(1)
	a.life = {"instrument": "harp", "plays": true}
	give(a, ["gloomy", "music_lover"])
	var all: Dictionary = crew.talk.contexts(a)
	check(all.has("gloomy") and all.has("music_lover") and all.has("plays") and not all.has("cheerful"), "traits have a say: %s" % all)
	check(range(3).any(func(_i: int) -> bool: return crew.talk.line(a, "plays").contains("harp")), "with their own instrument")
	a.mood = 0.1
	check(crew.talk.contexts(a).has("low"), "low")
	a.mood = 0.9
	check(crew.talk.contexts(a).has("happy"), "happy")
	crew._on_shipment(0)
	check(crew.talk.contexts(a).has("shipment"), "after a shipment")
	crew.cheer_left -= 100.0
	check(not crew.talk.contexts(a).has("shipment"), "for a while")
	a.mourns = "Bo"; a.mourns_left = 100.0
	check(crew.talk.contexts(a).has("grief") and not crew.talk.line(a, "grief").contains("{"), "grief")
	for pool in all:
		check(Chatter.SAY.has(pool), "there are words for %s" % pool)


func look() -> WorldView:
	var view: WorldView = main.view
	view.set_focus(Vector2(O))
	view.set_zoom(0.8)
	view._process(0.01)
	main.hud.close_sheet()
	main.hud.clear_selection()
	main.hud.close_dialog()
	return view


func t_bubble_rate() -> void:
	fresh(4)
	Sim.step(1)
	var view := look()
	crew.talk.clear()
	var starts: Array = []
	var said := {}
	var last := {}
	for i in 6000:
		crew.talk.advance(view, 0.1)
		var now: Dictionary = crew.talk.current
		if not now.is_empty() and now != last and now["age"] < 0.05:
			starts.append(i * 0.1)
			said[now["text"]] = true
		last = now
	check(starts.size() > 55 and starts.size() < 105, "a bubble every 6 to 10 seconds: %d in 10 minutes" % starts.size())
	for i in range(1, starts.size()):
		if starts[i] - starts[i - 1] < 5.9:
			check(false, "too soon: %.1f after %.1f" % [starts[i], starts[i - 1]])
			break
	check(said.size() > 10, "with variety: %d" % said.size())


func t_bubble_hiding() -> void:
	fresh(2)
	Sim.step(1)
	var view := look()
	var a: Object = crew.astronauts[0]
	check(crew.talk.in_sight(view, a), "someone in the middle of the screen can be seen: %s" % crew.talk.free_screen(view))
	main.hud.open_sheet("crew")
	check(not crew.talk.in_sight(view, a), "not behind a sheet")
	main.hud.close_sheet()
	view.set_focus(Vector2(O) + Vector2(40, 0))
	view._process(0.01)
	check(not crew.talk.in_sight(view, a), "not out of view")
	view = look()
	crew.talk.talk(a, crew.astronauts[1])
	crew.bubbles = false
	crew.talk.frame(view)
	check(crew.talk.current.is_empty() and crew.talk.answer.is_empty(), "nothing when turned off")
	crew.bubbles = true
	crew.talk.talk(a, crew.astronauts[1])
	view.set_zoom(0.3)
	crew.talk.frame(view)
	check(crew.talk.current.is_empty(), "nor from far above")
	view.set_zoom(0.8)


func t_chat() -> void:
	fresh(2)
	Sim.step(1)
	var view := look()
	var a: Array = crew.astronauts
	for value in [0.8, -0.8]:
		bond(a[0], a[1], value)
		var lines: Array = Chatter.CHATS if value > 0.0 else Chatter.BICKER
		var chats := 0
		for i in 60:
			crew.talk.clear()
			crew.talk.gap = 0.0
			crew.talk.advance(view, 0.0)
			if crew.talk.answer.is_empty():
				continue
			chats += 1
			var pair := [crew.talk.current["text"], crew.talk.answer["text"]]
			check(lines.has(pair), "they talk the way they get on: %s" % [pair])
			var second: Object = crew.talk.answer["who"]
			crew.talk.advance(view, 5.0)
			check(crew.talk.current.get("who") == second and crew.talk.current["text"] == pair[1] and crew.talk.answer.is_empty(), "and the other answers")
		check(chats > 8 and chats < 45, "now and then: %d of 60" % chats)
	bond(a[0], a[1], 0.1)
	for i in 40:
		crew.talk.clear()
		crew.talk.gap = 0.0
		crew.talk.advance(view, 0.0)
		check(crew.talk.answer.is_empty(), "strangers keep to themselves")


# ---------------------------------------------------------------- pastimes

func t_pastimes() -> void:
	fresh(4)
	World.of_class("hub")[0].inv = {"t_plate": 10}
	var a: Array = crew.astronauts
	bond(a[0], a[1], 0.8)
	var seen := {}
	for i in 1800:
		for x in a:
			x.food = 1.0; x.water = 1.0; x.awake = 0.0
			if x.pose != "":
				seen[x.pose] = true
				check(x.job.is_empty() and not x.moving(), "a pose needs peace and quiet")
		Sim.step(1)
	check(seen.has("sit") and seen.has("stretch") and seen.has("chat"), "they find things to do: %s" % [seen.keys()])
	check(a.all(func(x: Object) -> bool: return x.pos.distance_to(Vector2(O)) < 20.0), "and stay around")
	for x in a:
		x.pose = "sit"
		x.wander_in = 50.0
	World.place("t_small", O + Vector2i(5, 0))
	Sim.step(3)
	var busy: Array = a.filter(func(x: Object) -> bool: return not x.job.is_empty())
	check(not busy.is_empty() and busy.all(func(x: Object) -> bool: return x.pose == ""), "work comes first, at once")


func t_early_night() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	a.awake = 0.7 * Sim.DAY
	a.wander_in = 0.0
	Sim.step(2)
	check(a.job.is_empty(), "by day they stay up")
	a.wander_in = 0.0
	crew.walker.stop(a)
	with_weather(true, false, func() -> void:
		until(func() -> bool: return a.job.get("kind", "") == "sleep", 20.0)
		check(a.job.get("kind", "") == "sleep", "at night those without work turn in early"))


func t_watching() -> void:
	fresh(2)
	var a: Object = crew.astronauts[0]
	var at := Vector2(O + Vector2i(8, 8))
	crew.watch(at, 60.0)
	check(until(func() -> bool: return a.pose == "look", 25.0) > 0.0 and a.pos.distance_to(at) < 6.0, "they come over and look")


# ---------------------------------------------------------------- saving

func t_saving() -> void:
	fresh(3)
	var a: Array = crew.astronauts
	crew.recruits.shape(a[0])
	crew.diary.landed(a[0])
	crew.remember(a[0], "Carried the last beam.", 6)
	a[0].builds = 3; a[0].home = 12; a[0].lands = [0, 2]; a[0].mourns = "Bo"; a[0].mourns_left = 77.0
	bond(a[0], a[1], 0.6)
	bond(a[1], a[2], -0.5)
	a[2].arrived = 1
	bond(a[0], a[2], 0.7)
	crew._collapse(a[2])
	crew._die(a[2])
	crew.candidates = crew.recruits.pair()
	crew.bubbles = false
	var tell := func() -> String: return str((crew.astronauts + crew.candidates).map(crew._person))
	var before: String = tell.call()
	var d: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	crew.bubbles = true
	check(World.load_dict(d), "the save loads")
	check(tell.call() == before, "everyone is who they were:\n    %s\n    %s" % [tell.call(), before])
	var b: Array = crew.astronauts
	check(crew.bonds.friends(b[0]) == [b[1]] and is_equal_approx(crew.bonds.between(b[1], b[2]), -0.5), "bonds are kept")
	check(b[2].farewell.size() == 1 and not b[2].alive, "and the memorial")
	check(not crew.bubbles, "and the setting")
	crew.bubbles = true
	var state: int = crew.fun.state
	World.load_dict(d)
	check(crew.fun.state == state, "chance goes on where it was")
	crew.bubbles = true


func t_old_save() -> void:
	fresh(3)
	crew.astronauts[2].alive = false
	crew.astronauts[2].state = "dead"
	var d: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	var old: Dictionary = d["systems"]["crew"]
	for k in ["bubbles", "bonds", "fun", "next_alert"]:
		old.erase(k)
	for e in old["astronauts"]:
		for k in ["life", "born", "trim", "arrived", "died", "cause", "farewell", "story", "proud", "builds", "lands", "home", "mourns", "mourns_left"]:
			e.erase(k)
	check(World.load_dict(d), "a save from before loads")
	for a in crew.astronauts:
		check(a.life.has("line") and a.born > 0 and a.lands == [0] and a.story.is_empty(), "%s has a life now" % a.name)
	check(crew.bubbles and crew.bonds.all.is_empty(), "and nobody knows anybody yet")
	check(load("res://src/ui/crew/remembered.gd").when(crew.astronauts[2]) == "Lost in the early days", "the lost are remembered as well as can be")
	Sim.step(50)
	var first: Array = crew.astronauts.map(func(a: Object) -> String: return a.life["line"])
	World.load_dict(d)
	check(crew.astronauts.map(func(a: Object) -> String: return a.life["line"]) == first, "the same life every time it is loaded")
