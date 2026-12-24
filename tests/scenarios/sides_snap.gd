extends "res://tests/scenarios/sides_common.gd"
## A belt drawn from near a crate back to a smelter: both ends snap and it runs the right way round.


func setup(main: Node) -> void:
	plain(main)
	put("smelter", -3, 0).recipe = "iron_ingot"
	put("crate", 3, 2)
	main.hud.start_tool("belt")
	main.hud.tool_tap(O + Vector2i(1, 2))
	main.hud.tool.drag(Vector2(O) + Vector2(-2, 1), true)
	main.hud.refresh()
