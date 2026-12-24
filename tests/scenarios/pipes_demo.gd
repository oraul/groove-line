extends "res://tests/scenarios/belts_demo.gd"
## Pipes on foundations, passing below a belt bridge, with crossings, ends, valves and a big tank.
## Takes the same extra arguments as belts_demo.


func setup(main: Node) -> void:
	for id in World.buildings.keys():
		World.remove(World.buildings[id], false)
	World.seen.fill(1)
	World.terrain.fill(World.T.GROUND)
	World.deposits.clear()
	World.decor.clear()
	register()
	Defs.add_building("t_big_tank", {"class": "tank", "size": Vector2i(2, 2), "capacity": 400,
		"ports": [{"io": "in", "kind": "pipe", "cell": Vector2i(0, 0), "dir": 2}]})
	o = World.start_cell
	for x in range(-3, 2):
		for y in range(-1, 4):
			put("t_floor", x, y)
	put("t_well", -4, 0).outbuf["water"] = 100000
	line(-3, 0, 0, 3, "t_pipe")
	put("t_belt_bridge", 0, 0, 1)
	line(1, 0, 0, 3, "t_pipe")
	put("t_big_tank", 4, 0)
	source(0, -3, 1, "iron_ore")
	line(0, -2, 1, 2)
	line(0, 1, 1, 2)
	put("t_box", 0, 3, 1)
	line(2, 1, 1, 3, "t_pipe")
	line(1, 3, 0, 1, "t_pipe")
	line(3, 3, 0, 1, "t_pipe")
	put("t_valve", 2, 4)
	line(2, 5, 1, 2, "t_pipe")
	var shut := put("t_valve", -2, 1)
	shut.data["open"] = false
	line(-2, 2, 1, 2, "t_pipe")
	for x in 3:
		put("t_pipe", 4 + x, 4, 0, 0, false)
	put("t_valve", 7, 4, 0, 0, false)
	Sim.step(300)
	main.view.set_zoom(float(main.args.get("zoom", "0.8")))
	main.view.turn(int(main.args.get("turn", "0")))
	main.view.set_focus(Vector2(o) + Vector2(1, 2))
