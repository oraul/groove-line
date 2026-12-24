extends "res://tests/scenarios/fix_common.gd"
## Machines with open sides, to read the marks at night; --tool: with a tool in hand.


func setup(main: Node) -> void:
	ground(main, 0.9)
	line(false)
	put("constructor", -3, -4, 1)
	put("smelter", 1, -4, 2)
	put("still", 4, -4, 0)
	put("water_pump", 3, 4, 3)
	if main.args.has("tool"):
		main.hud.start_tool("smelter")
		main.hud.tool_move(Vector2(O) + Vector2(-1, 4))
	night(main)
