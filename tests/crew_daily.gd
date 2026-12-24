extends RefCounted
## The crew's day: doors, going inside to drink, eat, sleep and get well, who is in there, whose bed is whose, and
## the chains that bring water and food.

const Nav := preload("res://src/systems/crew/nav.gd")
const O := Vector2i(150, 150)

var fails: int = 0
var crew: Node


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func content() -> void:
	Defs.add_building("t_hub", {"class": "hub", "size": Vector2i(2, 2), "capacity": 1000, "rotatable": false})
	Defs.add_building("t_house", {"class": "habitat", "name": "Test house", "size": Vector2i(2, 2), "params": {"beds": 2}})
	Defs.add_building("t_canteen", {"class": "canteen", "name": "Test canteen", "capacity": 40, "door": {"cell": Vector2i.ZERO, "dir": 1},
		"params": {"stores": true, "accept": ["ration", "meal", "drinking_water"]}})
	Defs.add_building("t_medbay", {"class": "medbay", "name": "Test bay", "params": {"beds": 1}})
	Defs.add_building("t_wall", {"class": "deco"})
	Defs.add_building("t_low", {"class": "belt", "height": "low"})
	Defs.add_building("t_floor", {"class": "walkway", "height": "floor"})
	# A whole way of water of its own.
	Defs.add_item("t_brine", {"name": "Test brine", "fluid": true, "shape": "drop"})


func fresh(n: int) -> void:
	World.reset(1)
	World.seen.fill(1)
	World.terrain.fill(World.T.GROUND)
	World.decor.clear()
	World.deposits.clear()
	Sim.time = 0.0
	for i in n:
		crew.spawn(O + Vector2i(-3 - i, 0), "T%d" % i)


func put(id: String, at: Vector2i, facing: int = 0) -> Building:
	var b := World.place(id, at, facing, 0, true)
	check(b != null, "test setup: %s at %s" % [id, at])
	return b


func until(cond: Callable, seconds: float) -> float:
	for i in int(seconds * 10):
		if cond.call():
			return i * 0.1
		Sim.step(1)
	return seconds if cond.call() else -1.0


func only(names: Array) -> void:
	Sim.systems = _all.filter(func(s: Dictionary) -> bool: return names.has(s["name"]))


var _all: Array = []


func run(_main: Node) -> bool:
	crew = Sim.sys("crew")
	if crew == null:
		printerr("  FAIL: no crew system")
		return false
	Sim.running = false
	content()
	crew.auto_choose = true
	_all = Sim.systems
	only(["crew"])
	for t in ["doors", "refusal", "drink", "both", "blocked", "removed", "turned", "order", "beds", "floor", "medbay",
			"collapse", "saving", "canteen_card", "home_card", "words"]:
		_do(t)
	only(["crew", "machines", "belts", "pipes"])
	for t in ["water_chain", "food_chain", "lessons"]:
		_do(t)
	Sim.systems = _all
	return fails == 0


func _do(t: String) -> void:
	var before := fails
	call("t_" + t)
	if fails > before:
		printerr("  in ", t)


# ---------------------------------------------------------------- doors

func t_doors() -> void:
	fresh(0)
	for id in Defs.buildings:
		var def: Dictionary = Defs.buildings[id]
		var needs: bool = Building.WITH_DOOR.has(def.get("class", ""))
		var b := Building.new()
		b.def = def
		b.cell = O
		for f in 4:
			b.facing = f
			var d := b.door()
			check(d.is_empty() != needs, "%s %s a door" % [id, "has" if needs else "has not"])
			if d.is_empty():
				continue
			check(b.cells().has(d["cell"]) and not b.cells().has(d["to"]), "the door of %s is in its wall" % id)
			for p in b.ports():
				check(p["to"] != d["to"], "no port of %s is where people go in" % id)
	var c := put("t_canteen", O)
	check(c.door()["to"] == O + Vector2i(0, 1) and World.at_door(O + Vector2i(0, 1)) and not World.at_door(O + Vector2i(1, 0)), "the side given by the def")
	World.rotate(c)
	check(c.door()["to"] == O + Vector2i(-1, 0) and World.at_door(O + Vector2i(-1, 0)), "it turns with the building")


func t_refusal() -> void:
	fresh(0)
	var h := put("t_house", O)
	var at: Vector2i = h.door()["to"]
	var no := World.can_place("t_wall", at)
	check(not no["ok"] and no["reason"] == "That would block a door.", "nothing tall in front of a door: " + no["reason"])
	check(World.can_place("t_low", at)["ok"] and World.can_place("t_floor", at)["ok"], "but low pieces and floors")
	check(World.can_place("t_wall", at + Vector2i(1, 0))["ok"] and World.can_place("t_wall", O + Vector2i(-1, 0))["ok"], "and anything beside it")
	check(not World.can_place("t_house", at + Vector2i(0, -1))["ok"], "a large one that covers the door neither")
	World.remove(h, false)
	check(World.can_place("t_wall", at)["ok"], "the place is free again without the house")


# ---------------------------------------------------------------- inside

func t_drink() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	var hub := put("t_hub", O)
	hub.inv = {"drinking_water": 5}
	a.water = 0.3
	Sim.step(3)
	check(a.job_text == "Walking to the hub to drink" or a.job_text == "Walking to the t_hub to drink", "they say where they go: " + a.job_text)
	check(until(func() -> bool: return a.inside == hub.id, 15.0) > 0.0, "they go inside")
	check(a.pos == Vector2(hub.door()["to"]) and Nav.cell(a.node) == hub.door()["to"], "through the door")
	check(int(hub.inv["drinking_water"]) == 5, "nothing is taken on the doorstep")
	until(func() -> bool: return a.indoor >= 1.0, 1.0)
	Sim.step(1)
	check(int(hub.inv["drinking_water"]) == 4, "then a bottle goes")
	check(crew.inside(hub) == [a] and crew.doing_inside(a) == "drinking" and a.job_text.begins_with("Drinking in the"), "who is in there and why: %s" % a.job_text)
	check(crew.astronaut_near(a.pos, 1.0) == null, "nobody to tap in front of the door")
	var stay := until(func() -> bool: return a.inside == 0, 10.0)
	check(stay > 0.5 and stay < 4.0, "a few seconds, %.1f" % stay)
	check(a.water > 0.9 and a.indoor == 0.0 and Nav.can_rest(a.node), "and out again, refreshed")
	check(crew.inside(hub).is_empty() and crew.astronaut_near(a.pos, 1.0) == a, "back on the map")


func t_both() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	put("t_hub", O + Vector2i(0, 8))
	var c := put("t_canteen", O)
	c.inv = {"drinking_water": 3, "meal": 3}
	a.water = 0.3
	a.food = 0.5
	until(func() -> bool: return a.inside == c.id, 15.0)
	until(func() -> bool: return a.inside == 0, 15.0)
	check(int(c.inv["drinking_water"]) == 2 and int(c.inv["meal"]) == 2 and a.food > 0.9 and a.water > 0.9, "one visit for both: %s" % c.inv)


func t_blocked() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	var c := put("t_canteen", O)
	c.inv = {"drinking_water": 3}
	put("t_low", c.door()["to"])
	check(crew.indoors.door_blocked(c) and crew.describe(c).contains("Door blocked"), "the card tells: " + crew.describe(c))
	a.water = 0.3
	check(until(func() -> bool: return a.water > 0.9, 20.0) > 0.0 and int(c.inv["drinking_water"]) == 2, "they get in from another side")
	# Walled in on the ground in front of the door, with a free side elsewhere.
	fresh(1)
	a = crew.astronauts[0]
	c = put("t_canteen", O)
	c.inv = {"drinking_water": 3}
	var at: Vector2i = c.door()["to"]
	for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		put("t_wall", at + d)
	check(not crew.indoors.door_blocked(c), "the cell itself is free")
	a.water = 0.3
	check(until(func() -> bool: return a.water > 0.9, 20.0) > 0.0, "no way to the door: another side again")


func t_removed() -> void:
	fresh(2)
	var c := put("t_canteen", O)
	c.inv = {"drinking_water": 3}
	var a: Object = crew.astronauts[0]
	a.water = 0.3
	until(func() -> bool: return a.inside == c.id and a.indoor >= 1.0, 15.0)
	var at: Vector2i = c.door()["to"]
	World.remove(c, false)
	check(a.inside == 0 and a.cell() == at, "who was inside stands where the door was")
	Sim.step(20)
	check(a.able() and Nav.can_rest(a.node), "and goes on")


func t_turned() -> void:
	fresh(1)
	var h := put("t_house", O)
	var a: Object = crew.astronauts[0]
	a.awake = Sim.DAY
	until(func() -> bool: return a.inside == h.id and a.indoor >= 1.0, 15.0)
	World.rotate(h)
	check(a.inside == h.id and a.cell() == h.door()["to"], "they stay in when it is turned and will leave by the new door")
	Sim.step(5)
	check(a.inside == h.id and crew.doing_inside(a) == "sleeping", "still asleep")


func t_order() -> void:
	fresh(1)
	var h := put("t_house", O)
	var a: Object = crew.astronauts[0]
	a.awake = Sim.DAY
	until(func() -> bool: return a.inside == h.id and a.indoor >= 1.0, 15.0)
	Sim.step(10)
	var to := O + Vector2i(8, 6)
	crew.send_to(a, to)
	check(until(func() -> bool: return a.inside == 0, 1.0) > 0.0, "an order brings them out within a moment")
	check(until(func() -> bool: return a.cell() == to, 10.0) > 0.0, "and there they go")


# ---------------------------------------------------------------- nights

func t_beds() -> void:
	fresh(4)
	var hub := put("t_hub", O + Vector2i(0, 8))
	var h := put("t_house", O)
	Sim.step(1)
	check(crew.residents(hub).size() == 2 and crew.residents(h).size() == 2, "everybody has a home and no house is overfull")
	var a: Object = crew.residents(h)[0]
	Sim.step(30)
	check(a.home == h.id, "and keeps it")
	a.put_at(Nav.node(O + Vector2i(3, 9)))
	a.awake = Sim.DAY
	check(until(func() -> bool: return a.inside == h.id, 20.0) > 0.0, "they walk home to sleep, not to the nearest bed")
	Sim.step(6)
	check(a.job_text == "Asleep in the test house", "asleep: " + a.job_text)
	until(func() -> bool: return a.inside == 0, 30.0)
	check(a.awake < 5.0 and a.slept, "and wake up rested")
	World.remove(h, false)
	Sim.step(1)
	check(a.home != h.id and crew.astronauts.filter(func(x: Object) -> bool: return x.home < 0).size() == 2, "without the house two have no home")


func t_floor() -> void:
	fresh(3)
	var hub := put("t_hub", O + Vector2i(4, 0))
	Sim.step(1)
	var a: Object = null
	for x in crew.astronauts:
		if not x.has_bed:
			a = x
	check(a != null and a.home == -1, "one has no bed")
	a.awake = 1.6 * Sim.DAY
	check(until(func() -> bool: return a.job_text == "No free bed: sleeping on the floor by the hub", 20.0) > 0.0, "they say so: " + a.job_text)
	var off: float = a.pos.distance_to(hub.centre())
	check(a.inside == 0 and off < 6.0 and not World.at_door(a.cell()), "outside, near the hub, not in front of a door, %.1f" % off)
	check(crew.outlook(a).contains("No free bed"), "their card too: " + crew.outlook(a))


func t_medbay() -> void:
	fresh(2)
	put("t_hub", O + Vector2i(0, 6))
	var bay := put("t_medbay", O)
	var a: Object = crew.astronauts[0]
	crew.health.afflict(a, "broken_arm" if crew.Conditions.ALL.has("broken_arm") else crew.Conditions.ALL.keys()[0], "", 0.9)
	a.health = 0.2
	check(until(func() -> bool: return a.inside == bay.id and a.indoor >= 1.0, 20.0) > 0.0, "the hurt go into the medical bay")
	Sim.step(1)
	check(crew.doing_inside(a) == "getting well" and crew.health.place_of(a) == "medbay", "and get well there")


func t_collapse() -> void:
	fresh(1)
	var h := put("t_house", O)
	var a: Object = crew.astronauts[0]
	a.awake = Sim.DAY
	until(func() -> bool: return a.inside == h.id and a.indoor >= 1.0, 15.0)
	a.water = 0.0
	Sim.step(1)
	check(a.state == "collapsed" and a.inside == 0 and a.cell() == h.door()["to"], "someone who collapses lies in front of the door, where help can reach them")


func t_saving() -> void:
	fresh(3)
	var h := put("t_house", O)
	var c := put("t_canteen", O + Vector2i(-6, 6))
	c.inv = {"drinking_water": 3}
	var a: Array = crew.astronauts
	a[0].awake = Sim.DAY
	a[1].water = 0.3
	until(func() -> bool: return a[0].inside == h.id and a[0].indoor >= 1.0 and a[1].inside == c.id and a[1].indoor >= 1.0, 20.0)
	Sim.step(1)
	var left: float = a[0].busy
	var bottles := int(c.inv.get("drinking_water", 0))
	var home: int = a[0].home
	check(World.load_dict(JSON.parse_string(JSON.stringify(World.save_dict()))), "the save loads")
	a = crew.astronauts
	h = World.buildings[h.id]
	c = World.buildings[c.id]
	check(a[0].inside == h.id and a[1].inside == c.id and a[0].home == home, "everyone is where they were")
	Sim.step(1)
	check(crew.doing_inside(a[0]) == "sleeping" and absf(a[0].busy - left) < 0.25, "asleep for as long as before: %.1f and %.1f" % [a[0].busy, left])
	until(func() -> bool: return a[1].inside == 0, 5.0)
	check(a[1].water > 0.9 and int(c.inv.get("drinking_water", 0)) == bottles, "the bottle taken before is not taken twice")
	check(until(func() -> bool: return a[0].inside == 0, 25.0) > 0.0 and a[0].slept, "and they wake up")


# ---------------------------------------------------------------- words

func t_canteen_card() -> void:
	fresh(6)
	crew.auto_choose = false
	put("t_hub", O + Vector2i(8, 8))
	var c := put("t_canteen", O)
	c.inv = {"drinking_water": 12, "meal": 8, "ration": 4}
	Sim.step(1)
	var text: String = crew.describe(c)
	check(text.contains("Bottled water: 12 (about 1 day for 6 astronauts)."), "how long the water lasts: " + text)
	check(text.contains("8 meals, 4 "), "what there is to eat: " + text)
	check(crew.actions(c).is_empty(), "nothing to show while there is enough")
	c.inv = {"meal": 2}
	for id in World.of_class("hub"):
		id.inv = {"drinking_water": 9}
	text = crew.describe(c)
	check(text.contains("Nothing to drink here yet. Astronauts are bringing some"), "help is on the way: " + text)
	for id in World.of_class("hub"):
		id.inv = {}
	for id in ["water_pump", "pipe", "still"]:
		World.unlock_building(id)
	World.unlock_recipe("drinking_water")
	text = crew.describe(c)
	check(text.contains("Nothing to drink here. Build a ") and text.contains("connect a pump to it with pipes."), "what to do: " + text)
	check(crew.actions(c).size() == 1 and crew.actions(c)[0]["label"] == "Show me" and World.is_unlocked(crew.needs.next_piece(c)), "and the way there")
	crew.auto_choose = true


func t_home_card() -> void:
	fresh(1)
	var h := put("t_house", O)
	Sim.step(1)
	check(crew.describe(h).contains("Lives here: T0. 1 bed free."), "a house names who lives there: " + crew.describe(h))


func t_words() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	var hub := put("t_hub", O)
	hub.inv = {"drinking_water": 2, "ration": 2}
	Sim.step(1)
	check(crew.outlook(a).begins_with("Will drink at the hub: there is no canteen yet."), crew.outlook(a))
	hub.inv = {"ration": 2}
	check(crew.outlook(a).begins_with("Nothing to drink anywhere."), crew.outlook(a))
	a.water = 0.1
	Sim.step(5)
	check(a.job_text == "Nothing to drink anywhere", "in the list too: " + a.job_text)
	var c := put("t_canteen", O + Vector2i(8, 0))
	c.inv = {"drinking_water": 2}
	Sim.step(25)
	check(a.job_text == "Thirsty. Walking to the test canteen to drink", "on the way: " + a.job_text)
	check(crew.outlook(a).contains("Eats and drinks in the canteen."), crew.outlook(a))


# ---------------------------------------------------------------- where water and food come from

func link(c: Dictionary, id: String) -> Dictionary:
	for l in c["links"]:
		if l["id"] == id:
			return l
	return {}


func says(part: String, id: String, state: String, of: String = "water") -> void:
	var c: Dictionary = crew.chain.water() if of == "water" else crew.chain.food()
	check(String(c["text"]).contains(part), "\"%s\" expected, got \"%s\"" % [part, c["text"]])
	if id != "":
		check(link(c, id)["state"] == state, "%s should be %s, is %s" % [id, state, link(c, id)["state"]])


func t_water_chain() -> void:
	fresh(2)
	var hub := put("hub", O)
	var pump_id: String = crew.chain.extractor_for("water")
	var still_id: String = crew.chain.machine_for("drinking_water")
	says("Reach the goal", "source", "off")
	for id in Defs.buildings:
		World.unlocked_buildings[id] = true
	World.unlocked_recipes["drinking_water"] = true
	pump_id = crew.chain.extractor_for("water")
	still_id = crew.chain.machine_for("drinking_water")
	says("No water pump yet", "source", "bad")
	check(crew.chain.water()["missing"] == pump_id, "the pump comes first")
	for i in 4:
		World.deposits[O + Vector2i(-8 + (i & 1), 6 + (i >> 1))] = {"item": "water", "quality": 1, "found": true, "quality_known": true}
	var plan := World.place(pump_id, O + Vector2i(-8, 6))
	says("still being built", "source", "bad")
	World.finish(plan)
	says("Build a", "maker", "bad")
	check(crew.chain.water()["missing"] == still_id, "then the still")
	var still := put(still_id, O + Vector2i(-2, 7))
	Sim.sys("machines").set_recipe(still, "drinking_water")
	says("No pump is connected to the", "pipe", "bad")
	check(crew.chain.water()["missing"] == "pipe" and link(crew.chain.water(), "maker")["cell"] == still.centre(), "then pipes")
	var parts: Array = []
	for p in Sim.sys("belts").plan_route("pipe", plan.cell, still.cell, 0):
		parts.append(World.place(p["def_id"], p["cell"], int(p["facing"]), int(p["level"]), true))
	check(link(crew.chain.water(), "pipe")["state"] == "ok", "the pipes are joined")
	# Joined, but the first water has yet to arrive.
	says("is waiting for water", "maker", "low")
	check(link(crew.chain.water(), "stock")["state"] == "bad", "no bottle anywhere")
	for x in crew.astronauts:
		x.water = 1.0
		x.food = 1.0
	check(until(func() -> bool: return still.data.get("working", false), 30.0) > 0.0, "the still works")
	check(link(crew.chain.water(), "maker")["state"] == "ok", "and is shown to")
	hub.inv["drinking_water"] = 6
	says("nobody has built a canteen yet: the crew drinks at the hub.", "canteen", "low")
	hub.inv["drinking_water"] = 40
	says("Bottles are piling up in storage: build a canteen near where people work.", "canteen", "low")
	var canteen := put("canteen", O + Vector2i(6, 4))
	says("The canteen is empty. Astronauts bring bottles", "canteen", "low")
	canteen.inv = {"drinking_water": 8, "meal": 4}
	says("All is well", "canteen", "ok")
	check(crew.chain.water()["state"] == "ok", "a whole chain is well")
	World.remove(parts[parts.size() / 2], false)
	still.inbuf = {}
	still.data["busy"] = false
	still.data["working"] = false
	says("No pump is connected to the", "pipe", "bad")
	World.remove(plan, false)
	says("No water pump yet", "source", "bad")


func t_food_chain() -> void:
	fresh(2)
	var hub := put("hub", O)
	hub.inv = {"ration": 24}
	says("Packed rations last", "source", "off", "food")
	for id in Defs.buildings:
		World.unlocked_buildings[id] = true
	for id in ["crops", "meal"]:
		World.unlocked_recipes[id] = true
	says("Rations run out one day. Build a", "source", "low", "food")
	var dome := put(crew.chain.machine_for("crops"), O + Vector2i(6, 6))
	Sim.sys("machines").set_recipe(dome, "crops")
	says("No pump is connected to the", "source", "bad", "food")
	dome.inbuf = {"water": 4}
	Sim.step(1)
	says("Nobody eats raw crops. Build a", "maker", "low", "food")
	var kitchen := put(crew.chain.machine_for("meal"), O + Vector2i(6, -6))
	Sim.sys("machines").set_recipe(kitchen, "meal")
	kitchen.inbuf = {"water": 4}
	says("is waiting for crops", "maker", "low", "food")
	kitchen.inbuf = {"water": 4, "crops": 4}
	Sim.step(1)
	check(link(crew.chain.food(), "maker")["state"] == "ok", "the kitchen cooks")
	check(link(crew.chain.food(), "canteen")["state"] == "low", "there is no canteen yet")
	put("canteen", O + Vector2i(-6, 4)).inv = {"meal": 6, "drinking_water": 4}
	says("All is well", "canteen", "ok", "food")


# ---------------------------------------------------------------- the coach

func _due(coach: Node) -> Array:
	coach._facts.refresh()
	return coach.Explainers.due(coach._facts, {}, {}).map(func(e: Dictionary) -> String: return e["id"])


func t_lessons() -> void:
	var coach: Node = null
	for s in _all:
		if s["name"] == "coach":
			coach = s["obj"]
	if coach == null:
		return
	fresh(1)
	var hub := put("t_hub", O)
	hub.inv = {"drinking_water": 30, "ration": 30}
	var a: Object = crew.astronauts[0]
	var due := _due(coach)
	check(not due.has("inside") and not due.has("canteen") and not due.has("low_water"), "nothing to explain yet: %s" % [due])
	a.water = 0.3
	until(func() -> bool: return a.inside != 0, 15.0)
	check(_due(coach).has("inside"), "the first time somebody goes in")
	put("t_canteen", O + Vector2i(6, 0))
	check(_due(coach).has("canteen"), "the first canteen")
	hub.inv = {"drinking_water": 1}
	check(_due(coach).has("low_water"), "the first time water is short")
