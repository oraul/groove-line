extends "res://tests/scenarios/ui_common.gd"
## Placing a piece on top of another.


func setup(main: Node) -> void:
	base(main)
	main.hud.start_tool(first_of(["machine"], true))
	main.hud.tool_move(Vector2(O) + Vector2(4, 0))
