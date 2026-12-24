extends RefCounted
## The crew: walking, jobs, needs, death, arrivals, saving.

const Nav := preload("res://src/systems/crew/nav.gd")
const O := Vector2i(150, 150)

var fails: int = 0
var crew: Node
var said: Array = []


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func content() -> void:
	for id in ["ration", "meal", "drinking_water"]:
		if not Defs.items.has(id):
			Defs.add_item(id, {"shape": "food"})
	Defs.add_item("t_plate", {"name": "Test plate", "shape": "plate"})
	Defs.add_item("t_ore", {"name": "Test ore", "shape": "ore"})
	Defs.add_recipe("t_smelt", {"machine": "t_smelter", "in": {"t_ore": 1}, "out": {"t_plate": 1}, "time": 2.0})
	Defs.add_building("t_hub", {"class": "hub", "size": Vector2i(2, 2), "capacity": 1000})
	Defs.add_building("t_store", {"class": "storage", "capacity": 200})
	Defs.add_building("t_wall", {"class": "deco"})
	Defs.add_building("t_low", {"class": "belt", "height": "low", "cost": {"t_plate": 1}, "build_time": 0.6})
	Defs.add_building("t_path", {"class": "walkway", "height": "floor"})
	Defs.add_building("t_platform", {"class": "platform", "height": "floor", "params": {"level": 1}})
	Defs.add_building("t_stairs", {"class": "stairs"})
	Defs.add_building("t_house", {"class": "habitat", "cost": {"t_plate": 6}, "params": {"beds": 3}})
	Defs.add_building("t_canteen", {"class": "canteen", "capacity": 40, "params": {"stores": true, "accept": ["ration", "meal", "drinking_water"]}})
	Defs.add_building("t_medbay", {"class": "medbay", "params": {"beds": 1}})
	Defs.add_building("t_pad", {"class": "landing_pad", "height": "floor", "size": Vector2i(2, 2)})
	Defs.add_building("t_miner", {"class": "miner", "capacity": 10, "ports": [{"io": "out", "kind": "belt", "cell": Vector2i.ZERO, "dir": 0}], "params": {"rate": 0.0}})
	Defs.add_building("t_machine", {"class": "machine", "machine": "t_smelter", "capacity": 10,
		"ports": [{"io": "in", "kind": "belt", "cell": Vector2i.ZERO, "dir": 2}, {"io": "out", "kind": "belt", "cell": Vector2i.ZERO, "dir": 0}]})


## Flat, empty, lit ground with `n` astronauts near the start and no buildings.
func fresh(n: int) -> void:
	World.reset(1)
	World.seen.fill(1)
	Sim.time = 0.0
	for i in n:
		crew.spawn(O + Vector2i(-2 - i, 0), "T%d" % i)
	said.clear()


func put(id: String, at: Vector2i, facing: int = 0, level: int = 0) -> Building:
	var b := World.place(id, at, facing, level, true)
	check(b != null, "test setup: %s at %s" % [id, at])
	return b


func heard(part: String) -> int:
	var n := 0
	for s in said:
		if part in s:
			n += 1
	return n


func _hear(_kind: String, text: String, _cell: Vector2i) -> void:
	said.append(text)


## Steps until the condition holds; returns the seconds it took, or -1.
func until(cond: Callable, seconds: float) -> float:
	for i in int(seconds * 10):
		if cond.call():
			return i * 0.1
		Sim.step(1)
	return seconds if cond.call() else -1.0


func keep_fed() -> void:
	for a in crew.astronauts:
		a.food = 1.0
		a.water = 1.0


func run(_main: Node) -> bool:
	crew = Sim.sys("crew")
	if crew == null:
		printerr("  FAIL: no crew system")
		return false
	# Only the crew is tested here; the other systems must not add to the scene.
	var systems: Array = Sim.systems
	Sim.systems = systems.filter(func(s: Dictionary) -> bool: return s["name"] == "crew")
	Sim.running = false
	World.alert.connect(_hear)
	content()
	crew.auto_choose = true
	check(crew.astronauts.size() == 2 and crew.astronauts[0].name != crew.astronauts[1].name, "a new game has two astronauts")
	for t in ["paths", "walking", "stairs", "meeting", "stand_aside", "walled_in", "building", "belts_in_one_trip",
			"dismantling", "hauling", "water_first", "needs", "canteen", "rescue", "medbay", "death", "arrivals", "relief", "sleep", "orders", "saving"]:
		var before := fails
		call("t_" + t)
		if fails > before:
			printerr("  in ", t)
	Sim.systems = systems
	World.alert.disconnect(_hear)
	return fails == 0


func t_paths() -> void:
	fresh(0)
	var straight: Array = crew.find_path(O, O + Vector2i(6, 0))
	check(straight.size() == 7 and straight[0] == O and straight[6] == O + Vector2i(6, 0), "straight path")
	for y in range(-2, 3):
		put("t_wall", O + Vector2i(3, y))
	var round_it: Array = crew.find_path(O, O + Vector2i(6, 0))
	check(round_it.size() == 13, "shortest way around a wall, got %d" % round_it.size())
	for i in range(1, round_it.size()):
		check(World.walk(round_it[i]) != World.Walk.BLOCKED and (round_it[i] - round_it[i - 1]).length_squared() == 1, "each step is legal")
	fresh(0)
	for y in range(-20, 21):
		put("t_low", O + Vector2i(3, y))
		put("t_low", O + Vector2i(4, y))
	check(crew.find_path(O, O + Vector2i(6, 0)).size() == 7, "hops over two low pieces in a row")
	check(crew.find_path(O, O + Vector2i(3, 0)).is_empty(), "cannot stop on a low piece")
	fresh(0)
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		put("t_wall", O + d)
	check(crew.find_path(O, O + Vector2i(6, 0)).is_empty(), "no way out of a closed cell")
	check(crew.find_path(O + Vector2i(6, 0), O).is_empty(), "no way in either")


func walk_time(a: Object, to: Vector2i) -> float:
	crew.send_to(a, to)
	return until(func() -> bool: return a.pos == Vector2(to), 30.0)


func t_walking() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	a.put_at(Nav.node(O))
	var plain := walk_time(a, O + Vector2i(12, 0))
	check(absf(plain - 4.0) < 0.35, "three cells per second, 12 cells took %.1f" % plain)
	for x in range(-1, 14):
		World.terrain[World.idx(O + Vector2i(x, 5))] = World.T.ROUGH
		put("t_wall", O + Vector2i(x, 4)); put("t_wall", O + Vector2i(x, 6))
	a.put_at(Nav.node(O + Vector2i(0, 5)))
	var rough := walk_time(a, O + Vector2i(12, 5))
	check(absf(rough - 8.0) < 0.5, "half speed on rough ground, took %.1f" % rough)
	for x in range(-1, 14):
		put("t_path", O + Vector2i(x, 5))
	a.put_at(Nav.node(O + Vector2i(0, 5)))
	var paved := walk_time(a, O + Vector2i(12, 5))
	check(absf(paved - 3.2) < 0.35, "faster on walkways, took %.1f" % paved)
	put("t_low", O + Vector2i(6, 5))
	a.put_at(Nav.node(O + Vector2i(0, 5)))
	crew.send_to(a, O + Vector2i(12, 5))
	var top := 0.0
	for i in 60:
		Sim.step(1)
		top = maxf(top, a.lift)
		check(a.moving() or World.walk(a.cell()) <= World.Walk.SLOW, "never stops on a low piece")
	check(top > 20.0 and a.lift == 0.0 and a.pos.x > O.x + 11, "jumps over the low piece")
	# Something is built across the way while they walk.
	fresh(1)
	a = crew.astronauts[0]
	crew.send_to(a, O + Vector2i(8, 0))
	Sim.step(8)
	for y in range(-1, 2):
		put("t_wall", O + Vector2i(4, y))
	check(until(func() -> bool: return a.pos == Vector2(O + Vector2i(8, 0)), 15.0) > 0.0, "finds another way when the path is built over")


func t_stairs() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	put("t_stairs", O, 0)
	for x in range(1, 4):
		put("t_platform", O + Vector2i(x, 0), 0, 1)
	crew.send_to(a, O + Vector2i(3, 0), 1)
	check(until(func() -> bool: return a.pos == Vector2(O + Vector2i(3, 0)) and a.level == 1, 15.0) > 0.0, "walks up the stairs to the platform")
	crew.send_to(a, O + Vector2i(3, 1), 0)
	check(until(func() -> bool: return a.pos == Vector2(O + Vector2i(3, 1)) and a.level == 0, 20.0) > 0.0, "and down again")
	check(Nav.neighbour(Nav.node(O + Vector2i(0, 1)), 3) == -1, "stairs cannot be entered from the side")
	check(Nav.neighbour(Nav.node(O + Vector2i(1, 0)), 2) == -1, "nor from underneath the platform")
	World.remove(World.floor_at(O + Vector2i(3, 0), 1), false)
	# Stairs on a cliff cell join both sides on the ground.
	fresh(0)
	for y in World.H:
		World.terrain[World.idx(Vector2i(O.x + 3, y))] = World.T.CLIFF
	check(crew.find_path(O, O + Vector2i(6, 0)).is_empty(), "a cliff blocks")
	World.terrain[World.idx(O + Vector2i(3, 0))] = World.T.GROUND
	put("t_stairs", O + Vector2i(3, 0), 0)
	World.terrain[World.idx(O + Vector2i(3, 0))] = World.T.CLIFF
	check(crew.find_path(O, O + Vector2i(6, 0)).size() == 7 and crew.find_path(O + Vector2i(6, 0), O).size() == 7, "stairs cross a cliff both ways")


func t_meeting() -> void:
	fresh(2)
	for x in range(-1, 12):
		put("t_wall", O + Vector2i(x, -1)); put("t_wall", O + Vector2i(x, 1))
	var a: Object = crew.astronauts[0]
	var b: Object = crew.astronauts[1]
	a.put_at(Nav.node(O)); b.put_at(Nav.node(O + Vector2i(10, 0)))
	crew.send_to(a, O + Vector2i(10, 0)); crew.send_to(b, O)
	var there := func() -> bool: return a.pos.x > O.x + 8 and b.pos.x < O.x + 2
	check(until(there, 12.0) > 0.0, "two astronauts pass in a corridor")
	fresh(6)
	Sim.step(200)
	for i in 6:
		crew.astronauts[i].wander_in = 1000.0
	Sim.step(100)
	var cells := {}
	for x in crew.astronauts:
		cells[x.node] = true
	check(cells.size() == 6, "idle astronauts stand on cells of their own")


func t_stand_aside() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	a.wander_in = 100.0
	put("t_wall", a.cell())
	Sim.step(10)
	check(World.walk(a.cell()) == World.Walk.FREE and not a.moving(), "steps out of a finished building")


func t_walled_in() -> void:
	fresh(1)
	put("t_hub", O + Vector2i(6, 0))
	var a: Object = crew.astronauts[0]
	var c: Vector2i = a.cell()
	for d in Iso.DIRS:
		put("t_wall", c + d)
	Sim.step(250)
	check(not a.stuck, "not reported at once")
	Sim.step(150)
	check(a.stuck and heard("is walled in") == 1, "a walled in astronaut is reported once")
	World.remove(World.object_at(c + Vector2i(1, 0)), false)
	Sim.step(120)
	check(not a.stuck, "no longer stuck once there is a way out")


func t_building() -> void:
	fresh(2)
	var store := put("t_store", O)
	store.inv = {"t_plate": 9}
	var house := World.place("t_house", O + Vector2i(8, 0))
	check(crew.site_status(house) == "Waiting for 6 test plates.", "status names the missing parts: " + crew.site_status(house))
	var time := until(func() -> bool: return house.built, 30.0)
	check(time > 3.0 and time < 20.0, "the blueprint is supplied and built, took %.1f" % time)
	Sim.step(30)
	check(store.inv == {"t_plate": 3} and crew.astronauts[0].carry.is_empty() and crew.astronauts[1].carry.is_empty(), "exactly its parts were used")
	check(crew.site_status(house) == "", "no status for a finished building")
	check(crew.beds() == 3, "its beds count")
	var second := World.place("t_house", O + Vector2i(8, 4))
	Sim.step(300)
	check(not second.built and second.wants == {"t_plate": 3} and crew.site_status(second) == "Waiting for 3 test plates.", "a site waits for parts that are nowhere")
	store.inv = {"t_plate": 3}
	check(until(func() -> bool: return second.built, 30.0) > 0.0, "and goes on when they appear")
	# Removing a site while someone carries its parts.
	store.inv = {"t_plate": 6}
	var third := World.place("t_house", O + Vector2i(12, 0))
	until(func() -> bool: return not crew.astronauts[0].carry.is_empty() or not crew.astronauts[1].carry.is_empty(), 20.0)
	World.mark_remove(third)
	Sim.step(200)
	check(World.stock("t_plate") == 6, "parts for a cancelled site go back, have %d" % World.stock("t_plate"))
	fresh(1)
	var free_one := World.place("t_wall", O + Vector2i(1, 0))
	var alone := until(func() -> bool: return free_one.built, 20.0)
	check(alone > 3.0, "a building without a cost only needs work")


func t_belts_in_one_trip() -> void:
	fresh(1)
	var store := put("t_store", O)
	store.inv = {"t_plate": 20}
	var line: Array = []
	for i in 12:
		line.append(World.place("t_low", O + Vector2i(10 + i, 3), 0))
	var time := until(func() -> bool: return line.all(func(b: Building) -> bool: return b.built), 90.0)
	check(time > 0.0 and time < 60.0, "one astronaut builds 12 belts in few trips, took %.1f" % time)
	check(World.stock("t_plate") == 8, "one plate each")


func t_dismantling() -> void:
	fresh(1)
	var store := put("t_store", O)
	var house := put("t_house", O + Vector2i(4, 0))
	World.mark_remove(house)
	check(until(func() -> bool: return not World.buildings.has(house.id), 20.0) > 1.0, "a marked building is taken down")
	check(int(store.inv.get("t_plate", 0)) == 6, "and its parts come back")
	var floor_piece := put("t_path", O + Vector2i(4, 4))
	var top := put("t_wall", O + Vector2i(4, 4))
	World.mark_remove(floor_piece)
	Sim.step(20)
	check(not floor_piece.remove_marked and heard("Something stands on it.") == 1, "a floor in use is refused with a reason")
	World.mark_remove(floor_piece)
	World.mark_remove(top)
	Sim.step(200)
	check(not World.buildings.has(floor_piece.id) and not World.buildings.has(top.id), "marked together, the top goes first")


func t_hauling() -> void:
	fresh(1)
	var store := put("t_store", O)
	var miner := put("t_miner", O + Vector2i(5, 0))
	miner.outbuf = {"t_ore": 18}
	check(until(func() -> bool: return int(store.inv.get("t_ore", 0)) == 18, 90.0) > 0.0, "outputs are carried to storage, the last two after a while")
	var m := put("t_machine", O + Vector2i(5, 5))
	m.recipe = "t_smelt"
	check(until(func() -> bool: return int(m.inbuf.get("t_ore", 0)) >= 4, 30.0) > 0.0, "inputs are brought from storage")
	Sim.step(300)
	check(int(m.inbuf.get("t_ore", 0)) == 8 and World.stock("t_ore") == 10, "without stripping the storage, machine has %s" % m.inbuf)
	m.inbuf = {}
	store.inv = {}
	miner.outbuf = {"t_ore": 4}
	check(until(func() -> bool: return int(m.inbuf.get("t_ore", 0)) == 4, 30.0) > 0.0, "ore goes straight from the miner to a machine")
	check(World.stock("t_ore") == 0, "not by way of storage")
	m.outbuf = {"t_plate": 4}
	check(until(func() -> bool: return World.stock("t_plate") == 4, 30.0) > 0.0, "machine output goes to storage")
	# Belted ports are left alone.
	var belts := FakeBelts.new()
	var real: Variant = Sim._by_name.get("belts")
	Sim._by_name["belts"] = belts
	miner.outbuf = {"t_ore": 8}
	m.inbuf = {}
	store.inv = {"t_ore": 8}
	Sim.step(300)
	check(int(miner.outbuf["t_ore"]) == 8 and m.inbuf.is_empty(), "nothing is carried where belts are connected")
	if real == null: Sim._by_name.erase("belts")
	else: Sim._by_name["belts"] = real
	belts.free()


class FakeBelts extends Node:
	func port_connected(_b: Building, _i: int) -> bool:
		return true


## With nothing left to drink, bottles are fetched before anything is built.
func t_water_first() -> void:
	fresh(1)
	Defs.add_recipe("t_fill", {"machine": "t_smelter", "in": {"t_ore": 1}, "out": {"drinking_water": 1}, "time": 2.0})
	var store := put("t_store", O)
	store.inv = {"t_plate": 200}
	var still := put("t_machine", O + Vector2i(6, 0))
	still.recipe = "t_fill"
	still.outbuf = {"drinking_water": 2}
	for i in 6:
		World.place("t_house", O + Vector2i(-8 + i * 3, 6))
	var other := put("t_store", O + Vector2i(6, 3))
	check(until(func() -> bool: return World.stock("drinking_water") == 2, 20.0) > 0.0, "water comes before building: %s" % crew.astronauts[0].job_text)
	check(int(other.inv.get("drinking_water", 0)) == 2, "in the nearest store")


func t_needs() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	Sim.step(int(Sim.DAY * 5))
	check(absf(a.water - 0.5) < 0.01, "half the water is gone in half a day, %.3f" % a.water)
	check(absf(a.food - (1.0 - 0.5 / 3.0)) < 0.01, "food lasts three days, %.3f" % a.food)
	check(heard("Water is running low.") == 1 and heard("Food is running low.") == 1, "low stock is announced, at most every two minutes")
	Sim.step(int(Sim.DAY * 3.2))
	check(a.state == "thirsty" and heard("is thirsty") >= 1 and crew.pace(a) < 0.61, "then thirsty and slower")
	Sim.step(int(Sim.DAY * 2))
	check(a.state == "collapsed" and heard("has collapsed.") == 1, "then collapsed after a day")
	World.biome.fill(3)
	fresh(1)
	World.biome.fill(3)
	Sim.step(600)
	check(absf(crew.astronauts[0].water - (1.0 - 0.25 * 1.3)) < 0.01, "thirst comes faster on the frost flats")


func t_canteen() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	var store := put("t_store", O)
	store.inv = {"ration": 3, "drinking_water": 3}
	a.water = 0.3
	check(until(func() -> bool: return a.water > 0.9, 15.0) > 0.0 and int(store.inv["drinking_water"]) == 2, "drinks from storage while there is no canteen")
	a.food = 0.3
	check(until(func() -> bool: return a.food > 0.8, 15.0) > 0.0, "a ration restores part of the food")
	check(absf(a.food - 0.9) < 0.03 and int(store.inv["ration"]) == 2, "six tenths of it, %.2f" % a.food)
	var canteen := put("t_canteen", O + Vector2i(4, 0))
	check(until(func() -> bool: return int(canteen.inv.get("ration", 0)) == 2 and int(canteen.inv.get("drinking_water", 0)) == 2, 40.0) > 0.0, "the canteen is stocked from storage")
	canteen.inv["meal"] = 1
	World.flags["better_meals"] = true
	a.food = 0.1
	check(until(func() -> bool: return a.food > 0.95, 15.0) > 0.0 and not canteen.inv.has("meal"), "eats a meal at the canteen first")
	Sim.step(1)
	check(is_equal_approx(crew.pace(a), 1.2), "a better meal makes them quicker")


func collapse(a: Object) -> void:
	a.water = 0.0
	Sim.step(1)
	check(a.state == "collapsed", "test setup: collapsed")


func t_rescue() -> void:
	fresh(2)
	var store := put("t_store", O)
	store.inv = {"ration": 2, "drinking_water": 2}
	var a: Object = crew.astronauts[0]
	var b: Object = crew.astronauts[1]
	collapse(a)
	var where: Vector2 = a.pos
	check(until(func() -> bool: return a.state != "collapsed", 30.0) > 0.0, "a collapsed astronaut is helped")
	check(a.pos == where and a.water >= 0.29 and b.state == "fine", "and gets up where they fell")
	Sim.step(10)
	check(a.state == "fine", "fine again")


func t_medbay() -> void:
	fresh(2)
	var a: Object = crew.astronauts[0]
	put("t_medbay", O + Vector2i(6, 0))
	collapse(a)
	Sim.step(100)
	check(a.state == "collapsed", "nothing to help with before rescue is unlocked")
	World.flags["rescue"] = true
	check(until(func() -> bool: return a.carried_by != null, 30.0) >= 0.0, "picked up")
	check(until(func() -> bool: return a.state == "fine", 30.0) > 0.0, "and carried to the medical bay")
	check(a.water > 0.98 and a.food > 0.98 and (a.pos - Vector2(O + Vector2i(6, 0))).length() < 3.0, "where they recover fully")


func t_death() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	var gone: Array = []
	var note := func(x: Object) -> void: gone.append(x)
	crew.astronaut_died.connect(note)
	collapse(a)
	Sim.step(1780)
	check(a.alive, "alive for three minutes")
	Sim.step(40)
	check(not a.alive and a.state == "dead" and gone == [a], "then dead")
	check(crew.graves.size() == 1 and crew.graves[0] == {"cell": a.cell(), "name": a.name} and heard("T0 has died.") == 1, "with a grave")
	check(crew.living() == 0 and crew.astronaut_near(a.pos, 5.0) == null, "the dead no longer count")
	crew.astronaut_died.disconnect(note)


func t_arrivals() -> void:
	fresh(2)
	var hub := put("t_hub", O)
	var cost: Dictionary = crew.arrival_cost()
	check(cost == {"meal": 2, "drinking_water": 2}, "arrival cost")
	hub.inv = {"meal": 30, "ration": 1, "drinking_water": 30}
	check(crew.arrival_cost() == {"meal": 1, "ration": 1, "drinking_water": 2}, "any food will do for an arrival")
	hub.inv.erase("ration")
	Sim.step(1300)
	keep_fed()
	check(crew.living() == 2, "nobody comes without a bed")
	put("t_house", O + Vector2i(5, 5))
	put("t_pad", O + Vector2i(-6, 6))
	var came: Array = []
	var note := func(x: Object) -> void: came.append(x)
	crew.astronaut_arrived.connect(note)
	var food := World.stock("meal")
	Sim.step(301)
	check(crew.living() == 3 and came.size() == 1 and heard("has joined the crew.") == 1, "a free bed and supplies bring someone")
	if came.size() == 1:
		check(World.stock("meal") <= food - 2, "for a price")
	keep_fed()
	Sim.step(700)
	check(crew.living() == 3, "not two within 90 seconds")
	Sim.step(301)
	check(crew.living() == 4, "then the next")
	hub.inv = {"meal": 9, "drinking_water": 100}
	Sim.step(1500)
	keep_fed()
	check(crew.living() == 4, "not enough food for one more")
	# Rations alone will do, and so will what stands in a canteen.
	put("t_house", O + Vector2i(9, 5))
	hub.inv = {"drinking_water": 30}
	var canteen := put("t_canteen", O + Vector2i(5, 0))
	canteen.inv = {"ration": 20}
	Sim.step(301)
	check(crew.living() == 5, "a new astronaut comes for rations alone")
	crew.astronaut_arrived.disconnect(note)


func t_relief() -> void:
	fresh(1)
	put("t_hub", O)
	var a: Object = crew.astronauts[0]
	collapse(a)
	a.countdown = 0.05
	Sim.step(1)
	check(crew.living() == 0, "test setup: nobody left")
	Sim.step(1190)
	check(crew.living() == 0, "help takes a while")
	Sim.step(20)
	check(crew.living() == 1 and heard("A relief ship has landed.") == 1, "a relief ship brings one astronaut")
	check(World.stock("ration") == 6 and World.stock("drinking_water") == 6, "and supplies")


func t_sleep() -> void:
	fresh(3)
	put("t_hub", O)
	Sim.step(1)
	check(crew.astronauts[1].has_bed and not crew.astronauts[2].has_bed, "the hub has two beds")
	check(crew.work_speed(crew.astronauts[2]) < 0.86, "no bed, slower work")
	var a: Object = crew.astronauts[0]
	a.awake = Sim.DAY
	check(until(func() -> bool: return a.job.get("kind", "") == "sleep" and a.busy > 0.0, 15.0) >= 0.0, "goes to rest once a day")
	var time := until(func() -> bool: return a.job.is_empty(), 30.0)
	check(time > 18.0 and time < 21.0 and a.awake < 1.0, "for about 20 seconds")


func t_orders() -> void:
	fresh(1)
	var store := put("t_store", O)
	store.inv = {"t_plate": 6}
	var a: Object = crew.astronauts[0]
	crew.send_to(a, O + Vector2i(30, 10))
	Sim.step(1)
	var house := World.place("t_house", O + Vector2i(4, 0))
	check(until(func() -> bool: return a.pos == Vector2(O + Vector2i(30, 10)), 30.0) > 0.0, "the order comes before work")
	Sim.step(100)
	check(a.pos == Vector2(O + Vector2i(30, 10)), "they stay a while")
	check(until(func() -> bool: return house.built, 80.0) > 0.0, "and then return to work")
	# A place that cannot be reached: go as near as possible.
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		put("t_wall", O + Vector2i(0, 20) + d)
	crew.send_to(a, O + Vector2i(0, 20))
	Sim.step(300)
	check((a.pos - Vector2(O + Vector2i(0, 20))).length() < 3.0 and a.job_text == "Waiting here", "goes as near as possible")


func t_saving() -> void:
	fresh(3)
	var store := put("t_store", O)
	store.inv = {"t_plate": 12, "drinking_water": 4, "ration": 4}
	var house := World.place("t_house", O + Vector2i(7, 0))
	var a: Object = crew.astronauts[0]
	var b: Object = crew.astronauts[1]
	a.food = 0.5
	crew.graves.append({"cell": O + Vector2i(3, 9), "name": "Gone"})
	Sim.step(15)
	collapse(b)
	Sim.step(5)
	var carried: int = a.carried_count() + b.carried_count() + crew.astronauts[2].carried_count()
	var d: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	check(World.load_dict(d), "save loads")
	check(crew.astronauts.size() == 3 and crew.astronauts[0] != a, "everyone is there")
	var a2: Object = crew.astronauts[0]
	var b2: Object = crew.astronauts[1]
	check(a2.name == a.name and (a2.pos - a.pos).length() <= 1.0 and is_equal_approx(a2.food, a.food), "with the same name, place and needs")
	check(b2.state == "collapsed" and is_equal_approx(b2.countdown, b.countdown), "a countdown goes on")
	check(crew.graves == [{"cell": O + Vector2i(3, 9), "name": "Gone"}], "graves are kept")
	var now := 0
	for x in crew.astronauts:
		now += x.carried_count()
	check(now == carried, "nothing carried is lost")
	house = World.object_at(O + Vector2i(7, 0))
	check(until(func() -> bool: return house.built and b2.state == "fine", 60.0) > 0.0, "and work goes on after loading")
	Sim.step(100)
	check(World.stock("t_plate") == 6, "with all parts accounted for, have %d" % World.stock("t_plate"))
