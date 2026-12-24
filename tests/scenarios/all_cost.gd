extends RefCounted
## Prints what every script costs per frame and per tick at a grown base with everything going on: by day, at
## night in a storm, close and far. --until=STEP how far the base is (default assembly).

const Game := preload("res://tests/play/game.gd")
const FRAMES := 60


func setup(main: Node) -> void:
	main.hud.close_dialog()
	var g := Game.new(main)
	g.quiet = true
	g.play(Game.STEPS[0], main.args.get("until", "assembly"))
	var fx := Sim.sys("fx")
	fx.ceremony.abort()
	var tree := main.get_tree()
	print("COST base: %d buildings, %d astronauts" % [World.buildings.size(), g.crew.living()])
	for part in [[0.3, false, "day"], [0.85, true, "night storm"]]:
		for zoom in [0.8, 0.3]:
			Sim.running = false
			Sim.time = (floorf(Sim.time / Sim.DAY) + 1.0 + part[0]) * Sim.DAY
			Sim.sys("weather")._extra.clear()
			Sim.sys("weather")._asked = -1.0
			if part[1]:
				Sim.sys("weather").force_storm(-20.0, 80.0)
			main.view.set_zoom(zoom)
			main.view.set_focus(g.hub.centre())
			Sim.running = true
			for i in 60:
				await tree.process_frame
			var spent := {}
			for i in FRAMES:
				await tree.process_frame
				_measure(main, spent)
			# Drawing: the view's own rows and signs, painted once more inside a draw call.
			var probe := _Probe.new()
			probe.view = main.view
			main.view.add_child(probe)
			for i in FRAMES:
				probe.queue_redraw()
				await tree.process_frame
			probe.queue_free()
			var names := spent.keys()
			names.sort_custom(func(a: String, b: String) -> bool: return spent[a] > spent[b])
			var total := 0.0
			var line := ""
			for n in names:
				total += spent[n]
			for n in names.slice(0, 6):
				line += "%s %.2f, " % [n, spent[n] / 1000.0 / FRAMES]
			print("COST %s, zoom %.1f: _process of all scripts %.2f ms (%s), painting the map %.2f ms (sprites %.2f, custom %.2f, signs %.2f)"
				% [part[2], zoom, total / 1000.0 / FRAMES, line, (probe.sprites + probe.custom + probe.signs) / 1000.0 / probe.n,
				probe.sprites / 1000.0 / probe.n, probe.custom / 1000.0 / probe.n, probe.signs / 1000.0 / probe.n])
			_parts(main.view)
	Sim.running = false
	var ticks := {}
	var all := 0
	var worst := 0
	for i in 600:
		var one := 0
		Sim.time += 0.1
		World.tick += 1
		for s in Sim.systems:
			if s["obj"].has_method("tick"):
				var t0 := Time.get_ticks_usec()
				s["obj"].tick(0.1)
				var t := Time.get_ticks_usec() - t0
				one += t
				ticks[s["name"]] = int(ticks.get(s["name"], 0)) + t
		all += one
		worst = maxi(worst, one)
	var order := ticks.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return ticks[a] > ticks[b])
	var text := ""
	for n in order.slice(0, 6):
		text += "%s %.2f, " % [n, ticks[n] / 600000.0]
	print("COST tick: %.2f ms on average, worst %.1f ms (%s)" % [all / 600000.0, worst / 1000.0, text])


## What the view collects, by who gives it.
func _parts(view: WorldView) -> void:
	var line := "  collecting: "
	for s in Sim.systems:
		if s["obj"].has_method("collect_draw"):
			var out: Array = []
			var t0 := Time.get_ticks_usec()
			for i in 20:
				s["obj"].collect_draw(view, out)
			line += "%s %.2f (%d), " % [s["name"], (Time.get_ticks_usec() - t0) / 20000.0, out.size() / 20]
	var t2 := Time.get_ticks_usec()
	for i in 20:
		view.pads.collect([])
	line += "pads %.2f, " % ((Time.get_ticks_usec() - t2) / 20000.0)
	var all := view._collect()
	t2 = Time.get_ticks_usec()
	for i in 20:
		WorldView._sorted(all)
	line += "sorting %d %.2f, " % [all.size(), (Time.get_ticks_usec() - t2) / 20000.0]
	line += "%d of %d buildings with a picture, " % [view.visible_buildings.filter(func(b: Building) -> bool: return b.def.get("sprite", "") != "").size(), view.visible_buildings.size()]
	for m in ["_update_chunks", "_update_rocks", "_collect", "_share_out"]:
		var t1 := Time.get_ticks_usec()
		for i in 20:
			view.call(m)
		line += "%s %.2f, " % [m, (Time.get_ticks_usec() - t1) / 20000.0]
	print(line)


## Calls _process once more on every node that has one in its script.
func _measure(n: Node, spent: Dictionary) -> void:
	for c in n.get_children():
		_measure(c, spent)
	var s: Script = n.get_script()
	if s == null or not n.is_processing() or not n.has_method("_process") or n == Sim.main:
		return
	var id: String = s.resource_path.trim_prefix("res://src/") if s.resource_path != "" else n.get_class()
	var t0 := Time.get_ticks_usec()
	n._process(0.0)
	spent[id] = float(spent.get(id, 0.0)) + Time.get_ticks_usec() - t0


class _Probe extends Node2D:
	var view: WorldView
	var sprites: int = 0
	var custom: int = 0
	var signs: int = 0
	var n: int = 0

	func _draw() -> void:
		n += 1
		modulate.a = 0.0
		for r in view._used:
			for d in view._moving[r].list:
				var t0 := Time.get_ticks_usec()
				if d[1] == 0:
					Art.draw_sprite(self, d[2], d[3], view.rot, d[4], d[5], d[6])
					sprites += Time.get_ticks_usec() - t0
				else:
					d[2].call(self)
					custom += Time.get_ticks_usec() - t0
		var t1 := Time.get_ticks_usec()
		for p in view._signs:
			p.call(self)
		signs += Time.get_ticks_usec() - t1
