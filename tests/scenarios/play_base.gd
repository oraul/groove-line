extends RefCounted
## The scripted player's base at the first shipment (--until=STEP for another step of tests/play/game.gd).
## --show=far|card|goals|crew|build|flow picks what is on screen; --turn=N turns the view, --at=X,Y moves it.

const Game := preload("res://tests/play/game.gd")


func setup(main: Node) -> void:
	var hud: Control = main.hud
	hud.close_dialog()
	var g := Game.new(main)
	g.play(Game.STEPS[0], main.args.get("until", "first_shipment"))
	Sim.set_speed(1)
	main.view.turn(int(main.args.get("turn", "0")))
	main.view.set_zoom(float(main.args.get("zoom", "0.8")))
	main.view.set_focus(g.hub.centre())
	if main.args.has("at"):
		var p: PackedStringArray = main.args["at"].split(",")
		main.view.set_focus(Vector2(float(p[0]), float(p[1])))
	match main.args.get("show", ""):
		"far":
			main.view.set_zoom(0.3)
		"card":
			hud.select_building(World.of_class("machine")[0])
		"goals":
			hud.open_sheet("goals")
			hud.sheet.show_elevator(true)
		"milestones":
			hud.open_sheet("goals")
		"crew", "build":
			hud.open_sheet(main.args["show"])
		"astronaut":
			hud.select_astronaut(g.crew.astronauts[0])
