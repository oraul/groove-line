extends RefCounted
## Rules that several systems share: refunds, outputs by kind, tanks, the list of storages, rocks after
## loading, scanning by milestone, crew at a track, and a biome shown when its milestone is bought.

const O := Vector2i(150, 150)
var fails: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("  FAIL: ", what)


class Trains extends Node:
	var near := true
	func train_near(_cell: Vector2i, _ahead: int) -> bool:
		return near


func run(main: Node) -> bool:
	Defs.add_item("t_a", {"name": "Part"})
	Defs.add_item("t_f", {"name": "Fluid", "fluid": true})
	Defs.add_recipe("t_split", {"machine": "t_works", "in": {"t_a": 2}, "out": {"t_f": 1, "t_a": 1}, "time": 1000.0})
	Defs.add_building("t_box", {"class": "storage", "capacity": 10})
	Defs.add_building("t_works", {"class": "machine", "machine": "t_works", "cost": {"t_a": 3}, "capacity": 8})
	Defs.add_building("t_tank", {"class": "tank", "capacity": 50})
	Defs.add_building("t_track", {"class": "track", "height": "low"})
	World.seen.fill(1)
	var hub: Building = World.of_class("hub")[0]
	World.unlocked_recipes["t_split"] = true

	# Refunds: what fits nowhere lies on the ground, with what the machine had already taken in.
	hub.inv = {"t_a": 120}
	var works := World.place("t_works", O + Vector2i(8, 8), 0, 0, true)
	works.recipe = "t_split"
	works.inbuf = {"t_a": 4}
	Sim.step(5)
	check(int(works.inbuf.get("t_a", 0)) == 2, "the machine started: %s" % works.inbuf)
	World.remove(works, true)
	check(World.stock("t_a") == 120 + 3 + 4, "cost, buffer and running recipe come back, stock %d" % World.stock("t_a"))
	check(int(hub.inv["t_a"]) == 120 and World.of_class("pile").size() == 1, "beside the machine, not in the hub")

	# Outputs by kind.
	var two := World.place("t_works", O + Vector2i(8, 8), 0, 0, true)
	two.outbuf = {"t_f": 2, "t_a": 1}
	check(World.output_item(two, "belt") == "t_a" and World.output_item(two, "pipe") == "t_f", "a fluid does not hide a solid")

	# Tanks hold one fluid.
	var tank := World.place("t_tank", O + Vector2i(10, 8), 0, 0, true)
	check(World.accepts(tank, "t_f") and not World.accepts(tank, "t_a"), "a tank takes a fluid only")
	check(World.insert(tank, "t_f", 80) == 50 and not World.accepts(tank, "t_f") and World.output_item(tank, "pipe") == "t_f", "and is full at its capacity")

	# Storage list follows building and removing.
	var box := World.place("t_box", O + Vector2i(12, 8), 0, 0, true)
	box.inv = {"t_a": 5}
	var had := World.stock("t_a")
	World.remove(box, false)
	check(World.stock("t_a") == had - 5, "a removed storage no longer counts")

	# Scanning needs the milestone of the item.
	World.flags["scanner"] = true
	World.milestones_done.erase("2.2")
	check(not Sim.sys("explore").scannable().has("crude_oil"), "oil is not known at the start")

	_half_a_belt()
	_rocks(main)
	_way()
	_track()
	return fails == 0


func _rocks(main: Node) -> void:
	var pit := Vector2i(-1, -1)
	for y in range(20, World.H - 20):
		for x in range(20, World.W - 20):
			var c := Vector2i(x, y)
			if pit.x < 0 and World.terrain_at(c) == World.T.PIT and World.decor.has(c):
				pit = c
	if pit.x < 0:
		return
	World.place("foundation", pit, 0, 0, true)
	check(not World.decor.has(pit), "a foundation hides the crater")
	var decor := World.decor.duplicate(true)
	var text := JSON.stringify(World.save_dict())
	check(text.length() < 200000, "a save of an empty colony stays small, %d" % text.length())
	main.new_game(5)
	check(World.load_dict(JSON.parse_string(text)), "loads")
	check(World.decor.size() == decor.size() and not World.decor.has(pit), "rocks are back after loading, without the crater, %d of %d" % [World.decor.size(), decor.size()])
	var same := true
	for c in decor:
		same = same and World.decor.get(c, {}).get("sprite", "") == decor[c]["sprite"]
	check(same, "and they look the same")


## A line still being built must not stop the crew from carrying: the missing belts may need those goods.
func _half_a_belt() -> void:
	Defs.add_building("t_maker", {"class": "machine", "machine": "t_works", "capacity": 8,
		"ports": [{"io": "out", "kind": "belt", "cell": Vector2i(0, 0), "dir": 0}]})
	Defs.add_building("t_sink", {"class": "storage", "capacity": 10, "ports": [{"io": "in", "kind": "belt", "cell": Vector2i(0, 0), "dir": 2}]})
	Defs.add_building("t_belt", {"class": "belt", "height": "low", "cost": {"t_none": 1}, "params": {"speed": 1.0}})
	var at := O + Vector2i(-12, 9)
	var maker := World.place("t_maker", at, 0, 0, true)
	World.place("t_sink", at + Vector2i(3, 0), 0, 0, true)
	World.place("t_belt", at + Vector2i(1, 0), 0, 0, true)
	var gap := World.place("t_belt", at + Vector2i(2, 0))
	var belts := Sim.sys("belts")
	check(maker != null and gap != null and not belts.port_connected(maker, 0), "a line with a blueprint in it does not count as connected")
	World.finish(gap)
	check(belts.port_connected(maker, 0), "the finished line does")


func _way() -> void:
	var explore := Sim.sys("explore")
	World.milestones_done["3.3"] = true
	World.flags["map_tar"] = true
	explore.show_way(2)
	check(explore.pings.size() == 1 and explore.pings[0]["item"] == "crude_oil", "the tar basin is pointed out: %s" % [explore.pings])
	if explore.pings.size() == 1:
		var c: Vector2i = explore.pings[0]["cell"]
		check(World.is_seen(c) and World.deposits[c]["found"], "its oil is lit and found")


func _track() -> void:
	var crew := Sim.sys("crew")
	var real: Object = Sim.sys("trains")
	var fake := Trains.new()
	Sim._by_name["trains"] = fake
	var a: Object = crew.astronauts[0]
	var from := Vector2i(a.pos.round())
	var row: Array = []
	for i in range(-6, 7):
		var c := from + Vector2i(4, i)
		if World.can_place("t_track", c)["ok"]:
			row.append(World.place("t_track", c, 1, 0, true))
	check(row.size() > 8, "a track lies across the way")
	crew.send_to(a, from + Vector2i(7, 0))
	Sim.step(40)
	check(a.pos.x < from.x + 3.6, "waits for the train, at %s from %s" % [a.pos, from])
	fake.near = false
	Sim.step(60)
	check(a.pos.x > from.x + 5.5, "then crosses, at %s" % a.pos)
	if real != null:
		Sim._by_name["trains"] = real
	else:
		Sim._by_name.erase("trains")
	fake.free()
