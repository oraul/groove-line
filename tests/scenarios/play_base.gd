extends RefCounted
## The scripted player's base at the first shipment (--until=STEP for another step of tests/play/game.gd).
## --show=far|card|goals|crew|build|flow picks what is on screen; --turn=N turns the view, --at=X,Y moves it,
## --part=0..1 sets the time of day, --storm=1 brings a storm, --stone=1 adds a memorial,
## --quiet=1 puts away cards and messages.

const Game := preload("res://tests/play/game.gd")


func setup(main: Node) -> void:
	var hud: Control = main.hud
	hud.close_dialog()
	var g := Game.new(main)
	g.play(Game.STEPS[0], main.args.get("until", "first_shipment"))
	Sim.sys("fx").ceremony.abort()
	if main.args.has("part"):
		Sim.time = (floorf(Sim.time / Sim.DAY) + 1.0 + float(main.args["part"])) * Sim.DAY
	if main.args.get("storm", "") == "1":
		Sim.sys("weather").force_storm(-20.0, 80.0)
	if main.args.has("stone"):
		var spot: Vector2i = Sim.sys("coach")._facts.free_spot("memorial", World.start_cell)
		World.place("memorial", spot, 0, 0, true)
		main.view.set_focus(Vector2(spot))
	Sim.step(20)
	if main.args.has("quiet"):
		hud.alerts.clear()
		Sim.sys("events").current = {}
		Sim.sys("events").radio.clear()
		Sim.sys("finds").fresh.clear()
		Sim.sys("coach").fold(true)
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
		"story":
			hud.select_astronaut(g.crew.astronauts[0])
			hud.card._person.show_side("story")
		"astronaut":
			hud.select_astronaut(g.crew.astronauts[0])
