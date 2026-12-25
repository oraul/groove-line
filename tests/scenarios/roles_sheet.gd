extends "res://tests/scenarios/roles_common.gd"
## The crew list with roles. --none: nobody has one yet.


func setup(main: Node) -> void:
	var crew := roles(main, 7)
	if main.args.has("none"):
		for a in crew.astronauts:
			a.role = "any"
	crew.astronauts[1].skills["hauling"] = 8.3
	crew.roles.tick()
	main.hud.open_sheet("crew")
	for i in 60:
		await main.get_tree().process_frame
		for s in main.hud.find_children("*", "ScrollContainer", true, false):
			if s.is_visible_in_tree() and main.args.has("low"):
				s.scroll_vertical = int(main.args["low"]) if String(main.args["low"]).is_valid_int() else 5000
