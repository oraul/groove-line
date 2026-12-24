extends "res://tests/scenarios/play_base.gd"
## The scripted player's base with nothing in front of it, to look at machines, miners and footprints.
## All options of play_base; --night=1 lowers the light, --cost=1 prints what the effects cost per frame.

func setup(main: Node) -> void:
	super.setup(main)
	main.hud.visible = false
	if main.args.has("look"):
		# At a machine of this kind that is at work.
		for b in World.buildings.values():
			if b.def_id == main.args["look"] and (b.data.get("working", false) or b.data.get("running", false)):
				main.view.set_focus(b.centre())
	if main.args.has("pop"):
		# A smelter, a crate and a belt finish at the same moment, and a blueprint stands beside them.
		await main.get_tree().create_timer(1.0).timeout
		var made: Array = []
		for def_id in ["smelter", "crate", "constructor", "belt"]:
			for r in range(0, 200):
				var c := Vector2i(main.view.focus.round()) + Vector2i(r % 9 - 4, r / 9 - 4)
				var b := World.place(def_id, c) if World.can_place(def_id, c)["ok"] and World.object_at(c + Vector2i(1, 0)) == null else null
				if b != null:
					made.append(b)
					break
		await main.get_tree().create_timer(0.3).timeout
		for b in made.slice(0, 2):
			World.finish(b)
	if main.args.has("night"):
		main.view.ambient = Color(0.42, 0.45, 0.68)
	if main.args.has("cost"):
		await main.get_tree().create_timer(3.0).timeout
		await _cost(main)


func _cost(main: Node) -> void:
	var fx := Sim.sys("fx")
	var view: WorldView = main.view
	for zoom in [0.8, 0.5, 0.3]:
		view.set_zoom(zoom)
		await main.get_tree().create_timer(2.0).timeout
		var spent := [0, 0]
		var most := 0
		var probe := _Probe.new()
		probe.view = view
		view.add_child(probe)
		for i in 60:
			await main.get_tree().process_frame
			# As in the view: the pictures of the buildings first, then every system before this one.
			Sim.systems = Sim.systems.filter(func(s: Dictionary) -> bool: return s["obj"] != fx)
			var out := view._collect()
			Sim.register("fx", fx, 88)
			# In the order the view put them in, before it sorted them.
			out = []
			for b in view.visible_buildings:
				if b.def["sprite"] != "":
					view.add_sprite(out, b.centre(), b.level, b.def["sprite"])
				if not b.built and (b.progress > 0.0 or not b.delivered.is_empty()):
					view.add_custom(out, b.centre(), b.level, view._paint_progress.bind(b))
			var n := out.size()
			var t0 := Time.get_ticks_usec()
			fx._advance(0.0001)
			fx.collect_draw(view, out)
			spent[0] += Time.get_ticks_usec() - t0
			most = maxi(most, fx.pool.count)
			probe.list = out.slice(n)
			for d in out.slice(0, n):
				if d[1] == 1 and d[2].get_object() == fx.works:
					probe.list.append(d)
			probe.queue_redraw()
			await main.get_tree().process_frame
			spent[1] += probe.spent
		print("FX zoom %.1f: %d buildings, %d working, %d particles: %.2f ms to update, %.2f ms to draw" % [
			zoom, view.visible_buildings.size(), fx.works.busy.size(), most, spent[0] / 60000.0, spent[1] / 60000.0])
		var beds: RefCounted = Sim.sys("audio").beds
		var t1 := Time.get_ticks_usec()
		for i in 20:
			beds.survey(view)
		print("  looking around for the sound: %.2f ms, about three times a second" % ((Time.get_ticks_usec() - t1) / 20000.0))
		var tower: Array = []
		Sim.sys("progress").collect_draw(view, tower)
		probe.list = tower
		probe.queue_redraw()
		await main.get_tree().process_frame
		await main.get_tree().process_frame
		print("  painting the tower: %.2f ms" % (probe.spent / 1000.0))
		probe.queue_free()


## Times the painting of the effects from inside a draw call.
class _Probe extends Node2D:
	var view: WorldView
	var list: Array = []
	var spent: int = 0
	func _draw() -> void:
		var t0 := Time.get_ticks_usec()
		for d in list:
			d[2].call(self)
		spent = Time.get_ticks_usec() - t0
