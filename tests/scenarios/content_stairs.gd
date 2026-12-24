extends RefCounted
## Stairs and ramps in all four facings next to a raised platform, to check which way they climb.
func setup(main: Node) -> void:
	World.seen.fill(1)
	World.decor.clear()
	World.deposits.clear()
	World.terrain.fill(World.T.GROUND)
	main.view.reload()
	main.view.turn(int(main.args.get("turn", "0")))
	var o := World.start_cell + Vector2i(4, 4)
	for i in 2:
		var c := o + Vector2i(i * 5, -i * 5)
		World.place("pillar", c, 0, 0, true)
		World.place("platform", c, 0, 1, true)
		for f in 4:
			World.place(["stairs", "ramp"][i], c - Iso.DIRS[f], f, 0, true)
	World.place("crop_dome", o + Vector2i(5, 3), 0, 0, true)
	World.place("greenhouse", o + Vector2i(2, 6), 0, 0, true)
	main.view.set_focus(Vector2(o) + Vector2(3, 0))
	main.view.set_zoom(0.6)
