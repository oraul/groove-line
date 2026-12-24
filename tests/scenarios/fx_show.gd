extends "res://tests/scenarios/fx_tower.gd"
## A shipment goes up. --ship=N picks which (0 to 6), --wait=T takes the picture T seconds into the show,
## --crew=N people stand about, --calm=1 shows it with less motion, --section=1 the flourish of a finished stage,
## --base=1 the first shipment in the scripted player's real base.

const Game := preload("res://tests/play/game.gd")


func setup(main: Node) -> void:
	var p := Sim.sys("progress")
	var fx := Sim.sys("fx")
	var ship := int(main.args.get("ship", "0"))
	fx.config_path = "user://fx_shot.cfg"
	fx.reduce_motion = main.args.has("calm")
	if main.args.has("base"):
		var g := Game.new(main)
		g.play(Game.STEPS[0], "power")
		g.until("elevator section 1", 1200.0, func() -> bool: return p.stage == "ship")
		main.view.set_focus(g.hub.centre() + Vector2(3, 2))
		main.view.set_zoom(0.8)
		main.hud.close_dialog()
	else:
		main.args["sections"] = str(mini(ship + 1, 5))
		main.args["shipped"] = str(ship)
		super.setup(main)
		main.hud.visible = true
		main.hud.close_dialog()
		for i in int(main.args.get("crew", "4")):
			Sim.sys("crew").spawn(p.elevator().cell + Vector2i(-2 + i * 2, 5 + i % 2))
	for i in 12:
		await main.get_tree().process_frame
	if main.args.has("section"):
		p.section = ship
		p.stage = "ship"
		p.section_built.emit(ship)
		await main.get_tree().create_timer(float(main.args.get("wait", "0.4"))).timeout
		return
	var b: Building = p.elevator()
	p.section = ship
	p.stage = "ship"
	Sim.step(1)
	for item in b.wants.keys():
		World.insert(b, item, 999)
	Sim.step(1)
	var wait := float(main.args.get("wait", "4"))
	while fx.ceremony.state == fx.ceremony.SHOW and fx.ceremony.t < wait:
		await main.get_tree().process_frame
