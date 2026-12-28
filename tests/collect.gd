extends RefCounted
## One milestone at a time is collected at the hub: starting it, the crew bringing the parts, what lies there not
## being stock, reaching it by itself, stopping, choosing another one, and saving on the way.

const Depot := preload("res://tests/play/depot.gd")
const GoalsSheet := preload("res://src/ui/goals_sheet.gd")

var fails: int = 0
var p: Object
var crew: Object
var hub: Building
var store: Building
var reached: Array = []
## What the game said.
var notes: Array = []


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func run(main: Node) -> bool:
	p = Sim.sys("progress")
	Sim.running = false
	_tables()
	p.milestone_bought.connect(func(id: String) -> void: reached.append(id))
	World.alert.connect(func(_kind: String, text: String, _cell: Vector2i) -> void: notes.append(text))
	for part in [_starting, _crew_brings, _kept_apart, _needs_first, _stopping, _saving, _old_save, _new_costs]:
		_fresh(main)
		part.call()
	_fresh(main)
	await _sheet(main)
	return fails == 0


func _tables() -> void:
	for i in ["t_a", "t_b", "t_c"]:
		Defs.add_item(i, {"name": i.trim_prefix("t_").to_upper() + " part"})
	Defs.add_building("t_hut", {"name": "Hut", "class": "deco", "size": Vector2i(1, 1), "cost": {"t_a": 6}, "build_time": 1.0})
	Defs.tiers = [{"name": "Landing", "sections": 0}, {"name": "One", "sections": 0}]
	Defs.milestones = {
		"0.1": {"tier": 0, "name": "First", "cost": {}},
		"0.2": {"tier": 0, "name": "Second", "cost": {"t_a": 10}, "buildings": ["t_hut"]},
		"1.1": {"tier": 1, "name": "Third", "cost": {"t_a": 12, "t_b": 5}},
		"1.2": {"tier": 1, "name": "Fourth", "cost": {"t_b": 700}},
		"1.3": {"tier": 1, "name": "Fifth", "cost": {"drinking_water": 30, "meal": 6}},
	}
	Defs.milestone_order = Defs.milestones.keys()


## A new game with tier 0 done, and one large store.
func _fresh(main: Node) -> void:
	main.new_game(1)
	crew = Sim.sys("crew")
	hub = World.of_class("hub")[0]
	store = Depot.put()
	for id in ["0.1", "0.2"]:
		World.milestones_done[id] = true
	World.unlock_building("t_hut")
	reached.clear()


func _wait(seconds: int, cond: Callable) -> bool:
	for i in seconds:
		if cond.call():
			return true
		Sim.step(10)
	return cond.call()


func _starting() -> void:
	World.milestones_done.clear()
	check(not p.can_collect("0.2")["ok"] and not p.collect("0.2"), "tier 0 runs in order")
	check(p.collect("0.1") and World.milestones_done.has("0.1"), "a milestone without a cost is reached when it is started")
	check(p.collecting == "0.2" and not World.milestones_done.has("0.2"), "the next one of tier 0 starts by itself")
	check(notes.any(func(t: String) -> bool: return t.contains("Next: Second") and t.contains("10 a parts")), "and says so: %s" % [notes])
	p.stop_collecting()
	Sim.step(20)
	check(p.collecting == "", "stopped, it stays so")
	check(p.collect("0.2") and p.collecting == "0.2" and not World.milestones_done.has("0.2"), "one with a cost is only started")
	check(hub.wants == {"t_a": 10} and p.missing("0.2") == {"t_a": 10} and p.delivered("0.2").is_empty(), "the hub asks for its parts: %s" % hub.wants)
	check(World.accepts(hub, "t_a") and not World.accepts(hub, "t_b") and not World.accepts(hub, "ration"), "and takes nothing else")
	check(World.insert(hub, "t_a", 25) == 10, "and no more than it needs")
	Sim.step(1)
	check(World.milestones_done.has("0.2") and reached == ["0.1", "0.2"] and p.collecting == "" and World.is_unlocked("t_hut"), "it is reached by itself, once: %s" % [reached])
	check(hub.wants.is_empty() and hub.delivered.is_empty() and not World.accepts(hub, "t_a"), "after that the hub takes nothing")
	Sim.step(20)
	check(reached.size() == 2, "and nothing starts on its own")
	check(p.collecting == "", "from tier 1 on the player chooses")
	check(p.collect("1.2") and World.insert(hub, "t_b", 699) == 699 and World.accepts(hub, "t_b"), "there is room for any amount")


func _crew_brings() -> void:
	World.insert(store, "t_a", 40)
	World.insert(store, "t_b", 40)
	World.insert(store, "t_c", 40)
	Sim.step(100)
	check(hub.delivered.is_empty(), "nobody brings anything before a milestone is started")
	p.collect("1.1")
	check(_wait(20, func() -> bool: return not hub.delivered.is_empty()), "the crew starts to carry")
	check(p.describe(hub).begins_with("Collecting parts for Third. Here so far: "), "the card of the hub says so: " + p.describe(hub))
	check(_wait(120, func() -> bool: return reached == ["1.1"]), "the crew brings all of it: %s" % hub.wants)
	Sim.step(200)
	check(World.stock("t_a") == 28 and World.stock("t_b") == 35 and World.stock("t_c") == 40, "and takes exactly that out of storage: %d, %d" % [World.stock("t_a"), World.stock("t_b")])


func _kept_apart() -> void:
	var landed := hub.inv.duplicate()
	World.insert(store, "t_a", 3)
	p.collect("1.1")
	World.insert(hub, "t_a", 9)
	check(World.stock("t_a") == 3 and hub.inv == landed, "what came for a milestone is no stock: %d" % World.stock("t_a"))
	check(not World.stock_take({"t_a": 4}) and World.nearest_storage_with("t_a", hub.cell) == store, "nobody can take it again")
	check(p.delivered("1.1") == {"t_a": 9} and p.delivered("1.2").is_empty(), "it is counted: %s" % p.delivered("1.1"))
	check(not p.can_buy("1.1")["ok"] and p.can_buy("1.1")["reason"] == "Still needs 5 b parts.", "storage and hub count together: " + p.can_buy("1.1")["reason"])
	p.stop_collecting()
	World.insert(store, "drinking_water", 200)
	World.insert(store, "meal", 200)
	p.collect("1.3")
	World.insert(hub, "drinking_water", 10)
	World.insert(hub, "meal", 5)
	for b in World._storages():
		b.inv.erase("drinking_water")
		b.inv.erase("meal")
		b.inv.erase("ration")
	for a in crew.astronauts:
		a.water = 0.2
		a.food = 0.2
	Sim.step(300)
	check(p.delivered("1.3") == {"drinking_water": 10, "meal": 5}, "nobody eats or drinks it: %s" % p.delivered("1.3"))


## Water and food for the crew, and what is being built, come before the milestone.
func _needs_first() -> void:
	hub.inv.erase("drinking_water")
	hub.inv.erase("ration")
	World.insert(store, "drinking_water", 4)
	World.insert(store, "meal", 1)
	p.collect("1.3")
	Sim.step(300)
	check(hub.delivered.is_empty(), "the last water and food stay with the crew: %s" % hub.delivered)
	World.insert(store, "drinking_water", 100)
	World.insert(store, "meal", 100)
	check(_wait(200, func() -> bool: return reached == ["1.3"]), "with plenty of it the hub gets its share: %s" % hub.wants)
	var at: Vector2i = Sim.sys("coach")._facts.free_spot("t_hut", store.cell + Vector2i(0, 4))
	var site := World.place("t_hut", at)
	Sim.step(20)
	p.collect("1.1")
	World.insert(store, "t_a", 6)
	check(_wait(120, func() -> bool: return site.built), "a building site is served first: %s" % site.wants)
	check(hub.delivered.is_empty(), "and the hub waits: %s" % hub.delivered)


func _stopping() -> void:
	p.collect("1.1")
	World.insert(hub, "t_a", 7)
	World.insert(hub, "t_b", 2)
	p.stop_collecting()
	check(p.collecting == "" and hub.wants.is_empty() and hub.delivered.is_empty(), "stopping empties the order")
	check(World.stock("t_a") == 7 and World.stock("t_b") == 2 and int(store.inv.get("t_a", 0)) == 7, "and what was brought goes back into storage")
	p.stop_collecting()
	check(World.stock("t_a") == 7, "stopping twice gives nothing twice")
	# Another one instead, while someone may be on the way.
	p.collect("1.1")
	Sim.step(60)
	check(p.collect("1.2") and p.collecting == "1.2" and hub.wants == {"t_b": 700} and hub.delivered.is_empty(), "another milestone takes its place")
	check(p.collect("1.2") and p.collecting == "1.2", "starting the same one again changes nothing")
	Sim.step(300)
	check(World.stock("t_a") == 7 and not hub.delivered.has("t_a"), "all of the first one is back, what was in hand as well: %d" % World.stock("t_a"))
	check(World.stock("t_b") + int(hub.delivered.get("t_b", 0)) == 2, "nothing is lost or doubled")
	# With no storage it lies beside the hub.
	p.collect("1.1")
	World.insert(hub, "t_a", 5)
	for b in World.of_class("storage"):
		World.remove(b, false)
	p.stop_collecting()
	check(World.stock("t_a") == 5 and World.of_class("pile").size() == 1, "without a store the goods lie on the ground")


func _saving() -> void:
	World.insert(store, "t_a", 40)
	World.insert(store, "t_b", 3)
	p.collect("1.1")
	check(_wait(120, func() -> bool: return int(hub.delivered.get("t_a", 0)) >= 4), "test setup: some of it has come")
	var got := hub.delivered.duplicate()
	var wants := hub.wants.duplicate()
	var stock := World.stock("t_a")
	var text := JSON.stringify(World.save_dict())
	Sim.main.new_game(2)
	check(p.collecting == "" and World.of_class("hub")[0].wants.is_empty(), "a new game collects nothing")
	check(World.load_dict(JSON.parse_string(text)), "the save loads")
	hub = World.of_class("hub")[0]
	check(p.collecting == "1.1" and hub.delivered == got and hub.wants == wants and World.stock("t_a") == stock, "it goes on where it was: %s, %s" % [hub.delivered, hub.wants])
	var again: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	check(again["systems"]["progress"] == JSON.parse_string(text)["systems"]["progress"], "saved again it is the same")
	World.stock_add("t_b", 10)
	check(_wait(200, func() -> bool: return World.milestones_done.has("1.1")), "and the crew brings the rest: %s" % hub.wants)


## A save from when milestones were paid for out of storage.
func _old_save() -> void:
	World.insert(store, "t_a", 20)
	World.insert(store, "t_b", 20)
	var d: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	d["systems"]["progress"].erase("collecting")
	check(World.load_dict(d), "an old save loads")
	hub = World.of_class("hub")[0]
	Sim.step(50)
	check(p.collecting == "" and hub.wants.is_empty() and World.milestones_done.size() == 2, "nothing is collected in it")
	check(p.collect("1.1") and _wait(200, func() -> bool: return World.milestones_done.has("1.1")), "and a milestone can be started: %s" % hub.wants)


## What a milestone costs may change between two versions of the game.
func _new_costs() -> void:
	p.collect("1.1")
	World.insert(hub, "t_a", 10)
	World.insert(hub, "t_b", 1)
	var d: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	Defs.milestones["1.1"]["cost"] = {"t_a": 8, "t_b": 9}
	World.load_dict(d)
	hub = World.of_class("hub")[0]
	check(hub.wants == {"t_b": 8} and hub.delivered == {"t_a": 8, "t_b": 1} and World.stock("t_a") == 2, "it asks for the new amounts and gives back the rest: %s, %s" % [hub.wants, hub.delivered])
	Defs.milestones.erase("1.1")
	World.load_dict(d)
	hub = World.of_class("hub")[0]
	check(p.collecting == "" and hub.wants.is_empty() and World.stock("t_a") == 10, "a milestone that is gone gives everything back")
	Defs.milestones["1.1"] = {"tier": 1, "name": "Third", "cost": {"t_a": 12, "t_b": 5}}


func _sheet(main: Node) -> void:
	var hud: Control = main.hud
	hud.close_dialog()
	World.insert(store, "t_a", 40)
	hud.open_sheet("goals")
	var press := func(text: String, nth: int = 0) -> void:
		var all: Array = hud.sheet.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == text and b.is_visible_in_tree())
		check(all.size() > nth, "there is a button %s" % text)
		if all.size() > nth:
			check(all[nth].custom_minimum_size.y >= 88.0 or all[nth].size.y >= 88.0, "%s is large enough" % text)
			all[nth].pressed.emit()
			await main.get_tree().process_frame
			await main.get_tree().process_frame
	await main.get_tree().process_frame
	await press.call("Start")
	check(p.collecting == "1.1" and GoalsSheet.collecting() == "1.1", "Start on the first card starts it: " + p.collecting)
	await main.get_tree().process_frame
	await press.call("Stop")
	check(p.collecting == "", "Stop ends it")
	await main.get_tree().process_frame
	await press.call("Start", 1)
	check(p.collecting == "1.2", "another one can be started: " + p.collecting)
	hud.close_sheet()
