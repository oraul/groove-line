extends RefCounted
## The elevator with the second cabin of its first shipment and a small request from orbit. --sheet=1 opens the
## goals sheet; without it the small cabin is on its way.


func setup(main: Node) -> void:
	var p := Sim.sys("progress")
	var o := World.start_cell + Vector2i(1, 5)
	World.reveal(o, 30)
	for c in Iso.cells(o, Vector2i(3, 3), 0):
		World.deposits.erase(c)
		World.decor.erase(c)
		World.terrain[World.idx(c)] = World.T.GROUND
	for id in Defs.milestone_order:
		if Defs.milestones[id]["tier"] < 2:
			World.milestones_done[id] = true
	var b := World.place("elevator", o, 0, 0, true)
	p.stage = "ship"
	p.cabin = 1
	preload("res://tests/play/depot.gd").put()
	World.stock_add("bell", 40)
	Sim.step(20)
	if main.hud != null:
		main.hud.visible = true
		main.hud.close_dialog()
	if main.args.has("sheet"):
		main.hud.open_sheet("goals")
		main.hud.sheet.show_elevator(true)
		return
	main.view.set_focus(b.centre() - Vector2(3, 3))
	main.view.set_zoom(0.9)
	for i in 12:
		await main.get_tree().process_frame
	World.insert(b, "bell", 20)
	Sim.step(2)
