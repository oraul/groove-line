extends "res://tests/scenarios/fix_common.gd"
## The card of a station: the button for a new train says its whole price.


func setup(main: Node) -> void:
	ground(main)
	var a := put("station", -3, 0)
	for x in range(-3, 6):
		put("track", x, a.size().y)
	main.hud.select_building(a)
