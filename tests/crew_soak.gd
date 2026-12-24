extends RefCounted
## A crew left alone while random things are placed, removed, saved and loaded around it:
## no parts may appear or vanish, nobody may come to rest where they cannot stand, and work gets done.

const O := Vector2i(150, 150)
var fails: int = 0


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		if fails < 10:
			printerr("  FAIL: ", what)


func plates(crew: Node) -> int:
	var n := 0
	for id in World.buildings:
		var b: Building = World.buildings[id]
		for buf in [b.inv, b.inbuf, b.outbuf, b.delivered]:
			n += int(buf.get("t_plate", 0))
		if b.built:
			n += int(b.def["cost"].get("t_plate", 0))
	for a in crew.astronauts:
		n += int(a.carry.get("t_plate", 0))
	return n


func run(_main: Node) -> bool:
	var crew := Sim.sys("crew")
	var systems: Array = Sim.systems
	Sim.systems = systems.filter(func(s: Dictionary) -> bool: return s["name"] == "crew")
	Sim.running = false
	for id in ["ration", "meal", "drinking_water"]:
		if not Defs.items.has(id):
			Defs.add_item(id, {"shape": "food"})
	Defs.add_item("t_plate", {"shape": "plate"})
	Defs.add_building("t_store", {"class": "storage", "capacity": 100000})
	Defs.add_building("t_low", {"class": "belt", "height": "low", "cost": {"t_plate": 1}, "build_time": 0.6})
	Defs.add_building("t_wall", {"class": "deco", "cost": {"t_plate": 2}, "build_time": 1.0})
	Defs.add_building("t_big", {"class": "deco", "size": Vector2i(3, 2), "cost": {"t_plate": 9}})
	Defs.add_building("t_floor", {"class": "foundation", "height": "floor", "cost": {"t_plate": 1}, "build_time": 0.6})
	Defs.add_building("t_miner", {"class": "miner", "cost": {"t_plate": 3}})
	var kinds := ["t_low", "t_low", "t_low", "t_wall", "t_big", "t_floor", "t_miner"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	World.reset(3)
	World.seen.fill(1)
	var store := World.place("t_store", O, 0, 0, true)
	store.inv = {"t_plate": 3000, "ration": 500, "drinking_water": 500}
	for i in 8:
		crew.spawn(O + Vector2i(i - 4, 2))
	var total := plates(crew)
	var built := {}
	var slowest := 0
	for round_no in 150:
		for i in 4:
			World.place(kinds[rng.randi() % kinds.size()], O + Vector2i(rng.randi_range(-14, 14), rng.randi_range(-14, 14)), rng.randi() % 4)
		if round_no % 3 == 0:
			var ids: Array = World.buildings.keys()
			var b: Building = World.buildings[ids[rng.randi() % ids.size()]]
			if b.cls() != "storage":
				World.mark_remove(b)
		if round_no % 40 == 39:
			World.load_dict(JSON.parse_string(JSON.stringify(World.save_dict())))
		if round_no % 10 == 0:
			crew.send_to(crew.astronauts[rng.randi() % 8], O + Vector2i(rng.randi_range(-14, 14), rng.randi_range(-14, 14)))
		for i in 40:
			var began := Time.get_ticks_usec()
			Sim.step(1)
			slowest = maxi(slowest, Time.get_ticks_usec() - began)
			for a in crew.astronauts:
				if not a.moving():
					check(World.walk(a.cell(), a.level) <= World.Walk.SLOW, "%s rests on a cell that cannot be stood on" % a.name)
		check(plates(crew) == total, "plates are neither made nor lost: %d of %d" % [plates(crew), total])
		for id in World.buildings:
			if World.buildings[id].built:
				built[id] = true
	Sim.step(900)
	var waiting := 0
	for id in World.buildings:
		if not World.buildings[id].built:
			waiting += 1
	check(crew.living() == 8, "everyone is alive")
	check(built.size() > 250 and waiting < 25, "nearly everything was built: %d done, %d left" % [built.size(), waiting])
	print("  %d built, %d left, slowest tick %.1f ms" % [built.size(), waiting, slowest / 1000.0])
	Sim.systems = systems
	return fails == 0
