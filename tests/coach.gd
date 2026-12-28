extends RefCounted
## The coach: the next step follows the state of the colony, problems come first, and what it remembers
## survives saving. A stand-in player also does exactly what the coach says and must get through tier 0.

const Common := preload("res://tests/scenarios/coach_common.gd")
const Depot := preload("res://tests/play/depot.gd")
const Swap := preload("res://src/systems/logistics/swap.gd")

var fails: int = 0
var coach: Node
var progress: Object
var hud: Control


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


## Longer than a problem holds the card.
func later() -> void:
	Sim.time += coach.HOLD + 1.0


func at(id: String, what: String) -> Dictionary:
	var s: Dictionary = coach.current()
	check(s["id"] == id, "%s: %s expected, got %s (%s)" % [what, id, s["id"], s["title"]])
	return s


func run(main: Node) -> bool:
	coach = Sim.sys("coach")
	progress = Sim.sys("progress")
	hud = main.hud
	if coach == null or hud == null:
		printerr("  FAIL: no coach or no HUD")
		return false
	Sim.running = false
	_first_steps()
	_play()
	_fresh_game("0.6")
	_urgent()
	_fresh_game("0.6")
	_later()
	_fresh_game("1.4")
	_far_goods()
	_fresh_game("2.2")
	_power()
	_fresh_game("0.2")
	await _explainers(main)
	await _saving(main)
	return fails == 0


## An empty colony that has reached `last`, with nothing left to explain.
func _fresh_game(last: String) -> void:
	Sim.main.new_game(1)
	Depot.put()
	Common.reach(last)
	Common.read_all(coach)
	for item in ["ration", "drinking_water"]:
		World.stock_add(item, 60)


func _build(def_id: String, recipe: String = "") -> Building:
	var cell: Vector2i = coach._facts.free_spot(def_id, coach._facts.home())
	var b := World.place(def_id, cell, 0, 0, true)
	check(b != null, "test setup: a %s fits near the hub" % def_id)
	if b != null and recipe != "":
		Sim.sys("machines").set_recipe(b, recipe)
	return b


## The crew carries goods to machines only so far: the coach keeps new ones close and moves or joins the others.
func _far_goods() -> void:
	var f: Object = coach._facts
	var p: Object = coach._planner
	var reach: float = Sim.sys("crew").work.Reach.CELLS
	World.reveal(World.start_cell, 45)
	for b in World.of_class("storage"):
		b.inv.clear()
	var crate := World.place("crate", f.free_spot("crate", World.start_cell + Vector2i(0, 14)), 0, 0, true)
	crate.inv = {"iron_ingot": 40, "iron_ore": 30}
	Sim.sys("machines").set_recipe(World.place("smelter", f.free_spot("smelter", crate.cell), 0, 0, true), "iron_ingot")
	var far: Vector2i = f.free_spot("constructor", World.start_cell + Vector2i(0, -14))
	f.refresh()
	var spot: Vector2i = f.fed_spot("constructor", far, "iron_plate", ["iron_ingot"])
	var mid := func(c: Vector2i) -> Vector2: return Iso.centre(c, Defs.buildings["constructor"]["size"], 0)
	check(mid.call(far).distance_to(crate.centre()) > reach and mid.call(spot).distance_to(crate.centre()) <= reach, "a new machine goes where its parts can be carried: %s" % spot)
	var b := World.place("constructor", far, 0, 0, true)
	Sim.sys("machines").set_recipe(b, "iron_plate")
	f.refresh()
	check(p._feed(b, {}).is_empty(), "no word about the distance at first")
	Sim.time += p.FAR_FOR + 1.0
	var s: Dictionary = p._feed(b, {})
	check(s.get("lift", false) and s["building"] == b.id and mid.call(s["target_cell"]).distance_to(crate.centre()) <= reach, "then it asks to move the machine: %s" % [s])
	if s.is_empty():
		return
	_well_said(s)
	coach._step = s
	coach.show_me()
	check(hud.tool != null and hud.tool.cell == s["target_cell"] and hud.tool.can_confirm(), "Show me holds the outline there")
	check(hud.tool_confirm() == 1, "one tap moves it")
	b = World.object_at(s["target_cell"])
	f.refresh()
	check(b != null and b.recipe == "iron_plate" and f.can_fetch("iron_ingot", b), "and the crew can feed it")
	hud.clear_selection()
	# Full of plates and no store near: a new one beside it.
	World.remove(crate, false)
	b.inbuf = {"iron_ingot": 5}
	b.outbuf = {"iron_plate": 9}
	f.refresh()
	for x in f.built("storage").duplicate():
		if x.centre().distance_to(b.centre()) <= reach:
			World.remove(x, false)
	f.refresh()
	s = p._empty(b, "iron_plate")
	check(s.get("sheet", "") == "build" and Defs.buildings[s["def_id"]]["class"] == "storage" and Vector2(s["target_cell"]).distance_to(b.centre()) <= reach,
		"goods that nobody can carry off ask for a store beside them: %s" % [s])
	_well_said(s)


## Every step has words the card can show, whatever the state.
func _well_said(s: Dictionary) -> void:
	check(s["title"] != "" and s["text"] != "", "%s says something" % s["id"])
	check(not (s["title"] + s["text"] + s["hint"]).contains("!"), "%s keeps calm" % s["id"])
	check(s["text"].count(". ") <= 1, "%s says it in two sentences: %s" % [s["id"], s["text"]])


# ---------------------------------------------------------------- the first steps, one by one

func _first_steps() -> void:
	var s := at("start:0.1", "a new colony")
	check(s["sheet"] == "goals", "the first step opens Goals")
	for key in ["id", "title", "text", "hint", "target_cell", "sheet"]:
		check(s.has(key), "a step has " + key)
	Common.reach("0.1")
	check(progress.collecting == "0.2", "the next milestone starts by itself")
	progress.stop_collecting()
	s = at("start:0.2", "after the hub, with the next one stopped")
	check(s["sheet"] == "goals" and s["title"] == "Start First machines", "the next milestone is started first: " + s["title"])
	_well_said(s)
	check(progress.collect("0.2"), "and it can be")
	s = at("place:pallet", "after the hub, before anything is dug")
	check(s["sheet"] == "build" and World.can_place("pallet", s["target_cell"])["ok"], "the pallet can go where the arrow points")
	var ore: Vector2i = coach._facts.deposit_spot("dig_site", "iron_ore")
	check(Vector2(s["target_cell"] - ore).length() < 4.0, "and that is beside the ore: %s, %s" % [s["target_cell"], ore])
	_well_said(s)
	var pallet := World.place("pallet", s["target_cell"])
	s = at("place:dig_site", "the pallet is laid out")
	check(s["sheet"] == "build" and World.can_place("dig_site", s["target_cell"])["ok"], "the dig site can go where the arrow points")
	var dig := World.place("dig_site", s["target_cell"])
	s = at("build:dig_site", "a blueprint stands")
	check(not s["act"], "waiting for the crew is not something to do")
	World.finish(dig)
	World.finish(pallet)
	s = at("wait:iron_ore", "the dig site is built")
	World.stock_add("iron_ore", 6)
	s = at("wait:iron_ore", "some ore is there")
	check(s["hint"].contains("6 of 10"), "the hint counts: " + s["hint"])
	var hub: Building = World.of_class("hub")[0]
	World.insert(hub, "iron_ore", 3)
	s = at("wait:iron_ore", "some of it is at the hub")
	check(s["hint"].contains("9 of 10"), "storage and hub count together: " + s["hint"])
	World.insert(hub, "iron_ore", 7)
	Sim.step(1)
	check(World.milestones_done.has("0.2"), "all of it is there")
	check(progress.collecting == "0.3", "and the next one is under way")
	at("scan", "the scanner has arrived")
	Sim.sys("explore").scan(Sim.sys("crew").astronauts[0], "iron_ore")
	s = at("place:miner", "after a scan")
	World.place("miner", s["target_cell"], 0, 0, true)
	s = at("place:smelter", "a miner stands")
	var smelter := World.place("smelter", s["target_cell"], 0, 0, true)
	s = at("recipe:iron_ingot", "a smelter without a recipe")
	check(s["building"] == smelter.id, "the step knows which smelter")
	Sim.sys("machines").set_recipe(smelter, "iron_ingot")
	at("wait:iron_ingot", "the smelter has a recipe")
	# Out of order: the goods are simply there.
	World.stock_add("iron_ingot", 10)
	s = at("deliver:0.3", "ingots from elsewhere")
	check(not s["act"], "the crew brings them")
	_well_said(s)


# ---------------------------------------------------------------- a whole tier by the coach's word alone

## Does what the current step says. Returns false when it only has to wait.
func follow(s: Dictionary) -> bool:
	if s["id"].begins_with("start:"):
		check(progress.collect(s["id"].trim_prefix("start:")), "the coach only says Start when it works: " + s["id"])
		return true
	if s["id"].begins_with("scan"):
		Sim.sys("explore").scan(Sim.sys("crew").astronauts[0], "iron_ore")
		Sim.step(1)
		return true
	if s["id"].begins_with("recipe:"):
		Sim.sys("machines").set_recipe(World.buildings[s["building"]], Sim.sys("coach")._facts.recipe_for(s["item"]))
		return true
	if s["id"] == "no_recipe":
		var can: Array = Sim.sys("machines").recipes_for(World.buildings[s["building"]])
		Sim.sys("machines").set_recipe(World.buildings[s["building"]], Sim.sys("coach")._facts.recipe_for(s["item"]) if s["item"] != "" else can[0])
		return true
	if s["id"].begins_with("try:") and s["target_cell"].x < 0:
		return false
	if s["id"] == "storage_full" and s["def_id"] == "" and s["target_cell"].x >= 0:
		World.remove(World.object_at(s["target_cell"]))
		return true
	if s["def_id"] == "" or not s["act"]:
		return false
	if s["def_id"] == "power_pole":
		var old := World.buried_at(s["target_cell"])
		check(old != null and Swap.check("power_pole", old)["ok"], "the box goes into a cable")
		return not Swap.apply([["power_pole", old]]).is_empty()
	if not s["ends"].is_empty():
		var route: Array = Sim.sys("belts").plan_route(s["def_id"], s["ends"][0], s["ends"][1], 0)
		check(not route.is_empty(), "there is a route for " + s["title"])
		if s["def_id"] == "cable":
			return Sim.sys("power").lay(route).size() == route.size() and not route.is_empty()
		for r in route:
			World.place(r["def_id"], r["cell"], r["facing"], r["level"])
		return not route.is_empty()
	check(World.place(s["def_id"], s["target_cell"]) != null, "the marked spot takes a %s" % s["def_id"])
	return true


func _play() -> void:
	Sim.main.new_game(1)
	var last := ""
	var since := 0.0
	while not World.milestones_done.has("1.1"):
		var s: Dictionary = coach.current()
		if s["id"] != last:
			last = s["id"]
			since = Sim.time
			_well_said(s)
		if Sim.time - since > 600.0 or fails > 3:
			check(false, "the colony gets on, at %d s: %s, %s (%s)" % [Sim.time, s["id"], s["text"], s["hint"]])
			return
		if not follow(s):
			Sim.step(10)
			# Food and water cannot be made this early, so a long game needs some from outside.
			if World.stock("drinking_water") < 8:
				Common.hub().inv["drinking_water"] = 8
			if World.stock("ration") < 6:
				Common.hub().inv["ration"] = 6


## From the milestone Power on, by the coach's word alone: a generator with coal, a cable to every machine, and boxes
## where a cable splits. In the end everything has power.
func _power() -> void:
	var power := Sim.sys("power")
	for item in ["ration", "drinking_water"]:
		World.stock_add(item, 60)
	_build("habitat")
	_build("canteen")
	for group in [["smelter", "iron_ingot"], ["constructor", "iron_plate"], ["constructor", "copper_plate"]]:
		_build(group[0], group[1])
	for item in ["coal", "iron_plate", "iron_rod", "copper_plate", "concrete", "copper_ingot"]:
		World.stock_add(item, 100)
	power._grace = 30.0
	var seen := {}
	var since := Sim.time
	while Sim.time - since < 1500.0 and fails < 4:
		var s: Dictionary = coach.current()
		var kind: String = s["def_id"]
		if power.apart().is_empty() and power.unserved().is_empty() and power.grid_active() and World.buildings.values().all(func(b: Building) -> bool: return b.powered):
			break
		# Only the steps about power are carried out; the rest of the colony is made to do without.
		if ["coal_generator", "cable", "power_pole"].has(kind) and s["act"]:
			if not seen.has(kind):
				seen[kind] = s
				_well_said(s)
			follow(s)
		Sim.step(10)
	check(seen.has("coal_generator"), "first it asks for a generator: %s" % [seen.keys()])
	check(seen.has("cable"), "then for a cable: %s" % [seen.keys()])
	check(seen.has("power_pole"), "and for a junction box to split it: %s" % [seen.keys()])
	var s: Dictionary = coach.current()
	check(World.buildings.values().all(func(b: Building) -> bool: return b.powered), "all have power, the last step was %s: %s %s" % [s["id"], s["title"], s["text"]])


# ---------------------------------------------------------------- problems

func _urgent() -> void:
	var crew := Sim.sys("crew")
	check(coach.current()["id"] != "no_bed", "beds are not asked for before their parts are there")
	check(crew.arrival_block() != "" and not crew.feeds_itself(), "nobody is invited before the first meal")
	World.flags["cooked"] = true
	for item in Defs.buildings["habitat"]["cost"]:
		World.stock_add(item, int(Defs.buildings["habitat"]["cost"][item]))
	var bed := at("no_bed", "nobody new can come")
	check(bed["def_id"] == "habitat" and not bed["urgent"], "the step is about the habitat, and only a suggestion")
	later()
	_build("habitat")
	_build("canteen")
	var s: Dictionary = coach.current()
	check(not s["urgent"], "nothing is wrong yet, got " + s["id"])
	_hold()

	var bench := _build("workbench")
	bench.recipe = ""
	s = coach.current()
	check(s["id"] == "no_recipe" or s["id"].begins_with("recipe:"), "a machine without a recipe is noticed, got " + s["id"])
	check(s["building"] == bench.id, "and pointed at")
	World.remove(bench)

	# A blueprint short of something that cannot be made.
	Defs.add_item("t_rare", {"name": "Rare part"})
	Defs.add_building("t_shrine", {"name": "Shrine", "class": "deco", "size": Vector2i(1, 1), "cost": {"t_rare": 2}})
	var site := World.place("t_shrine", coach._facts.free_spot("t_shrine", coach._facts.home()))
	check(site != null and coach.current()["id"] != "site_stuck", "a new blueprint gets a minute")
	if site != null:
		Sim.time += 70.0
		at("site_stuck", "a blueprint has waited over a minute")
		Sim.time += 100.0
		check(coach.current()["id"] != "site_stuck", "a mild problem steps aside after a while")
		Sim.time += 400.0
		at("site_stuck", "and comes back later")
		World.remove(site)
	later()

	var a: Object = crew.astronauts[0]
	a.stuck = true
	at("walled_in", "somebody is walled in")

	for b in World.of_class("canteen") + World._storages():
		b.inv.erase("drinking_water")
	later()
	at("low_water", "no water left beats being walled in")
	a.state = "thirsty"
	at("no_water", "somebody is thirsty and there is nothing to drink")
	a.state = "collapsed"
	a.countdown = 100.0
	s = at("collapsed", "a collapse comes before everything")
	check(s["urgent"] and s["target_cell"] == Vector2i(a.pos.round()), "the arrow goes to the one who collapsed")
	check(s["title"].contains(a.name) and s["hint"].contains("2 min"), "it says who and how long: " + s["hint"])
	_well_said(s)
	a.state = "fine"
	a.stuck = false
	World.stock_add("drinking_water", 60)
	later()
	check(not coach.current()["urgent"], "all is well again, got " + coach.current()["id"])

	for b in World.of_class("canteen") + World._storages():
		b.inv.erase("ration")
	at("low_food", "no food left")
	a.state = "hungry"
	at("no_food", "somebody is hungry and there is nothing to eat")
	a.state = "fine"
	World.stock_add("ration", 60)
	later()

	# Health and mood.
	crew.health.afflict(a, "bruised_ribs", "", 0.9)
	check(coach.current()["id"] != "hurt", "someone hurt with a bed gets well alone, got " + coach.current()["id"])
	a.has_bed = false
	s = at("hurt", "someone badly hurt has no bed")
	check(s["title"].contains(a.name) and s["title"].contains("hurt"), "it says who: " + s["title"])
	_well_said(s)
	a.has_bed = true
	World.unlock_building("medbay")
	_well_said(at("hurt", "a medical bay is known but not built"))
	World.unlocked_buildings.erase("medbay")
	check(_due().has("hurt"), "being hurt is explained once")
	a.conditions.clear()
	a.changed()
	later()
	a.health = 1.0
	check(not _due().has("candidates"), "no choice to explain yet")
	crew.candidates = crew.recruits.pair()
	check(_due().has("candidates"), "the first choice of crew is explained")
	crew.candidates = []
	for who in crew.astronauts:
		who.mood = 0.1
		who.mood_why = [["Nothing but packed rations", -0.05]]
	s = at("low_mood", "everyone is unhappy")
	check(s["hint"].contains("rations"), "with the main reason: " + s["hint"])
	_well_said(s)
	for who in crew.astronauts:
		who.mood = 0.5
	later()

	# Power.
	var bench2 := _build("workbench", "hand_iron_rod")
	bench2.def = bench2.def.duplicate()
	bench2.def["power"] = 5.0
	bench2.powered = false
	check(coach.current()["id"] != "unpowered", "power does not matter before the power grid")
	World.flags["power_grid"] = true
	at("unpowered", "a machine without power")
	World.flags.erase("power_grid")
	World.remove(bench2)
	later()

	for who in crew.astronauts:
		who.alive = false
		who.state = "dead"
	at("all_dead", "nobody is left")


## A problem keeps its title for a while, though it comes and goes or another one joins it.
func _hold() -> void:
	var stores: Array = World.of_class("canteen") + World._storages()
	var had: Array = stores.map(func(b: Building) -> int: return int(b.inv.get("drinking_water", 0)))
	for b in stores:
		b.inv.erase("drinking_water")
	at("low_water", "the water is gone")
	for i in stores.size():
		stores[i].inv["drinking_water"] = had[i]
	Sim.time += 10.0
	at("low_water", "ten seconds later it still says so")
	Sim.time += 11.0
	check(coach.current()["id"] != "low_water", "and later it does not")
	# Food for a few days is a warning with numbers.
	had = stores.map(func(b: Building) -> int: return int(b.inv.get("ration", 0)))
	for b in stores:
		b.inv.erase("ration")
	World.stock_add("ration", 4)
	var s := at("low_food", "little food")
	check(s["hint"].begins_with("4 packed rations") and s["hint"].contains("for 2 astronauts, about 2 days"), "it says how much is left: " + s["hint"])
	for i in stores.size():
		stores[i].inv["ration"] = had[i]
	later()
	coach.current()


func _due() -> Array:
	coach._facts.refresh()
	var none := {}
	return coach.Explainers.due(coach._facts, none, coach._guide.did).map(func(e: Dictionary) -> String: return e["id"])


# ---------------------------------------------------------------- the workshop tier and after

func _later() -> void:
	_build("habitat")
	_build("habitat")
	Common.reach("1.6")
	coach._guide.shown = {"try:splitter": 999.0}
	check(coach.current()["id"] != "place:elevator" and not coach._guide._food(progress.available()).is_empty(), "food comes before the tower")
	check(coach.current()["tower"].begins_with("Tower next"), "and the tower keeps its line: " + coach.current()["tower"])
	_build("kitchen", "meal")
	World.stock_add("iron_plate", 100)
	World.stock_add("iron_rod", 100)
	World.stock_add("copper_plate", 100)
	World.stock_add("iron_ingot", 50)
	World.stock_add("copper_ingot", 50)
	for item in Defs.buildings["elevator"]["cost"]:
		World.stock_add(item, int(Defs.buildings["elevator"]["cost"][item]))
	var s := at("place:elevator", "the foundation is bought")
	check(World.can_place("elevator", s["target_cell"])["ok"], "the tower fits where the arrow points")
	World.place("elevator", s["target_cell"], 0, 0, true)
	var lift: Dictionary = progress.elevator_status()
	check(lift["stage"] == "build", "the first section is being built")
	check(coach._guide.tower_line({"def_id": ""}).begins_with("Tower next: "), "the line names a part: " + coach._guide.tower_line({"def_id": ""}))
	check(coach.current()["id"] != "place:elevator", "the site is done")
	# Whatever the state, there is always something to say.
	for id in Defs.milestone_order:
		if not World.milestones_done.has(id):
			Common.reach(id)
			_well_said(coach.current())
			for item in ["ration", "drinking_water"]:
				World.stock_add(item, 20)


# ---------------------------------------------------------------- explanations and saving

func _explainers(main: Node) -> void:
	coach.seen.clear()
	coach._explain = {}
	World.place("smelter", coach._facts.free_spot("smelter", coach._facts.home()))
	coach._facts.refresh()
	var due: Array = coach.Explainers.due(coach._facts, coach.seen, coach._guide.did).map(func(e: Dictionary) -> String: return e["id"])
	check(due.has("build") and due.has("scanner"), "a blueprint and the scanner are explained: %s" % [due])
	check(not due.has("death") and not due.has("trains"), "nothing is explained before its time: %s" % [due])
	coach._explain_wait = 0.0
	coach._explain_next(0.1)
	var first: String = coach.explainer().get("id", "")
	check(first != "", "an explanation opens")
	coach.dismiss()
	check(coach.explainer().is_empty() and coach.seen.has(first), "tapping it away closes it for good")
	due = coach.Explainers.due(coach._facts, coach.seen, coach._guide.did).map(func(e: Dictionary) -> String: return e["id"])
	check(not due.has(first), "it does not come back")
	Sim.sys("crew").astronauts[0].alive = false
	due = coach.Explainers.due(coach._facts, coach.seen, coach._guide.did).map(func(e: Dictionary) -> String: return e["id"])
	check(due[0] == "death", "a death is spoken of first: %s" % [due])
	Sim.sys("crew").astronauts[0].alive = true
	await Common.frames(main)
	check(coach.card != null and coach.card.is_inside_tree(), "the card is on the screen")


func _saving(main: Node) -> void:
	coach.fold(true)
	coach._guide.did["scan"] = true
	coach._guide.shown["try:t"] = 5.0
	var id: String = coach.current()["id"]
	var known: Array = coach.seen.keys()
	var state: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	Sim.main.new_game(2)
	check(coach.seen.is_empty(), "a new game explains things again")
	coach.fold(false)
	check(World.load_dict(state), "the save loads")
	check(coach.collapsed, "the folded card stays folded")
	check(coach.seen.keys() == known, "what was explained stays explained")
	check(coach._guide.did.has("scan") and coach._guide.shown.get("try:t", 0.0) == 5.0, "optional steps are remembered")
	at(id, "the same step after loading")
	await Common.frames(main)
