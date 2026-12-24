extends RefCounted
## Prints what the weather costs per frame at a working base: script time of its own code, and the length of
## whole frames with and without its layers (on a computer without a graphics card that is mostly filling pixels).

const Base := preload("res://tests/scenarios/weather_base.gd")
const FRAMES := 60


func setup(main: Node) -> void:
	Base.new().setup(main)
	var weather := Sim.sys("weather")
	var tree := main.get_tree()
	for i in 4000:
		if World.of_class("deco").size() >= 90:
			break
		World.place("lamp", World.start_cell + Vector2i(hash(i) % 24 - 12, hash(i * 7 + 3) % 24 - 12), 0, 0, true)
	for part in [[0.3, false, "calm day"], [0.85, false, "clear night"], [0.85, true, "storm at night"]]:
		for zoom in [0.8, 0.35]:
			Base.set_part(part[0])
			weather._extra.clear()
			weather._asked = -1.0
			if part[1]:
				weather.force_storm(-20.0, 80.0)
			main.view.set_zoom(zoom)
			await tree.create_timer(1.0).timeout
			var sky: Node2D = weather._sky
			var probe := _Probe.new()
			probe.sky = sky
			main.view.add_child(probe)
			var spent := 0
			for i in FRAMES:
				await tree.process_frame
				var t0 := Time.get_ticks_usec()
				weather._process(0.0)
				sky._process(0.0)
				sky.lamps._process(0.0)
				weather._pill._process(0.0)
				spent += Time.get_ticks_usec() - t0
				probe.queue_redraw()
			await tree.process_frame
			var shown := await _frames(tree)
			sky.visible = false
			weather.set_process(false)
			sky.set_process(false)
			var hidden := await _frames(tree)
			sky.visible = true
			weather.set_process(true)
			sky.set_process(true)
			print("WX %s, zoom %.2f, %d lit: update %.3f ms, painting %.3f ms a frame; looking over the lamps %.2f ms every %.1f s; whole frame %.1f ms, without %.1f ms"
				% [part[2], zoom, sky.lamps.lit if sky.lamps.visible else 0, spent / 1000.0 / FRAMES, probe.live / 1000.0 / maxi(probe.n, 1), probe.steady / 1000.0 / maxi(probe.n, 1), sky.lamps.EVERY, shown, hidden])
			probe.queue_free()


func _frames(tree: SceneTree) -> float:
	await tree.process_frame
	var t0 := Time.get_ticks_usec()
	for i in 40:
		await tree.process_frame
	return (Time.get_ticks_usec() - t0) / 40000.0


## Times the painters from inside a draw call.
class _Probe extends Node2D:
	var sky: Node2D
	var live: int = 0
	var steady: int = 0
	var n: int = 0
	func _draw() -> void:
		n += 1
		modulate.a = 0.0
		var t0 := Time.get_ticks_usec()
		if sky._shade.visible: sky._draw_shade(self)
		if sky._streaks.visible: sky._draw_streaks(self)
		if sky._meteors.visible: sky._draw_meteors(self)
		if sky.lamps.visible: sky.lamps.paint_live(self)
		live += Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
		if sky.lamps.visible: sky.lamps.paint_steady(self)
		steady += Time.get_ticks_usec() - t0
