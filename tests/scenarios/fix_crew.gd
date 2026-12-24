extends "res://tests/scenarios/coach_common.gd"
## The crew sheet with people first; --water: scrolled to the way of the water.


func setup(main: Node) -> void:
	reach("0.6")
	read_all(Sim.sys("coach"))
	var crew := Sim.sys("crew")
	for i in 5:
		crew.spawn(World.start_cell + Vector2i(i - 2, 4))
	await frames(main)
	main.hud.open_sheet("crew")
	if main.args.has("water"):
		main.hud.sheet.show_supplies(true)
