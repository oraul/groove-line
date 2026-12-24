extends RefCounted
## Storage in a real base: --show=map, warehouse, card, filter, pile, stock or hub. --until=STEP as in play_base.

const Game := preload("res://tests/play/game.gd")


func setup(main: Node) -> void:
	var hud: Control = main.hud
	hud.close_dialog()
	var g := Game.new(main)
	g.quiet = true
	g.play(Game.STEPS[0], main.args.get("until", "first_shipment"))
	Sim.sys("fx").ceremony.abort()
	var show: String = main.args.get("show", "map")
	Sim.time = (floorf(Sim.time / Sim.DAY) + 1.3) * Sim.DAY
	var focus: Vector2 = g.hub.centre()
	var store: Building = null
	for b in World.of_class("storage"):
		if b.def_id == "container" and b.count(b.inv) > 0:
			store = b
	if show == "warehouse":
		World.unlock_building("warehouse")
		var spot: Array = g.spots("warehouse", g.near_hub(0, 7), 14, 1)[0]
		store = World.place("warehouse", spot[1], spot[2], 0, true)
		for k in ["steel_beam", "concrete", "copper_plate", "iron_plate", "frame", "plastic"]:
			World.insert(store, k, 90 + k.length() * 25)
	if show == "pile":
		World.drop_loose("iron_plate", 14, Vector2i(g.near_hub(-3, 6)))
		World.drop_loose("copper_ingot", 9, Vector2i(g.near_hub(-3, 6)))
		World.drop_loose("bell", 2, Vector2i(g.near_hub(-3, 6)))
		store = World.of_class("pile")[0]
	hud.alerts.clear()
	if show != "pile":
		Sim.step(20)
	Sim.sys("events").current = {}
	Sim.sys("events").radio.clear()
	Sim.sys("finds").fresh.clear()
	Sim.sys("coach").fold(true)
	Sim.set_speed(1)
	main.view.set_zoom(float(main.args.get("zoom", "0.8")))
	main.view.set_focus(store.centre() if store != null and show != "map" else focus)
	match show:
		"stock": hud.open_sheet("stock")
		"hub": hud.select_building(g.hub)
		"map": pass
		_:
			hud.select_building(store)
			if show == "filter":
				World.set_filter(store, ["bell", "cymbal"])
				hud.card._store.toggle_choosing()
