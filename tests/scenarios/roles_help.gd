extends "res://tests/scenarios/roles_common.gd"
## How to play at the lines about roles and gear.


func setup(main: Node) -> void:
	roles(main)
	main.hud.show_menu()
	main.hud.show_help()
	for i in 60:
		await main.get_tree().process_frame
		for s in main.hud.find_children("*", "ScrollContainer", true, false):
			if s.is_visible_in_tree():
				s.scroll_vertical = int(main.args.get("at", 700))
