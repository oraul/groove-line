extends RefCounted
## Every kind of belt piece with items on it, and a few pipes. Extra arguments: --turn=1..3 turns the
## view, --zoom=1.5 sets the scale, --look=x,y moves the camera by cells.

var o: Vector2i


func put(id: String, x: int, y: int, facing: int = 0, level: int = 0, built: bool = true) -> Building:
	var b := World.place(id, o + Vector2i(x, y), facing, level, built)
	if b == null:
		printerr("Could not place %s at %d,%d: %s" % [id, x, y, World.can_place(id, o + Vector2i(x, y), facing, level)["reason"]])
	return b


func line(x: int, y: int, facing: int, n: int, id: String = "t_belt", level: int = 0) -> void:
	for i in n:
		put(id, x + Iso.DIRS[facing].x * i, y + Iso.DIRS[facing].y * i, facing, level)


func source(x: int, y: int, facing: int, item: String) -> void:
	put("t_src", x, y, facing).outbuf[item] = 100000


static func register() -> void:
	Defs.add_building("t_src", {"class": "t_none", "sprite": "machine_barrel", "ports": [{"io": "out", "kind": "belt", "cell": Vector2i.ZERO, "dir": 0}]})
	Defs.add_building("t_box", {"class": "storage", "sprite": "machine_generator", "capacity": 100000, "ports": [{"io": "in", "kind": "belt", "cell": Vector2i.ZERO, "dir": 2}]})
	Defs.add_building("t_full", {"class": "storage", "sprite": "machine_generator", "capacity": 0, "ports": [{"io": "in", "kind": "belt", "cell": Vector2i.ZERO, "dir": 2}]})
	Defs.add_building("t_deck", {"class": "platform", "height": "floor", "sprite": "platform_center", "params": {"level": 1}})
	Defs.add_building("t_floor", {"class": "foundation", "height": "floor", "sprite": "platform_center"})
	for c in ["belt", "splitter", "merger", "smart_splitter", "belt_bridge", "belt_lift"]:
		Defs.add_building("t_" + c, {"class": c, "height": "low", "params": {"speed": 1.0}})
	Defs.add_building("t_fast", {"class": "belt", "height": "low", "params": {"speed": 2.0}, "tint": Color("e0905a")})
	Defs.add_building("t_under", {"class": "underground", "height": "low", "params": {"speed": 1.0, "range": 5}})
	Defs.add_building("t_pipe", {"class": "pipe", "height": "low"})
	Defs.add_building("t_valve", {"class": "valve", "height": "low"})
	Defs.add_building("t_tank", {"class": "tank", "capacity": 200})
	Defs.add_building("t_well", {"class": "t_none", "sprite": "machine_barrelLarge", "ports": [{"io": "out", "kind": "pipe", "cell": Vector2i.ZERO, "dir": 0}]})


func setup(main: Node) -> void:
	for id in World.buildings.keys():
		World.remove(World.buildings[id], false)
	World.seen.fill(1)
	World.terrain.fill(World.T.GROUND)
	World.deposits.clear()
	World.decor.clear()
	register()
	o = World.start_cell
	# Splitter fed by one line, its outputs joined again by a merger.
	source(-6, 0, 0, "iron_ore")
	line(-5, 0, 0, 2)
	put("t_splitter", -3, 0)
	line(-2, 0, 0, 3)
	put("t_belt", -3, -1, 3)
	line(-3, -2, 0, 4)
	line(1, -2, 1, 2)
	line(-3, 1, 1, 1)
	line(-3, 2, 0, 4)
	line(1, 2, 3, 2)
	put("t_merger", 1, 0)
	line(2, 0, 0, 1)
	put("t_smart_splitter", 3, 0)
	line(4, 0, 0, 2)
	put("t_box", 6, 0)
	var smart := World.object_at(o + Vector2i(3, 0))
	smart.data["left"] = "none"
	smart.data["right"] = "copper_ore"
	put("t_belt", 3, 1, 1)
	put("t_full", 3, 2, 1)
	# A bridge over another belt, then an underground pair.
	source(-6, 5, 0, "copper_ingot")
	line(-5, 5, 0, 2)
	put("t_belt_bridge", -3, 5)
	line(-2, 5, 0, 1)
	put("t_under", -1, 5)
	put("t_under", 2, 5)
	line(3, 5, 0, 1)
	put("t_box", 4, 5)
	source(-3, 3, 1, "iron_plate")
	put("t_belt", -3, 4, 1)
	line(-3, 6, 1, 2)
	put("t_full", -3, 8, 1)
	line(0, 4, 1, 3, "t_fast")
	line(0, 7, 0, 3, "t_fast")
	put("t_box", 3, 7)
	source(0, 3, 1, "iron_rod")
	# A side belt joining a straight one.
	source(-6, 9, 0, "limestone")
	line(-5, 9, 0, 6)
	source(-3, 11, 3, "copper_ore")
	put("t_belt", -3, 10, 3)
	put("t_box", 1, 9)
	# Up and over.
	for x in range(-4, 0):
		put("t_deck", x, -5, 0, 1)
	source(-6, -5, 0, "iron_ingot")
	put("t_belt", -5, -5)
	put("t_belt_lift", -4, -5)
	line(-3, -5, 0, 2, "t_belt", 1)
	put("t_belt_lift", -1, -5)
	line(0, -5, 0, 2)
	put("t_box", 2, -5)
	# Pipes.
	put("t_well", 6, 3).outbuf["water"] = 100000
	line(7, 3, 0, 2, "t_pipe")
	line(9, 3, 3, 3, "t_pipe")
	put("t_pipe", 8, 2)
	put("t_valve", 8, 4)
	put("t_pipe", 8, 5)
	put("t_tank", 8, 6)
	put("t_tank", 9, 0)
	var shut := put("t_valve", 10, 2)
	shut.data["open"] = false
	line(11, 2, 0, 1, "t_pipe")
	# Not built yet.
	for i in 4:
		put("t_belt", 5 + i, 8, 0, 0, false)
	put("t_splitter", 9, 8, 0, 0, false)
	put("t_pipe", 6, 9, 0, 0, false)
	put("t_pipe", 7, 9, 0, 0, false)
	Sim.step(int(main.args.get("steps", "200")))
	main.view.set_zoom(float(main.args.get("zoom", "0.62")))
	main.view.turn(int(main.args.get("turn", "0")))
	var look := Vector2.ZERO
	if main.args.has("look"):
		var p: PackedStringArray = main.args["look"].split(",")
		look = Vector2(float(p[0]), float(p[1]))
	main.view.set_focus(Vector2(o) + Vector2(0, 2) + look)
