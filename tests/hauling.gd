extends RefCounted
## Goods never get stuck on the way: the last parts of an order, building sites nobody can get to, food and water that
## lie in no store, and stores left to the belts. The last two parts play the real game for days.

const Game := preload("res://tests/play/game.gd")
const Depot := preload("res://tests/play/depot.gd")
const O := Vector2i(150, 150)

var fails: int = 0
var crew: Node
var said: Array = []


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("  FAIL: ", what)


func run(main: Node) -> bool:
	crew = Sim.sys("crew")
	Sim.running = false
	_define()
	World.alert.connect(_hear)
	for part in [_last_parts, _straight_to_the_hub, _out_of_reach, _from_the_machine, _supply_counts, _nothing_left]:
		part.call()
	_one_closed_larder(main)
	_all_closed(main)
	World.alert.disconnect(_hear)
	return fails == 0


func _hear(_kind: String, text: String, _cell: Vector2i) -> void:
	said.append(text)


func _define() -> void:
	for i in ["t_a", "t_b"]:
		Defs.add_item(i, {"name": i.trim_prefix("t_").to_upper() + " part"})
	Defs.add_building("t_box", {"name": "Box", "class": "storage", "height": "low", "capacity": 40})
	Defs.add_building("t_mine", {"name": "Mine", "class": "miner", "ports": [{"cell": Vector2i.ZERO, "dir": 0, "io": "out", "kind": "belt"}]})
	Defs.add_building("t_site", {"class": "deco", "cost": {"t_a": 20}})
	Defs.add_recipe("t_boil", {"machine": "t_still", "in": {"t_b": 1}, "out": {"drinking_water": 1}, "time": 2.0})
	Defs.add_building("t_still", {"name": "Test still", "class": "machine", "machine": "t_still", "capacity": 10})


func fresh(people: int = 1) -> void:
	World.reset(1)
	World.seen.fill(1)
	for i in people:
		crew.spawn(O + Vector2i(i, 4))
		crew.astronauts[i].awake = 0.0


func put(id: String, x: int, y: int, built: bool = true) -> Building:
	return World.place(id, O + Vector2i(x, y), 0, 0, built)


## Rock all round a place, further than anyone reaches over.
func wall_in(x: int, y: int) -> void:
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			if dx != 0 or dy != 0:
				World.terrain[World.idx(O + Vector2i(x + dx, y + dy))] = World.T.ROCK


func until(cond: Callable, seconds: float, needy: bool = false) -> bool:
	for i in int(seconds * 2.0):
		if cond.call():
			return true
		Sim.step(5)
		if not needy:
			for a in crew.astronauts:
				a.food = 1.0
				a.water = 1.0
				a.awake = 0.0
	return cond.call()


## The hub lacks two pieces. The only store has as many as the crew piles up, but nobody gets to it; a machine has
## twenty ready. A full load does not fit the order, and nothing goes to storage.
func _last_parts() -> void:
	fresh()
	var hub := put("hub", -8, -8)
	hub.inv.clear()
	wall_in(12, 0)
	World.insert(put("t_box", 12, 0), "t_a", 30)
	var mine := put("t_mine", 4, 0)
	mine.outbuf = {"t_a": 20}
	hub.wants = {"t_a": 2}
	World.building_changed.emit(hub)
	Sim.step(300)
	check(World.stock("t_a") >= crew.work.share("t_a"), "test setup: storage holds enough of it")
	check(until(func() -> bool: return hub.wants.is_empty(), 120.0), "the last two parts reach the hub: %s" % hub.wants)
	check(int(mine.outbuf["t_a"]) == 18, "and no more than two left the machine: %s" % mine.outbuf)
	# The same for the tower.
	var tower := put("elevator", -6, 6)
	tower.data["hold"] = false
	var got := false
	for i in 200:
		if not got:
			tower.wants = {"t_a": 1}
		Sim.step(5)
		got = got or int(tower.inv.get("t_a", 0)) > 0 or tower.wants.is_empty()
		for a in crew.astronauts:
			a.food = 1.0
			a.water = 1.0
	check(got, "and the last one the tower")


## With no store at all the parts still come: straight from the machine.
func _straight_to_the_hub() -> void:
	fresh()
	var hub := put("hub", -8, -8)
	hub.inv.clear()
	put("t_mine", 4, 0).outbuf = {"t_a": 3}
	hub.wants = {"t_a": 3}
	World.building_changed.emit(hub)
	check(until(func() -> bool: return hub.wants.is_empty(), 60.0), "from the machine to the hub: %s" % hub.wants)


func _out_of_reach() -> void:
	fresh()
	var hub := put("hub", -8, -8)
	hub.inv.clear()
	World.insert(put("t_box", 5, 3), "t_a", 20)
	wall_in(12, 0)
	var site := put("t_site", 12, 0, false)
	hub.wants = {"t_a": 20}
	World.building_changed.emit(hub)
	Sim.step(1)
	crew.work._rank()
	check(crew.work.to_spare("t_a") <= 0, "a site is served before the hub")
	check(until(func() -> bool: return hub.wants.is_empty(), 400.0), "one nobody can get to keeps nothing back: %s" % hub.wants)
	check(not site.built and crew.work._cut_off.has(site.id), "it is still waiting")
	# The rock is gone: it counts again and is built.
	World.terrain.fill(World.T.GROUND)
	World.insert(World.object_at(O + Vector2i(5, 3)), "t_a", 20)
	check(until(func() -> bool: return site.built, 400.0), "with a way it is built: %s" % site.wants)


## Every store is shut and empty, and the still is full.
func _from_the_machine() -> void:
	fresh(2)
	World.set_belts_only(put("t_box", 3, 3), true)
	var still := put("t_still", 6, 0)
	still.recipe = "t_boil"
	still.outbuf = {"drinking_water": 10}
	var kitchen := put("t_mine", 8, 4)
	kitchen.outbuf = {"ration": 10}
	World.remove(World.object_at(O + Vector2i(3, 3)), false)
	World.building_changed.emit(still)
	World.building_changed.emit(kitchen)
	for a in crew.astronauts:
		a.water = 0.3
		a.food = 0.3
	check(crew.needs.outlook(crew.astronauts[0]).contains("where it is made"), "the card says where they go: " + crew.needs.outlook(crew.astronauts[0]))
	check(until(func() -> bool: return crew.astronauts.all(func(a: Object) -> bool: return a.water > 0.8 and a.food > 0.5), 60.0, true), "they drink and eat from the machines")
	check(int(still.outbuf.get("drinking_water", 0)) == 8, "one bottle each: %s" % still.outbuf)
	# And so does a rescue.
	var v: Object = crew.astronauts[0]
	crew.astronauts[1].water = 1.0
	v.water = 0.0
	Sim.step(2)
	check(v.state == "collapsed", "test setup: someone has collapsed")
	check(until(func() -> bool: return v.able(), 60.0, true), "a rescuer fetches water from the still")


func _supply_counts() -> void:
	fresh()
	var box := put("t_box", 3, 3)
	World.insert(box, "drinking_water", 5)
	World.set_belts_only(box, true)
	var still := put("t_still", 6, 0)
	still.recipe = "t_boil"
	still.outbuf = {"drinking_water": 3}
	World.building_changed.emit(still)
	check(crew.supply("drinking_water") == 8, "bottles in a store for belts and in the still count: %d" % crew.supply("drinking_water"))
	box.remove_marked = true
	check(crew.supply("drinking_water") == 3, "those in a store that is taken down do not: %d" % crew.supply("drinking_water"))
	box.remove_marked = false
	crew.astronauts[0].avoid[box.id] = World.tick + 50
	check(crew.supply("drinking_water") == 3, "nor what nobody finds a way to: %d" % crew.supply("drinking_water"))
	var other: Object = crew.spawn(O + Vector2i(2, 5))
	check(crew.supply("drinking_water") == 8 and other != null, "one who does is enough: %d" % crew.supply("drinking_water"))


## Plenty of water behind rock: the warning comes all the same.
func _nothing_left() -> void:
	fresh()
	wall_in(8, 0)
	World.insert(put("t_box", 8, 0), "drinking_water", 20)
	var a: Object = crew.astronauts[0]
	a.water = 0.34
	said.clear()
	until(func() -> bool: return a.state == "collapsed", 200.0, true)
	check(said.any(func(t: String) -> bool: return t.contains("there is nothing to drink")), "somebody says there is nothing to drink: %s" % [said])


## All there is to eat and drink lies in one store that the player left to the belts.
func _one_closed_larder(main: Node) -> void:
	main.new_game(1)
	crew.auto_choose = false
	for b in World._storages():
		b.inv.clear()
	var store := Depot.put()
	World.insert(store, "drinking_water", 60)
	World.insert(store, "ration", 60)
	World.set_belts_only(store, true)
	_live(6.0, "one closed larder")
	check(store.count(store.inv) < 110, "they lived on it: %s" % store.inv)


## From the first machines on every store is for belts only, new ones as well.
func _all_closed(main: Node) -> void:
	main.new_game(1)
	var g := Game.new(main)
	g.quiet = true
	check(g.play(Game.STEPS[0], "workbench"), "test setup: the first tier is played")
	var progress := Sim.sys("progress")
	# What there is lies in stores the crew may only open for a site or the hub.
	World.insert(Depot.put(), "iron_plate", 60)
	World.insert(World.of_class("storage")[-1], "iron_rod", 40)
	World.insert(World.of_class("storage")[-1], "iron_ingot", 20)
	for b in World.of_class("storage"):
		World.set_belts_only(b, true)
	var site := g.build("crate", g.near_hub(4, 6))
	check(progress.collect("1.2"), "the next milestone is started")
	_live(6.0, "all stores closed", func() -> void:
		for b in World.of_class("storage"):
			if not World.belts_only(b):
				World.set_belts_only(b, true))
	check(site.built, "a building site gets its parts: %s" % site.wants)
	check(World.milestones_done.has("1.2"), "and the hub: %s" % World.of_class("hub")[0].wants)


func _live(days: float, what: String, each: Callable = Callable()) -> void:
	var worst := 1.0
	for i in int(days * Sim.DAY):
		Sim.step(10)
		if each.is_valid():
			each.call()
		for a in crew.astronauts:
			worst = minf(worst, minf(a.water, a.food))
			if a.state == "collapsed" or not a.alive:
				check(false, "%s: %s has collapsed on day %.1f: water %.2f, food %.2f" % [what, a.name, i / Sim.DAY, a.water, a.food])
				return
	print("  %s: %d people lived %d days, the lowest need was %.2f" % [what, crew.living(), int(days), worst])
