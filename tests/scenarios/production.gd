extends RefCounted
## The Production page of a real base. --item=ID opens the buildings behind an item, --from=stock shows the Stock panel;
## --scroll=PIXELS moves the list;
## --until=STEP as in play_base.

const Game := preload("res://tests/play/game.gd")


func setup(main: Node) -> void:
	var hud: Control = main.hud
	hud.close_dialog()
	var g := Game.new(main)
	g.quiet = true
	g.play(Game.STEPS[0], main.args.get("until", "first_shipment"))
	Sim.sys("fx").ceremony.abort()
	Sim.time = (floorf(Sim.time / Sim.DAY) + 1.3) * Sim.DAY
	Sim.step(600)
	hud.alerts.clear()
	Sim.sys("events").current = {}
	Sim.sys("events").radio.clear()
	Sim.sys("finds").fresh.clear()
	Sim.sys("coach").fold(true)
	Sim.set_speed(1)
	main.view.set_focus(g.hub.centre())
	hud.open_sheet(main.args.get("from", "production"))
	if main.args.has("item"):
		hud.sheet.show_item(main.args["item"])
	if main.args.has("scroll"):
		await main.get_tree().create_timer(0.5).timeout
		hud.sheet._scroll.scroll_vertical = int(main.args["scroll"])
