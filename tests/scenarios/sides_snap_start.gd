extends "res://tests/scenarios/sides_common.gd"
## The start of a pipe has snapped to a pump and the end is still to be chosen.


func setup(main: Node) -> void:
	plain(main)
	put("water_pump", -2, 0)
	put("still", 2, 2)
	main.hud.start_tool("pipe")
	main.hud.tool_tap(O + Vector2i(-2, 0))
