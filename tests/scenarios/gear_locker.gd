extends "res://tests/scenarios/roles_common.gd"
## The card of the gear locker, with gear in it and some still missing. --far: a machine that is out of reach instead.


func setup(main: Node) -> void:
	var crew := roles(main, 6, false)
	var b := World.place("locker", World.start_cell + Vector2i(3, -3), 0, 0, true)
	for a in crew.astronauts:
		a.gear = {"tool": "tool_belt"}
	for id in ["carry_frame", "tool_belt", "trail_boots", "medic_kit"]:
		World.insert(b, id, 2)
	Sim.running = false
	if main.args.has("far"):
		World.unlocked_buildings["belt"] = true
		for i in 40:
			var c := World.start_cell + Vector2i(11 + i % 8, 8 + i / 8)
			if World.can_place("constructor", c)["ok"]:
				b = World.place("constructor", c, 0, 0, true)
				break
		b.recipe = "iron_plate"
		World.insert(World.place("crate", World.start_cell + Vector2i(-8, -6), 0, 0, true), "iron_ingot", 40)
	main.hud.alerts.clear()
	main.hud.select_building(b)
