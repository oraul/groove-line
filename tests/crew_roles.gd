extends RefCounted
## Roles: who gets which work, what is suggested, titles and nicknames, hair, and how far the crew carries by hand.

const Roles := preload("res://src/systems/crew/roles.gd")
const Reach := preload("res://src/systems/crew/reach.gd")
const Looks := preload("res://src/systems/crew/looks.gd")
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
	for id in ["t_ore", "t_plate", "t_soup"]:
		Defs.add_item(id, {"name": "Test " + id.trim_prefix("t_"), "shape": "plate"})
	Defs.add_building("t_hub", {"class": "hub", "size": Vector2i(2, 2), "capacity": 1000})
	Defs.add_building("t_crate", {"name": "Test crate", "class": "storage", "capacity": 200})
	Defs.add_building("t_big", {"name": "Test hall", "class": "deco", "cost": {"t_plate": 40}, "build_time": 4.0})
	Defs.add_building("t_belt", {"class": "belt", "params": {"speed": 1.0}})
	Defs.add_recipe("t_press", {"machine": "t_press", "in": {"t_ore": 2}, "out": {"t_plate": 1}, "time": 2.0})
	Defs.add_recipe("t_cook", {"machine": "t_press", "in": {"t_soup": 1}, "out": {"meal": 1}, "time": 2.0})
	Defs.add_building("t_press", {"name": "Test press", "class": "machine", "machine": "t_press", "size": Vector2i(1, 1), "unlock": "0.3",
		"ports": [{"io": "in", "kind": "belt", "cell": Vector2i(0, 0), "dir": 2}, {"io": "out", "kind": "belt", "cell": Vector2i(0, 0), "dir": 0}]})
	var big: Dictionary = Defs.buildings["t_press"].duplicate(true)
	big["unlock"] = "3.1"
	big["capacity"] = 20
	Defs.add_building("t_heavy", big)


func fresh(n: int) -> void:
	World.reset(1)
	World.seen.fill(1)
	Sim.time = 0.0
	crew.auto_choose = false
	for i in n:
		crew.spawn(O + Vector2i(-2 - i, 0), "T%d" % i)
		crew.astronauts[i].awake = 0.0
	World.place("t_hub", O, 0, 0, true).inv = {"ration": 50, "drinking_water": 50}


func until(cond: Callable, seconds: float) -> float:
	for i in int(seconds * 10):
		if cond.call():
			return i * 0.1
		Sim.step(1)
	return seconds if cond.call() else -1.0


func store(at: Vector2i, item: String = "", n: int = 0) -> Building:
	var b := World.place("t_crate", at, 0, 0, true)
	if item != "":
		World.insert(b, item, n)
	return b


func press(at: Vector2i, recipe: String = "t_press", def_id: String = "t_press") -> Building:
	var b := World.place(def_id, at, 0, 0, true)
	b.recipe = recipe
	World.building_changed.emit(b)
	return b


func run(main: Node) -> bool:
	crew = Sim.sys("crew")
	var systems: Array = Sim.systems
	Sim.systems = systems.filter(func(s: Dictionary) -> bool: return s["name"] == "crew")
	Sim.running = false
	content()
	for t in ["weights", "right_person", "alone", "suggestions", "newcomers", "titles", "nicknames", "hair", "counts", "saving", "old_save",
			"near_and_far", "vital_goods", "sites_anywhere", "large_machine"]:
		var before := fails
		call("t_" + t)
		if fails > before:
			printerr("  in ", t)
	World.reset(1)
	Sim.systems = systems
	return fails == 0


func t_weights() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	a.skills = {"building": 0.0, "hauling": 0.0, "scouting": 0.0, "medicine": 0.0}
	check(is_equal_approx(Roles.weight(a, "build"), 1.0) and is_equal_approx(Roles.weight(a, "haul"), 1.0), "without a role nothing is weighted")
	a.role = "builder"
	check(is_equal_approx(Roles.weight(a, "build"), 0.35) and is_equal_approx(Roles.weight(a, "haul"), 1.8), "a builder: 0.35 and 1.8")
	a.skills["building"] = 10.0
	check(Roles.weight(a, "build") < 0.35, "skill pulls too")
	a.role = "medic"
	check(Roles.haul_weight(a, Vector2(World.start_cell) + Vector2(40, 0)) > Roles.haul_weight(a, Vector2(World.start_cell)), "a medic leaves far hauls to others")


func t_right_person() -> void:
	for turn in 2:
		fresh(2)
		var builder: Object = crew.astronauts[turn]
		var hauler: Object = crew.astronauts[1 - turn]
		builder.role = "builder"
		hauler.role = "hauler"
		# Both kinds of work start at the same place, and the wrong one stands a little closer to each.
		store(O + Vector2i(0, 6), "t_plate", 100)
		store(O + Vector2i(1, 6), "t_ore", 100)
		builder.pos = Vector2(O + Vector2i(1, 9))
		hauler.pos = Vector2(O + Vector2i(0, 9))
		World.place("t_big", O + Vector2i(0, 12))
		var p := press(O + Vector2i(4, 6))
		until(func() -> bool: return not builder.job.is_empty() and not hauler.job.is_empty(), 5.0)
		check(builder.job.get("kind", "") in ["deliver", "build"], "the builder builds, not %s" % builder.job.get("kind", ""))
		check(hauler.job.get("kind", "") == "haul", "the hauler hauls, not %s" % hauler.job.get("kind", ""))
		check(p != null, "the press stands")


func t_alone() -> void:
	for role in Roles.ORDER:
		fresh(1)
		crew.astronauts[0].role = role
		store(O + Vector2i(0, 5), "t_plate", 60)
		store(O + Vector2i(2, 5), "t_ore", 40)
		var site := World.place("t_big", O + Vector2i(0, 8))
		var p := press(O + Vector2i(5, 5))
		check(until(func() -> bool: return site.built and int(p.inbuf.get("t_ore", 0)) > 0, 200.0) >= 0.0, "one %s alone builds and carries" % role)


func t_suggestions() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	for role in Roles.SKILL_OF:
		a.traits = []
		a.skills = {"building": 1.0, "hauling": 1.0, "scouting": 1.0, "medicine": 1.0}
		a.skills[Roles.SKILL_OF[role]] = 3.0
		check(Roles.suggest(a) == role, "best at %s suggests %s" % [Roles.SKILL_OF[role], role])
	a.skills = {"building": 1.5, "hauling": 1.0, "scouting": 1.0, "medicine": 1.0}
	a.traits = ["strong_back"]
	check(Roles.suggest(a) == "hauler", "a strong back suggests a hauler")
	a.traits = ["medic"]
	check(Roles.suggest(a) == "medic", "medical training suggests a medic")
	for t in Roles.HINTS:
		check(Roles.Traits.ALL.has(t), "trait %s exists" % t)


func t_newcomers() -> void:
	fresh(1)
	crew.join(O + Vector2i(0, 4))
	check(crew.astronauts[1].role == "any", "as long as nobody has a role, newcomers get none")
	crew.roles.choose(crew.astronauts[0], "builder")
	crew.join(O + Vector2i(0, 4))
	var n: Object = crew.astronauts[2]
	check(n.role == Roles.suggest(n), "after that they get the one that suits them")


func t_titles() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	a.arrived = 1
	check(Roles.title(a) == "New here", "new on the first day, not '%s'" % Roles.title(a))
	Sim.time = Sim.DAY * 7.0
	check(Roles.title(a) == "", "not new any more")
	for e in [[5.0, "Skilled hauler"], [8.0, "Master hauler"], [10.0, "Legendary hauler"]]:
		a.skills["hauling"] = e[0]
		check(Roles.title(a) == e[1], "%s, not '%s'" % [e[1], Roles.title(a)])


func t_nicknames() -> void:
	fresh(2)
	var a: Object = crew.astronauts[0]
	crew.roles.tick()
	check(a.nick == "", "no nickname yet")
	a.skills["building"] = 8.2
	crew.roles.tick()
	check(a.nick != "" and crew.astronauts[1].nick == "", "a master builder gets one")
	check(Roles.full_name(a) == "T0 \"%s\"" % a.nick, "it goes with the name")
	var seen := {}
	for i in Roles.NICKS_OFFERED:
		seen[a.nick] = true
		crew.roles.next_nick(a)
	check(seen.size() == Roles.NICKS_OFFERED and a.nick == "", "tapping goes through %d and then none" % seen.size())
	crew.roles.tick()
	check(a.nick == "", "nobody forces one on them again")
	crew.roles.next_nick(a)
	crew.astronauts[1].skills["building"] = 9.0
	check(not crew.roles.nicks_for(crew.astronauts[1]).has(a.nick), "no nickname twice")


func t_hair() -> void:
	fresh(0)
	for i in 6:
		crew.join(O + Vector2i(i, 4))
	var seen := {}
	for a in crew.astronauts:
		seen[a.hair] = true
	check(seen.size() == Looks.HAIR.size(), "six people, six colours of hair, not %d" % seen.size())
	check(Looks.mask() != null and Looks.mask().get_width() == Looks.WIDE * 8, "the mask loads")


func t_counts() -> void:
	fresh(4)
	check(crew.roles.count_text() == "", "nothing to count")
	for i in 3:
		crew.astronauts[i].role = ["builder", "builder", "scout"][i]
	check(crew.roles.count_text() == "2 builders, 1 scout", crew.roles.count_text())


func t_saving() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	crew.roles.choose(a, "scout")
	a.hair = 4
	a.nick = "Comet"
	a.nicked = true
	var d: Dictionary = JSON.parse_string(JSON.stringify(crew.save_state()))
	crew.load_state(d)
	a = crew.astronauts[0]
	check(a.role == "scout" and a.hair == 4 and a.nick == "Comet" and a.nicked and crew.roles.used, "role, hair and nickname are saved")


func t_old_save() -> void:
	fresh(1)
	var d: Dictionary = JSON.parse_string(JSON.stringify(crew.save_state()))
	for key in ["role", "gear", "gear_lock", "hair", "nick", "nicked"]:
		d["astronauts"][0].erase(key)
	for key in ["roles_used", "gear_heirs"]:
		d.erase(key)
	crew.load_state(d)
	var a: Object = crew.astronauts[0]
	check(a.role == "any" and a.gear.is_empty() and a.hair >= 0 and a.hair < Looks.HAIR.size(), "a save from before roles loads")


# ---------------------------------------------------------------- carrying for machines

func t_near_and_far() -> void:
	fresh(1)
	store(O + Vector2i(0, 5), "t_ore", 60)
	var near := press(O + Vector2i(8, 5))
	var far := press(O + Vector2i(18, 5))
	check(crew.work.reach.too_far(far) == false, "any distance before there are belts")
	World.unlocked_buildings["t_belt"] = true
	Sim.step(1200)
	check(int(near.inbuf.get("t_ore", 0)) > 0, "a machine nearby is fed")
	check(int(far.inbuf.get("t_ore", 0)) == 0, "one further away is not")
	check(crew.describe(near) == "Fed by hand.", "near: " + crew.describe(near))
	check(crew.describe(far) == "Too far to carry. Bring a belt.", "far: " + crew.describe(far))
	# What it makes stays where it is too.
	far.inbuf = {"t_ore": 50}
	far.outbuf = {"t_plate": 6}
	near.outbuf = {"t_plate": 6}
	check(crew.describe(far) == "Too far to carry. Bring a belt.", "far with output: " + crew.describe(far))
	Sim.step(600)
	check(int(far.outbuf.get("t_plate", 0)) == 6 and int(near.outbuf.get("t_plate", 0)) == 0, "emptied nearby only")
	store(O + Vector2i(20, 8))
	check(until(func() -> bool: return far.outbuf.is_empty() or int(far.outbuf.get("t_plate", 0)) == 0, 60.0) >= 0.0, "a closer store helps: %s %s %s" % [far.outbuf, crew.astronauts[0].job_text, crew.work.share("t_plate")])


func t_vital_goods() -> void:
	fresh(1)
	World.unlocked_buildings["t_belt"] = true
	store(O + Vector2i(0, 5), "t_soup", 20)
	var far := press(O + Vector2i(20, 5), "t_cook")
	check(until(func() -> bool: return int(far.inbuf.get("t_soup", 0)) > 0, 60.0) >= 0.0, "food is made at any distance")
	far.outbuf = {"meal": 4}
	check(until(func() -> bool: return int(far.outbuf.get("meal", 0)) == 0, 90.0) >= 0.0, "and brought home")


func t_sites_anywhere() -> void:
	fresh(1)
	World.unlocked_buildings["t_belt"] = true
	store(O + Vector2i(0, 5), "t_plate", 60)
	var site := World.place("t_big", O + Vector2i(24, 5))
	check(until(func() -> bool: return site.built, 300.0) >= 0.0, "a building site gets its parts at any distance")


## A machine of a later tier is fed by hand like any other: only the way is limited, not the number of trips.
func t_large_machine() -> void:
	fresh(4)
	World.unlocked_buildings["t_belt"] = true
	store(O + Vector2i(0, 5), "t_ore", 100)
	var p := press(O + Vector2i(10, 5), "t_press", "t_heavy")
	var most := 0
	for i in 400:
		Sim.step(1)
		most = maxi(most, crew.astronauts.filter(func(a: Object) -> bool: return a.job.get("kind", "") == "haul").size())
	check(int(p.inbuf.get("t_ore", 0)) > 0, "it is fed")
	check(most > 1, "several may carry to it at a time, not only %d" % most)
	check(crew.describe(p).begins_with("Fed by hand."), crew.describe(p))
