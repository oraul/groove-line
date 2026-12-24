extends "res://tests/scenarios/ui_common.gd"
## Placing a large piece without a picture, turned.


func setup(main: Node) -> void:
	base(main)
	Defs.add_building("t_big", {"name": "Big works", "size": Vector2i(3, 2), "class": "machine", "cost": {"iron_plate": 40},
		"ports": [{"io": "in", "kind": "belt", "cell": Vector2i(0, 0), "dir": 2}, {"io": "in", "kind": "pipe", "cell": Vector2i(0, 1), "dir": 2}, {"io": "out", "kind": "belt", "cell": Vector2i(2, 0), "dir": 0}]})
	main.hud.start_tool("t_big")
	main.hud.tool_move(Vector2(O) + Vector2(0, 5))
	main.hud.tool_rotate()
