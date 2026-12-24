extends "res://tests/scenarios/ui_common.gd"
## A floor area before confirming.


func setup(main: Node) -> void:
	base(main)
	main.hud.start_tool(first_of(["foundation"]))
	main.hud.tool_tap(O + Vector2i(0, 3))
	main.hud.tool_tap(O + Vector2i(5, 7))
