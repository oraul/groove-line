extends RefCounted
## Open land of one biome under a chosen sky. --biome=0..4, --part, --storm and --way as in weather_base.gd.

const Base := preload("res://tests/scenarios/weather_base.gd")


func setup(main: Node) -> void:
	main.hud.close_dialog()
	var biome := int(main.args.get("biome", "3"))
	var best := World.start_cell
	var most := -1
	for y in range(20, World.H - 20, 8):
		for x in range(20, World.W - 20, 8):
			var n := 0
			for d in [[-9, 0], [9, 0], [0, -9], [0, 9], [0, 0]]:
				n += 20 * int(World.biome_at(Vector2i(x + d[0], y + d[1])) == biome)
			for i in 64:
				n += int(World.decor.has(Vector2i(x + i % 8 * 2 - 8, y + i / 8 * 2 - 8)))
			if n > most:
				most = n
				best = Vector2i(x, y)
	World.reveal(best, 22.0)
	for i in 3:
		World.place("lamp", best + Vector2i(i * 3 - 3, 2), 0, 0, true)
	World.place("habitat", best + Vector2i(-2, -2), 0, 0, true)
	Base.set_part(float(main.args.get("part", "0.85")))
	if main.args.has("storm"):
		Sim.sys("weather").force_storm(-float(main.args["storm"]), 80.0, int(main.args.get("way", "2")))
	main.view.set_zoom(float(main.args.get("zoom", "0.8")))
	main.view.set_focus(Vector2(best))
