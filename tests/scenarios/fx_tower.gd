extends RefCounted
## The tower with --sections=N stages standing among a few buildings, --share=0.6 of the next one delivered,
## --shipped=N families sent up (default: all but the last stage), --turn=N, --zoom=Z, --dark=1 at night.
func setup(main: Node) -> void:
	var p := Sim.sys("progress")
	main.view.turn(int(main.args.get("turn", "0")))
	var o := World.start_cell + Vector2i(1, 5)
	World.reveal(o, 40)
	for y in range(-4, 9):
		for x in range(-4, 9):
			var c := o + Vector2i(x, y)
			World.deposits.erase(c)
			World.decor.erase(c)
			World.terrain[World.idx(c)] = World.T.GROUND
	main.view.reload()
	var b := World.place("elevator", o, 0, 0, true)
	World.place("bell_foundry", o + Vector2i(4, 0), 0, 0, true)
	World.place("constructor", o + Vector2i(1, 4), 0, 0, true)
	World.place("habitat", o + Vector2i(-3, 0), 0, 0, true)
	World.place("smelter", o + Vector2i(0, -2), 0, 0, true)
	for id in Defs.milestones:
		World.milestones_done[id] = true
	var n := int(main.args.get("sections", "0"))
	var share := float(main.args.get("share", "-1"))
	var shipped := int(main.args.get("shipped", str(n if share >= 0.0 else maxi(n - 1, 0))))
	p.section = shipped
	p.stage = "ship" if n > shipped else "build"
	if share >= 0.0:
		Sim.step(1)
		for k in b.wants:
			b.wants[k] = int(b.wants[k] * (1.0 - share))
	main.view.set_zoom(float(main.args.get("zoom", "0.8")))
	main.view.set_focus(b.centre() + Iso.to_cell(Vector2(0, -float(main.args.get("up", "330"))) / main.view.zoom, main.view.rot))
	if main.args.has("dark"):
		main.view.ambient = Color(0.42, 0.45, 0.68)
	if main.hud != null:
		main.hud.visible = false
