extends RefCounted
## The five biomes side by side with rocks and their deposits, and every item drawn as it looks on a belt.
func setup(main: Node) -> void:
	World.seen.fill(1)
	World.decor.clear()
	World.deposits.clear()
	for id in World.buildings.keys():
		World.remove(World.buildings[id], false)
	var o := World.start_cell
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for y in range(-24, 25):
		for x in range(-24, 25):
			var c := o + Vector2i(x, y)
			var i := clampi(floori((x + y + 25) / 10.0), 0, 4)
			World.biome[World.idx(c)] = i
			World.terrain[World.idx(c)] = World.T.GROUND
			var r := rng.randf()
			var tint: Color = Defs.biomes[i]["rock_tint"]
			if r < 0.05:
				World.decor[c] = {"sprite": ["rock", "rock_largeA", "rock_largeB", "rocks_smallA", "crater"][rng.randi() % 5], "facing": rng.randi() % 4, "tint": tint}
			elif r < 0.12:
				var res: Array = Defs.biomes[i]["resources"].keys()
				World.deposits[c] = {"item": res[rng.randi() % res.size()], "quality": 2, "found": true, "quality_known": true}
	main.view.reload()
	main.view.things_changed()
	if main.args.has("items"):
		main.view.overlay_painters.append(func(ci: CanvasItem) -> void:
			var n := 0
			for id in Defs.items:
				var at: Vector2 = main.view.cell_pos(Vector2(o)) + Vector2((n % 6 - 2.5) * 200.0, (n / 6 - 6.5) * 150.0)
				ci.draw_rect(Rect2(at + Vector2(-90, -50), Vector2(180, 120)), Color(0.25, 0.27, 0.31))
				Art.draw_item(ci, id, at, 60.0)
				ci.draw_string(ThemeDB.fallback_font, at + Vector2(-90, 62), id, HORIZONTAL_ALIGNMENT_CENTER, 180, 20)
				n += 1)
	main.view.set_focus(Vector2(o))
	main.view.set_zoom(0.55)
	if main.hud != null:
		main.hud.visible = false
