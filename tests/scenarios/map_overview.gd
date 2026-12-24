extends RefCounted
## The map with no shadow. MAP_AT = biome index to look at (default 0 = the start), MAP_ZOOM, MAP_ROT,
## MAP_CELL = "x,y" to look at. MAP_PNG = a path to also save a flat picture of the whole map to.

func setup(main: Node) -> void:
	if OS.has_environment("MAP_PNG"):
		_picture().save_png(OS.get_environment("MAP_PNG"))
	World.seen.fill(1)
	for c in World.deposits:
		World.deposits[c]["found"] = true
		World.deposits[c]["quality_known"] = true
	main.view.reload()
	main.view.set_zoom(float(_env("MAP_ZOOM", "0.28")))
	main.view.rot = int(_env("MAP_ROT", "0"))
	var want := int(_env("MAP_AT", "0"))
	if want > 0:
		main.view.set_focus(_middle(want))
	elif OS.has_environment("MAP_CELL"):
		main.view.set_focus(Vector2(World.unpack(OS.get_environment("MAP_CELL"))))


func _env(key: String, fallback: String) -> String:
	return OS.get_environment(key) if OS.has_environment(key) else fallback


func _middle(b: int) -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for y in World.H:
		for x in World.W:
			if World.biome[y * World.W + x] == b:
				sum += Vector2(x, y); n += 1
	return sum / maxf(n, 1)


func _picture() -> Image:
	var img := Image.create(World.W, World.H, false, Image.FORMAT_RGB8)
	var shade := [0.0, 0.12, 0.45, 0.6, 0.8]
	for y in World.H:
		for x in World.W:
			var i := y * World.W + x
			var col: Color = Defs.biomes[World.biome[i]]["ground"]
			col = col.darkened(shade[World.terrain[i]])
			var d: Dictionary = World.deposits.get(Vector2i(x, y), {})
			if not d.is_empty():
				col = Color.YELLOW if d["found"] else Color.WHITE
			img.set_pixel(x, y, col)
	img.resize(1200, 1200, Image.INTERPOLATE_NEAREST)
	return img
