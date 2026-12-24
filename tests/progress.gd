extends RefCounted
## Progression: the first colony, milestone order, gates and costs, and the elevator from an empty site to
## the last shipment. Uses its own small milestone and elevator tables, so content can change freely.

const Depot := preload("res://tests/play/depot.gd")
var fails: int = 0
var p: Object
var log: Array = []

const Instruments := preload("res://src/data/instruments.gd")
const OldSaves := preload("res://src/data/old_saves.gd")


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func run(main: Node) -> bool:
	p = Sim.sys("progress")
	if p == null:
		printerr("  FAIL: progress system is not registered")
		return false
	_real_start()
	_tables()
	p.milestone_bought.connect(func(id: String) -> void: log.append("bought " + id))
	p.section_built.connect(func(i: int) -> void: log.append("built %d" % i))
	p.shipment_sent.connect(func(i: int) -> void: log.append("sent %d" % i))
	p.game_won.connect(func() -> void: log.append("won"))
	main.new_game(1)
	_milestones()
	await _elevator(main)
	_loads(main)
	_old_save()
	return fails == 0


## A new game with the real content: hub, supplies and nothing unlocked but the free first milestone.
func _real_start() -> void:
	var hubs := World.of_class("hub")
	check(hubs.size() == 1, "one hub is standing at the start")
	check(hubs[0].cells().has(World.start_cell), "the hub stands on the start cell")
	check(World.stock("ration") > 0 and World.stock("drinking_water") > 0 and World.stock("iron_plate") > 0, "the hub holds starting supplies")
	check(World.unlocked_buildings.is_empty() and World.milestones_done.is_empty(), "nothing is unlocked before the first milestone")
	check(p.available() == ["0.1"] and p.can_buy("0.1")["ok"], "the first milestone is free")
	check(not World.accepts(hubs[0], "iron_plate"), "the hub takes no goods")
	check(p.buy("0.1") and World.is_unlocked("dig_site"), "the first milestone unlocks the dig site")
	check(World.is_unlocked("pallet"), "and somewhere to put the ore")
	var ore := false
	for c in World.deposits:
		if World.deposits[c]["item"] == "iron_ore" and World.can_place("dig_site", c)["ok"]:
			ore = true
	check(ore, "there is iron ore to dig at the start")


func _tables() -> void:
	for i in ["t_a", "t_b", "t_bell"]:
		Defs.add_item(i, {"name": i.trim_prefix("t_").to_upper() + " part"})
	Defs.add_building("t_hut", {"cost": {}})
	Defs.add_building("t_store", {"class": "storage", "capacity": 50})
	Defs.add_recipe("t_rec", {"machine": "t_m", "in": {"t_a": 1}, "out": {"t_b": 1}, "time": 1.0})
	Defs.tiers = [{"name": "Landing", "sections": 0}, {"name": "One", "sections": 0}, {"name": "Two", "sections": 1}, {"name": "Last", "sections": 2}]
	Defs.milestones = {
		"0.1": {"tier": 0, "name": "First", "cost": {}, "buildings": [], "recipes": []},
		"0.2": {"tier": 0, "name": "Second", "cost": {"t_a": 10}, "buildings": ["t_hut"], "recipes": ["t_rec"], "flags": ["t_flag"]},
		"1.1": {"tier": 1, "name": "Third", "cost": {"t_a": 1, "t_b": 2}},
		"1.2": {"tier": 1, "name": "Fourth", "cost": {}},
		"2.1": {"tier": 2, "name": "Fifth", "cost": {}},
		"3.1": {"tier": 3, "name": "Encore", "cost": {}},
	}
	Defs.milestone_order = ["0.1", "0.2", "1.1", "1.2", "2.1", "3.1"]
	Defs.elevator = [
		{"name": "Tower base", "tier": 1, "cost": {"t_a": 4, "t_b": 2}, "ship": {"t_bell": 3}},
		{"name": "Tower top", "tier": 2, "cost": {"t_a": 1}, "ship": {"t_bell": 1}},
		{"name": "Last song", "tier": 3, "milestone": "3.1", "cost": {}, "ship": {"t_bell": 2}},
	]


func _milestones() -> void:
	Depot.put()
	check(not p.buy("0.2"), "tier 0 runs in order")
	check(p.can_buy("0.2")["reason"] == "Finish First first.", "order reason: " + p.can_buy("0.2")["reason"])
	check(p.buy("0.1") and not p.buy("0.1"), "a milestone is bought once")
	check(p.available() == ["0.2"], "tier 0 shows the next milestone only")
	World.stock_add("t_a", 7)
	check(not p.buy("0.2") and World.stock("t_a") == 7, "too few parts: nothing is taken")
	check(p.can_buy("0.2")["reason"] == "Still needs 3 a parts.", "cost reason: " + p.can_buy("0.2")["reason"])
	check(not p.tier_open(1) and not p.can_buy("1.2")["ok"], "tier 1 waits for tier 0")
	World.stock_add("t_a", 5)
	check(not World.is_unlocked("t_hut"), "the hut is locked before its milestone")
	check(p.buy("0.2") and World.stock("t_a") == 2, "the cost is taken from stock")
	check(World.is_unlocked("t_hut") and World.unlocked_recipes.has("t_rec") and World.flags.get("t_flag", false), "buildings, recipes and flags are set")
	check(World.milestones_done.has("0.2") and log == ["bought 0.1", "bought 0.2"], "milestones are recorded and announced: %s" % [log])
	check(p.tier_open(1) and not p.tier_open(2), "tier 1 opens, tier 2 waits for a shipment")
	check(p.available() == ["1.1", "1.2"] and p.buy("1.2"), "later tiers run in any order")
	check(not p.can_buy("nope")["ok"], "unknown milestones cannot be bought")


func _elevator(main: Node) -> void:
	log.clear()
	World.seen.fill(1)
	World.terrain.fill(World.T.GROUND)
	check(p.elevator_status()["stage"] == "site", "no elevator yet: the site")
	var o := World.start_cell + Vector2i(20, 20)
	var e := World.place("elevator", o)
	check(e != null and p.elevator_status()["stage"] == "site" and not p.elevator_status()["wants"].is_empty(), "a blueprint is still the site")
	World.finish(e)
	Sim.step(1)
	check(e.wants == {"t_a": 4, "t_b": 2}, "the elevator asks for the first section: %s" % e.wants)
	check(p.describe(e) == "Building the tower base. Still needs 4 a parts and 2 b parts.", "build text: " + p.describe(e))
	check(not World.accepts(e, "t_bell"), "instruments wait until the section stands")
	check(World.insert(e, "t_a", 9) == 4, "it takes only what it needs")
	Sim.step(1)
	check(log.is_empty() and p.elevator_status()["stage"] == "build", "half a delivery builds nothing")

	# Save and load with the section half delivered.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	main.new_game(2)
	check(p.section == 0 and p.stage == "build" and not p.tier_open(1), "a new game starts over")
	check(World.load_dict(saved), "the game loads")
	e = World.object_at(o)
	Sim.step(2)
	check(p.elevator_status()["wants"] == {"t_b": 2}, "deliveries survive a save: %s" % p.elevator_status()["wants"])

	World.insert(e, "t_b", 2)
	Sim.step(1)
	check(log == ["built 0"] and p.sections_shipped() == 0 and not p.tier_open(2), "the section stands, tier 2 still waits: %s" % [log])
	Sim.step(1)
	check(p.elevator_status()["stage"] == "ship" and e.wants == {"t_bell": 3} and e.inv.is_empty(), "now it asks for instruments")
	check(p.describe(e) == "Ready to ship: needs 3 bell parts.", "ship text: " + p.describe(e))

	# Save and load in the middle of a shipment; then take the tower down and put it back.
	World.insert(e, "t_bell", 1)
	check(World.load_dict(JSON.parse_string(JSON.stringify(World.save_dict()))), "the game loads again")
	e = World.object_at(o)
	Sim.step(1)
	check(p.stage == "ship" and e.wants == {"t_bell": 2}, "a shipment survives a save")
	World.remove(e, true)
	check(World.stock("t_bell") == 1 and p.elevator_status()["stage"] == "site", "removing the elevator returns what was loaded")
	e = World.place("elevator", o, 0, 0, true)
	Sim.step(1)
	check(e.wants == {"t_bell": 3}, "a rebuilt elevator goes on with the same order")
	World.place("elevator", o + Vector2i(6, 0), 0, 0, true)
	await main.get_tree().process_frame
	check(World.of_class("elevator", false).size() == 1, "there is one elevator per colony")

	World.insert(e, "t_bell", 3)
	Sim.step(1)
	check(log == ["built 0", "sent 0"] and e.inv.is_empty() and World.stock("t_bell") == 1, "the shipment leaves: %s" % [log])
	check(p.tier_open(2) and not p.tier_open(3) and p.available().has("2.1"), "a shipment opens the next tier")
	Sim.step(1)
	check(p.elevator_status()["section"] == 1 and e.wants == {"t_a": 1}, "the next section is ordered")
	World.insert(e, "t_a", 1)
	Sim.step(2)
	World.insert(e, "t_bell", 1)
	Sim.step(3)
	check(log.slice(2) == ["built 1", "sent 1"] and e.wants.is_empty(), "the last song waits for its milestone: %s" % [log])
	check(p.describe(e) == "Next: last song. Reach the milestone Encore to go on.", "waiting text: " + p.describe(e))
	check(p.buy("3.1"), "the last tier is open")
	Sim.step(2)
	check(p.elevator_status()["stage"] == "ship" and e.wants == {"t_bell": 2}, "the last order needs no building")
	World.insert(e, "t_bell", 2)
	Sim.step(3)
	check(log.slice(4) == ["bought 3.1", "sent 2", "won"] and World.flags.get("won", false), "the last shipment wins the game: %s" % [log])
	check(p.elevator_status()["stage"] == "done" and p.describe(e) == "The full orchestra is in space.", "nothing is left to ship")
	Sim.step(5)
	check(log.count("won") == 1, "the game is won once")
	var d: Dictionary = p.save_state()
	check(not d["win_due"], "the news was told")
	d["win_due"] = true
	p.load_state(d)
	Sim.step(3)
	check(log.count("won") == 2, "a win that was not told before saving is told after loading")


## A shipment in three loads, with small requests from orbit beside it.
func _loads(main: Node) -> void:
	var bell: String = Instruments.ids()[0]
	var ask: int = Instruments.TABLE[bell]["ask"]
	Defs.elevator = [
		{"name": "Tower base", "tier": 1, "cost": {"t_a": 1}, "ship": {"t_bell": 7, bell: 2}, "cabins": 3},
		{"name": "Tower top", "tier": 2, "cost": {"t_a": 5}, "ship": {"t_bell": 1}},
	]
	check(p.load_of(Defs.elevator[0], 0) == {"t_bell": 2} and p.load_of(Defs.elevator[0], 2) == {"t_bell": 3, bell: 1}, "a shipment is split into loads")
	main.new_game(1)
	World.seen.fill(1)
	World.terrain.fill(World.T.GROUND)
	var went: Array = []
	var on_cabin := func(i: int, part: int, parts: int) -> void: went.append("cabin %d %d/%d" % [i, part, parts])
	var on_sent := func(i: int) -> void: went.append("sent %d" % i)
	var on_small := func(item: String, n: int) -> void: went.append("small %s %d" % [item, n])
	p.cabin_sent.connect(on_cabin)
	p.shipment_sent.connect(on_sent)
	p.small_sent.connect(on_small)
	var o := World.start_cell + Vector2i(20, 20)
	var e := World.place("elevator", o, 0, 0, true)
	Depot.put()
	World.stock_add(bell, 20)
	for id in Defs.milestone_order:
		World.milestones_done[id] = true
	Sim.step(30)
	check(p.orbit_status().is_empty(), "orbit asks for nothing before the first section stands")
	World.insert(e, "t_a", 1)
	Sim.step(30)
	check(p.orbit_status() == {"item": bell, "n": ask, "left": ask, "sent": 0}, "then it asks for an instrument in store: %s" % p.orbit_status())
	# From here on nobody brings any but the test.
	World.stock_take({bell: World.stock(bell)})
	Sim.sys("crew").astronauts.clear()
	check(p.elevator_status()["wants"] == {"t_bell": 2} and p.elevator_status()["cabins"] == 3, "the first load: %s" % p.elevator_status())
	check(e.wants == {"t_bell": 2, bell: ask}, "the elevator takes both: %s" % e.wants)
	check(p.describe(e).contains("cabin 1 of 3") and p.describe(e).contains("Orbit also asks for"), "both are described: " + p.describe(e))
	var work: Object = Sim.sys("crew").work
	work.clear()
	e.data["hold"] = true
	check(work.demand(e) == {bell: ask}, "holding the parts back does not hold back the small request: %s" % work.demand(e))
	e.data.erase("hold")

	World.insert(e, bell, 1)
	World.insert(e, "t_bell", 2)
	Sim.step(1)
	check(went == ["cabin 0 0/3"] and e.inv == {bell: 1}, "a load leaves without what orbit is waiting for: %s %s" % [went, e.inv])
	check(World.load_dict(JSON.parse_string(JSON.stringify(World.save_dict()))), "the game loads")
	Sim.sys("crew").astronauts.clear()
	e = World.object_at(o)
	Sim.step(1)
	check(p.cabin == 1 and p.orbit_status()["left"] == ask - 1 and p.elevator_status()["cabin"] == 2, "loads and requests survive a save: %s" % p.orbit_status())
	# The second load wants a bell as well, and the tower comes first.
	check(p.elevator_status()["wants"] == {"t_bell": 2, bell: 1}, "second load: %s" % p.elevator_status()["wants"])
	World.insert(e, bell, 1)
	Sim.step(1)
	check(p.elevator_status()["wants"] == {"t_bell": 2} and p.orbit_status()["left"] == ask - 1, "the tower is served first")
	World.insert(e, bell, ask)
	Sim.step(1)
	check(went.back() == "small %s %d" % [bell, ask] and p.orbit_status().is_empty(), "a full small cabin leaves: %s" % [went])
	check(p.elevator_status()["wants"] == {"t_bell": 2}, "and takes nothing from the tower")
	World.insert(e, "t_bell", 2)
	Sim.step(2)
	World.insert(e, "t_bell", 3)
	World.insert(e, bell, 1)
	Sim.step(2)
	check(went.back() == "sent 0" and p.section == 1 and p.cabin == 0, "the last load completes the shipment: %s" % [went])

	Sim.sys("crew").astronauts.clear()
	# Nothing comes in for a while: the cabin leaves with what it has.
	World.stock_add(bell, 20)
	Sim.step(int(p.orbit.PAUSE * 10.0) + 20)
	check(p.orbit_status().get("item", "") == bell, "after a pause orbit asks again")
	Sim.sys("crew").astronauts.clear()
	World.stock_take({bell: World.stock(bell)})
	World.insert(e, bell, 1)
	Sim.step(int(p.orbit.STALE * 10.0) + 30)
	check(went.back() == "small %s 1" % bell, "it does not wait for ever: %s" % [went])
	# A save from when the order was larger: what is too much comes back.
	e.inv["t_a"] = 9
	var had := World.stock("t_a")
	Sim.step(2)
	check(p.stage == "ship" and World.stock("t_a") == had + 4, "what a smaller order leaves over goes to storage (%d)" % (World.stock("t_a") - had))
	p.cabin_sent.disconnect(on_cabin)
	p.shipment_sent.disconnect(on_sent)
	p.small_sent.disconnect(on_small)


## Things that are gone turn into what took their place, wherever they lay.
func _old_save() -> void:
	var gone: String = OldSaves.RENAMED.keys()[0]
	var now: String = OldSaves.RENAMED[gone]
	World.reset(1)
	World.seen.fill(1)
	var store := World.place("t_store", World.start_cell + Vector2i(6, 6), 0, 0, true)
	store.inv = {gone: 2, now: 3}
	store.data["items"] = [[gone, 0.5, 0, 0.0]]
	var kept: Object = Sim.sys("firsts")
	kept._made = {gone: {"day": 3, "n": 4}, now: {"day": 2, "n": 5}}
	kept._shipped = {gone: 2, now: 1}
	World.unlocked_recipes[gone] = true
	var d: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	check(World.load_dict(d), "an old save loads")
	store = World.object_at(World.start_cell + Vector2i(6, 6))
	check(store.inv == {now: 5} and store.data["items"][0][0] == now, "old items are renamed and added up: %s" % store.inv)
	check(kept.day_of(now) == 2 and kept.made(now) == 9 and kept.shipped(now) == 3 and kept.day_of(gone) == 0, "and so is the record of firsts")
	check(not World.unlocked_recipes.has(gone), "old recipes are forgotten")
