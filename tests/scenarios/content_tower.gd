extends RefCounted
## The elevator with --sections=N tower sections standing; --ride=1 sends a shipment up as well.
func setup(main: Node) -> void:
	var p := Sim.sys("progress")
	main.view.turn(int(main.args.get("turn", "0")))
	var o := World.start_cell + Vector2i(1, 5)
	World.reveal(o, 30)
	for c in Iso.cells(o, Vector2i(3, 3), 0):
		World.deposits.erase(c)
		World.decor.erase(c)
		World.terrain[World.idx(c)] = World.T.GROUND
	var b := World.place("elevator", o, 0, 0, true)
	World.place("bell_foundry", o + Vector2i(4, 0), 0, 0, true)
	World.place("constructor", o + Vector2i(1, 4), 0, 0, true)
	World.place("habitat", o + Vector2i(-3, 0), 0, 0, true)
	var n := int(main.args.get("sections", "0"))
	p.section = maxi(n - 1, 0)
	p.stage = "ship" if n > 0 else "build"
	if main.args.has("ride"):
		p._tower.start_ride(n)
	main.view.set_focus(b.centre() - Vector2(3, 3))
	main.view.set_zoom(0.9)
	if main.hud != null:
		main.hud.visible = false
