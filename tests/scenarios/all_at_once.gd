extends RefCounted
## Everything that wants the player's attention at the same moment, to see that nothing covers anything else.
## --with=event|site|person|machine|tool|arrival|journal|section|menu|ceremony picks what is open; --part=0..1 is the time
## of day (default 0.85, night), --storm=0 for clear weather, --until=STEP how far the base is.

const Game := preload("res://tests/play/game.gd")


func setup(main: Node) -> void:
	var hud: Control = main.hud
	hud.close_dialog()
	var g := Game.new(main)
	g.quiet = true
	g.play(Game.STEPS[0], main.args.get("until", "first_shipment"))
	var events := Sim.sys("events")
	var finds := Sim.sys("finds")
	var weather := Sim.sys("weather")
	var tree := main.get_tree()
	Sim.running = false
	Sim.time = (floorf(Sim.time / Sim.DAY) + 1.0 + float(main.args.get("part", "0.85"))) * Sim.DAY
	Sim.step(1)
	main.view.set_zoom(float(main.args.get("zoom", "0.8")))
	main.view.set_focus(g.hub.centre())
	if main.args.get("with", "") == "ceremony":
		weather.force_storm(-20.0, 80.0)
		Sim.running = true
		return
	Sim.sys("fx").ceremony.abort()
	Sim.sys("fx").stage_hide()
	finds.fresh.clear()
	events.radio.clear()
	events.current = {}
	g.crew.auto_choose = false
	if main.args.get("storm", "1") == "1":
		weather.force_storm(-20.0, 80.0)
	await tree.process_frame
	for i in 3:
		await tree.process_frame
	events.open_request("bell", 6, 600.0, [])
	hud.alerts.clear()
	World.say("info", "A dust storm is on its way.")
	World.say("good", "A meteor fell far from the base and left iron ore. Tap to look.", World.start_cell + Vector2i(30, 0))
	World.say("crew", "Water is running low.", World.start_cell)
	events.say_radio("Marit, Lantern station", "Your tower has a shadow now. It crossed the plain this morning, and half the station stopped work to watch it go.")
	match main.args.get("with", "event"):
		"event":
			events.trigger("m_day_off")
		"site":
			for s in finds.sites:
				if s["type"] == "probe":
					World.reveal(s["cell"], 6.0)
					hud.get_meta("story").open_site(s["id"])
					break
		"person":
			events.trigger("m_tune")
			hud.select_astronaut(g.crew.astronauts[0])
		"machine":
			hud.select_building(World.of_class("machine")[0])
		"tool":
			hud.start_tool("smelter")
		"arrival":
			events.trigger("m_tune")
			hud.get_meta("story").close()
			g.crew.candidates = g.crew.recruits.pair()
			hud.open_sheet("arrival")
		"journal":
			hud.get_meta("story").open_journal(main.args.get("tab", "finds"))
		"section":
			events.trigger("m_tune")
			hud.get_meta("story").refresh()
			hud.get_meta("story").close()
			Sim.sys("fx")._on_section(1)
		"menu":
			hud.show_menu()
	Sim.running = true
	Sim.set_speed(1)
