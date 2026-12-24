extends "res://tests/scenarios/ui_common.gd"
## The remove tool with an area chosen.


func setup(main: Node) -> void:
	base(main)
	main.hud.start_remove(true)
	main.hud.tool_tap(O + Vector2i(2, -1))
	main.hud.tool_tap(O + Vector2i(5, 4))
