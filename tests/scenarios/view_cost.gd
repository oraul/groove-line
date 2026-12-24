extends RefCounted
## Prints what drawing the map costs per frame, zoomed out over the canyons (many rocks) and over the start.

func setup(main: Node) -> void:
	World.seen.fill(1)
	main.view.reload()
	var canyon := World.start_cell
	var most := 0
	for y in range(20, World.H - 20, 10):
		for x in range(20, World.W - 20, 10):
			if World.biome_at(Vector2i(x, y)) == 1:
				var n := 0
				for dy in range(-20, 21, 2):
					for dx in range(-20, 21, 2):
						n += int(World.decor.has(Vector2i(x + dx, y + dy)))
				if n > most:
					most = n
					canyon = Vector2i(x, y)
	for spot in [[canyon, 0.28, "canyons, far out"], [canyon, 0.8, "canyons, normal"], [World.start_cell, 0.28, "start, far out"], [World.start_cell, 0.8, "start, normal"]]:
		main.view.set_focus(Vector2(spot[0]))
		main.view.set_zoom(spot[1])
		await main.get_tree().create_timer(1.5).timeout
		var view: WorldView = main.view
		var spent := 0
		for i in 40:
			await main.get_tree().process_frame
			var t0 := Time.get_ticks_usec()
			view._update_rocks()
			view._share_out()
			spent += Time.get_ticks_usec() - t0
		print("VIEW %s: %.1f ms per frame" % [spot[2], spent / 40000.0])
		var probe := _Probe.new()
		view.add_child(probe)
		probe.queue_redraw()
		await main.get_tree().process_frame
		await main.get_tree().process_frame
		var t1 := Time.get_ticks_usec()
		view._drop_rocks()
		view._update_rocks()
		print("  drawing the rocks anew: %.1f ms" % ((Time.get_ticks_usec() - t1) / 1000.0))
		probe.queue_free()


## Times the painting of the rows from inside a draw call.
class _Probe extends Node2D:
	func _draw() -> void:
		var view: WorldView = get_parent()
		var t0 := Time.get_ticks_usec()
		for r in view._used:
			for d in view._moving[r].list:
				if d[1] == 0:
					Art.draw_sprite(self, d[2], d[3], view.rot, d[4], d[5], d[6])
				else:
					d[2].call(self)
		print("  painting what moves: %.2f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
