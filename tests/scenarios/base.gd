extends RefCounted
func setup(main: Node) -> void:
	var o := World.start_cell
	World.reveal(o, 9)
	World.place("smelter", o + Vector2i(3, 0), 0, 0, true)
	World.place("smelter", o + Vector2i(3, 2), 1)
	World.place("crate", o + Vector2i(-2, 2), 0, 0, true)
	for i in 4:
		World.place("foundation", o + Vector2i(-3 + i, 4), 0, 0, true)
	main.view.set_zoom(1.0)
