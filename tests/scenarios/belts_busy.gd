extends "res://tests/scenarios/belts_demo.gd"
## About 2000 loaded belts on foundations, seen from far away. Prints what drawing them costs.


func setup(main: Node) -> void:
	for id in World.buildings.keys():
		World.remove(World.buildings[id], false)
	World.seen.fill(1)
	World.terrain.fill(World.T.GROUND)
	World.deposits.clear()
	World.decor.clear()
	register()
	o = World.start_cell - Vector2i(25, 20)
	var kinds := ["iron_ore", "copper_ingot", "iron_plate", "limestone"]
	for y in 40:
		for x in range(20, 30):
			put("t_floor", x, y)
		source(-1, y, 0, kinds[y % 4])
		line(0, y, 0, 25)
		put("t_belt_bridge" if y % 4 == 1 else "t_splitter" if y % 4 == 3 else "t_belt", 25, y)
		line(26, y, 0, 24)
		put("t_box", 50, y)
	Sim.step(500)
	main.view.set_zoom(float(main.args.get("zoom", "0.28")))
	main.view.turn(int(main.args.get("turn", "0")))
	await main.get_tree().create_timer(1.0).timeout
	var belts := Sim.sys("belts")
	for sys in ["belts", "pipes"]:
		var fresh := 0
		var kept := 0
		var out: Array = []
		for i in 20:
			belts._redraw()
			var t0 := Time.get_ticks_usec()
			Sim.sys(sys).collect_draw(main.view, [])
			fresh += Time.get_ticks_usec() - t0
			out = []
			t0 = Time.get_ticks_usec()
			Sim.sys(sys).collect_draw(main.view, out)
			kept += Time.get_ticks_usec() - t0
		print("%s: collect_draw %d us after a change, %d us after that, %d drawables" % [sys, fresh / 20, kept / 20, out.size()])
	print("draw calls %d" % RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
