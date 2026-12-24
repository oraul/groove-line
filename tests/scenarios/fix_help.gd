extends "res://tests/scenarios/fix_common.gd"
## How to play, scrolled to the signs.


func setup(main: Node) -> void:
	main.hud.show_menu()
	main.hud.dialog.help()
	await settle(main)
	for c in main.hud.dialog.find_children("*", "ScrollContainer", true, false):
		c.scroll_vertical = 100000
