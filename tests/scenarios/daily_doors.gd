extends "res://tests/scenarios/ui_common.gd"
## Every building the crew goes into, all four facings side by side. --turn=N turns the view, --only=ID shows one, --night=1.

func setup(main: Node) -> void:
	clear_ground()
	World.reveal(O, 40)
	main.view.reload()
	main.hud.close_dialog()
	Sim.sys("crew").bubbles = false
	var ids: Array = ["hub", "habitat", "bunk_module", "canteen", "mess_hall", "medbay"]
	if main.args.has("only"):
		ids = [main.args["only"]]
	for i in ids.size():
		for f in 4:
			if ids[i] == "hub" and f > 0:
				continue
			World.place(ids[i], (O + Vector2i(-2 + f * 3, 1 - f * 3)) if ids.size() == 1 else O + Vector2i(-10 + i * 4 - f, f * 4 - 8 + i), f, 0, true)
	Sim.sys("coach").fold(true)
	main.hud.visible = not main.args.has("bare")
	main.view.turn(int(main.args.get("turn", "0")))
	main.view.set_zoom(float(main.args.get("zoom", "0.45")))
	main.view.set_focus(Vector2(O))
	if main.args.has("night"):
		Sim.time = Sim.DAY * 1.85
	Sim.set_speed(0)
