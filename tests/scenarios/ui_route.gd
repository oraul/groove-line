extends "res://tests/scenarios/ui_common.gd"
## A belt route before confirming.


func setup(main: Node) -> void:
	base(main)
	main.hud.start_tool(first_of(["belt"]))
	main.hud.tool_tap(O + Vector2i(-2, 6))
	main.hud.tool_tap(O + Vector2i(3, 3))
