extends "res://tests/scenarios/roles_common.gd"
## Fifteen astronauts in rows: hats, hair, gear. --zoom=0.5 from afar, --bare without gear, --hands with something to carry,
## --instruments with everyone's own instrument on their back.

const Instruments := preload("res://src/data/instruments.gd")


func setup(main: Node) -> void:
	var crew := roles(main, 15, not main.args.has("bare"))
	Sim.running = false
	World.reveal(World.start_cell + Vector2i(9, 9), 12)
	var i := 0
	for a in crew.astronauts:
		var col := i % 5 - 2.0
		var row := i / 5 - 1.0
		# Rows across the screen.
		a.pos = Vector2(World.start_cell) + Vector2(9, 9) + Vector2(col * 1.0 + row * 1.6, -col * 1.0 + row * 1.6)
		a.prev_pos = a.pos
		a.facing = i % 4
		a.job = {}
		a.awake = 0.0
		if main.args.has("hands") and i % 2 == 0:
			a.carry = {"iron_plate": 4}
		if main.args.has("instruments"):
			a.owns = {"item": Instruments.TABLE.keys()[i], "day": 1}
		i += 1
	main.hud.alerts.clear()
	main.hud.visible = false
	main.view.set_focus(Vector2(World.start_cell) + Vector2(9, 9))
	main.view.zoom = float(main.args.get("zoom", 1.0))
