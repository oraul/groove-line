extends "res://tests/scenarios/sides_common.gd"
## Placing an assembler, turned once, among built machines.


func setup(main: Node) -> void:
	plain(main)
	put("smelter", -3, 0)
	main.hud.start_tool("assembler")
	main.hud.tool_rotate()
	main.hud.tool_move(Vector2(O) + Vector2(1, 1))
