extends "res://tests/scenarios/ui_common.gd"
## A machine card with its recipe chooser.


func setup(main: Node) -> void:
	base(main)
	var b := World.object_at(O + Vector2i(4, 0))
	b.inbuf = {"iron_ore": 5}
	b.outbuf = {"iron_ingot": 2}
	main.hud.select_building(b)
