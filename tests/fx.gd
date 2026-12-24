extends RefCounted
## Effects: the show of a shipment from start to end, the camera, shakes, the limit on particles and the
## switch for less motion. By Sim.step instead of real time.

const Kit := preload("res://src/ui/kit.gd")
const CONFIG := "user://fx_test.cfg"

var fails: int = 0
var fx: Node
var p: Node
var view: WorldView
var won: int = 0


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func run(main: Node) -> bool:
	fx = Sim.sys("fx")
	p = Sim.sys("progress")
	view = main.view
	if fx == null or p == null:
		printerr("  FAIL: the fx or progress system is not registered")
		return false
	fx.config_path = CONFIG
	Sim.running = false
	p.game_won.connect(func() -> void: won += 1)
	_tables()
	main.new_game(1)
	World.seen.fill(1)
	World.terrain.fill(World.T.GROUND)
	World.deposits.clear()
	var e := World.place("elevator", World.start_cell + Vector2i(8, 6), 0, 0, true)
	Sim.step(2)
	await _frames(main, 3)

	# Without a screen nothing happens at all.
	_ship(0, e)
	check(not fx.ceremony.active() and fx.pool.count == 0 and view.shake == Vector2.ZERO, "without a screen a shipment has no show")
	fx.forced = true
	Sim.step(1)
	await _show(main, e)
	await _skip(main, e)
	await _last(main, e)
	await _calm(main, e)
	_camera()
	await _particles(main)
	await _machines(main)
	_section(e)
	await _switches(main)
	_start_over(main)
	fx.forced = false
	DirAccess.remove_absolute(CONFIG)
	return fails == 0


func _tables() -> void:
	Defs.add_item("t_bell", {"name": "Bell"})
	Defs.add_item("t_part", {"name": "Part"})
	Defs.tiers = [{"name": "Landing", "sections": 0}]
	Defs.milestones = {}
	Defs.milestone_order = []
	Defs.elevator = []
	for i in 7:
		Defs.elevator.append({"name": "Stage %d" % i, "tier": 0, "cost": {"t_part": 2} if i < 5 else {}, "ship": {"t_bell": 1}, "phrase": [[72, 4], [76, 4], [79, 4], [72, 4]]})


func _frames(main: Node, n: int) -> void:
	for i in n:
		await main.get_tree().process_frame


## Fills the order of shipment `i`, which sends it.
func _ship(i: int, e: Building) -> void:
	p.section = i
	p.stage = "ship"
	Sim.step(1)
	World.insert(e, "t_bell", 1)
	Sim.step(1)
	check(p.section == i + 1, "shipment %d is sent" % i)


func _show(main: Node, e: Building) -> void:
	var home := Vector2(World.start_cell) + Vector2(1.25, -2.5)
	view.set_focus(home)
	view.set_zoom(0.83)
	await _frames(main, 2)
	var c: Object = fx.ceremony
	var tick := World.tick
	_ship(1, e)
	check(c.active() and fx.busy() and fx.holds_win(), "a shipment starts the show")
	check(World.tick == tick + 2, "the simulation goes on")
	var col: Control = main.hud.alerts.get_parent()
	var shaken := 0.0
	var steps := 0
	var hidden := false
	while c.active() and steps < 400:
		Sim.step(1)
		steps += 1
		shaken = maxf(shaken, view.shake.length())
		hidden = hidden or not col.visible
		check(fx.pool.count <= fx.pool.CAP, "the pool stays within its limit")
		if steps == 25:
			check(view.focus.distance_to(e.centre()) < 14.0 and view.focus != home, "the camera is at the tower")
	check(steps > 80 and steps < 200, "the show takes ten to twenty seconds (%d ticks)" % steps)
	check(shaken > 1.0 and shaken < 20.0, "the launch shakes the view a little (%.1f)" % shaken)
	check(view.shake == Vector2.ZERO, "the shake ends at zero")
	check(view.focus == home and is_equal_approx(view.zoom, 0.83), "the camera is back where it was")
	check(c.notes_shown > 4, "notes rise with the music (%d)" % c.notes_shown)
	check(hidden, "the interface makes room")
	Sim.step(10)
	check(col.visible and is_equal_approx(col.modulate.a, 1.0) and not fx._stage.visible, "the interface is back")
	check(won == 0, "nothing was won yet")


func _skip(main: Node, e: Building) -> void:
	var home := view.focus
	_ship(2, e)
	Sim.step(30)
	check(fx.ceremony.state == fx.ceremony.SHOW, "the show is on")
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = main.hud.size * 0.5
	fx._stage._gui_input(touch)
	check(fx.ceremony.state == fx.ceremony.BACK, "a tap skips it")
	Sim.step(8)
	check(not fx.ceremony.active() and view.focus == home and view.shake == Vector2.ZERO, "and the camera goes home quickly")
	# From far away the camera cuts instead of flying over the whole map.
	var far := Vector2(30, 40)
	view.set_focus(far)
	_ship(3, e)
	Sim.step(2)
	check(view.focus == far, "the veil closes first")
	Sim.step(10)
	check(view.focus.distance_to(e.centre()) < 14.0 and fx.ceremony.veil == 0.0, "then the tower is there")
	fx.ceremony.skip()
	Sim.step(12)
	check(not fx.ceremony.active() and view.focus == far and fx.ceremony.veil == 0.0, "and back again")
	view.set_focus(home)
	await _frames(main, 2)


func _last(main: Node, e: Building) -> void:
	_ship(6, e)
	check(World.flags.get("won", false) and won == 0 and main.hud.dialog.current == "", "the win waits for the end of the show")
	# A save in the middle keeps the news for later.
	check(p.save_state()["win_due"], "a save remembers that it was not told yet")
	var steps := 0
	while fx.ceremony.active() and steps < 500:
		Sim.step(1)
		steps += 1
		check(fx.pool.count <= fx.pool.CAP, "fireworks stay within the limit")
	check(steps > 150, "the last show is longer (%d ticks)" % steps)
	Sim.step(2)
	check(won == 1 and main.hud.dialog.current == "won", "then the game is won")
	main.hud.close_dialog()
	Sim.step(5)
	check(won == 1, "once")


func _calm(main: Node, e: Building) -> void:
	fx.set_reduce_motion(true)
	var focus := view.focus
	_ship(1, e)
	check(fx.ceremony.active() and not fx.busy(), "with less motion there is still a banner")
	check(fx._stage.mouse_filter == Control.MOUSE_FILTER_IGNORE, "which does not take touches")
	var col: Control = main.hud.alerts.get_parent()
	for i in 200:
		Sim.step(1)
		if view.focus != focus or view.shake != Vector2.ZERO or not col.visible:
			check(false, "with less motion nothing moves")
			break
	check(not fx.ceremony.active(), "it ends as well")
	fx.shake(10.0, 1.0)
	Sim.step(1)
	check(view.shake == Vector2.ZERO, "no shakes with less motion")
	fx.set_reduce_motion(false)
	var cfg := ConfigFile.new()
	check(cfg.load(CONFIG) == OK and cfg.get_value("fx", "reduce_motion") == false, "the choice is stored")
	await _frames(main, 1)


func _camera() -> void:
	var to := view.focus + Vector2(3, 0)
	fx.glide_to(to, 0.5)
	Sim.step(2)
	check(view.focus != to and view.focus.distance_to(to) < 3.0, "the camera glides")
	Sim.step(5)
	check(view.focus.is_equal_approx(to), "and arrives")
	fx.glide_to(to + Vector2(5, 0), 1.0)
	Sim.step(2)
	var mine := Vector2(World.start_cell)
	view.set_focus(mine)
	Sim.step(5)
	check(view.focus == mine, "the player's hand ends a glide")
	fx.shake(8.0, 0.5)
	Sim.step(1)
	check(view.shake != Vector2.ZERO, "a shake moves the view")
	Sim.step(6)
	check(view.shake == Vector2.ZERO, "and leaves it where it was")


func _particles(main: Node) -> void:
	await _frames(main, 2)
	fx.pool.clear()
	for kind in ["dust", "landing", "impact", "sparkle", "smoke", "spark", "firework", "pop"]:
		var before: int = fx.pool.count
		fx.burst(Vector2i(view.focus), kind)
		check(fx.pool.count > before, "a burst of %s shows" % kind)
	for i in 100:
		fx.burst(Vector2i(view.focus), "impact")
	check(fx.pool.count == fx.pool.CAP, "at most %d particles live" % fx.pool.CAP)
	fx.burst(Vector2i(5, 5), "dust")
	Sim.step(40)
	check(fx.pool.count < 100, "they fade away")
	fx.stop_shake()


## A machine at work gives something off, an idle one does not.
func _machines(main: Node) -> void:
	Defs.add_building("t_oven", {"class": "machine", "machine": "smelter", "sprite": "machine_generator", "cost": {}, "build_time": 1.0})
	# The crew's steps would count as well.
	Sim.sys("crew").astronauts.clear()
	view.set_zoom(0.8)
	var at := Vector2i(-1, -1)
	for r in 40:
		var c := World.start_cell + Vector2i(r % 8 - 4, r / 8 - 2)
		if World.can_place("t_oven", c)["ok"]:
			at = c
			break
	var b := World.place("t_oven", at)
	Sim.step(1)
	World.finish(b)
	check(fx.works.pops.has(b.id), "a finished building pops")
	Sim.step(60)
	check(fx.works.pops.is_empty(), "for a moment")
	await _frames(main, 2)
	fx.pool.clear()
	Sim.step(20)
	check(fx.pool.count == 0, "an idle machine gives nothing off")
	b.data["working"] = true
	fx.works._since = 99.0
	await _frames(main, 2)
	check(fx.works.busy.size() == 1, "it is seen working")
	# Its own system would notice at once that it has nothing to do.
	for i in 30:
		fx._advance(0.1)
	check(fx.pool.count > 0, "a working one smokes")
	World.remove(b)
	fx._advance(0.1)


func _section(e: Building) -> void:
	view.set_focus(e.centre())
	p.section_built.emit(1)
	check(not fx.ceremony.active() and fx._stage.visible and fx._stage.mouse_filter == Control.MOUSE_FILTER_IGNORE, "a finished stage has a banner that is not in the way")
	Sim.step(50)
	check(not fx._stage.visible and view.shake == Vector2.ZERO, "for a few seconds")


## A switch of the open menu.
func _switch(main: Node, text: String) -> Button:
	for b in main.hud.dialog._panel.get_child(-1).get_children():
		if b.get_meta("switch", "") == text:
			return b
	return null


func _press(main: Node, text: String) -> void:
	_switch(main, text).pressed.emit()
	await main.get_tree().process_frame


func _switches(main: Node) -> void:
	var audio: Object = Sim.sys("audio")
	var crew: Object = Sim.sys("crew")
	main.hud.show_menu()
	check(_switch(main, "Reduce motion") != null and _switch(main, "Reduce motion").custom_minimum_size.y >= Kit.TAP, "the menu has the switches")
	await _press(main, "Reduce motion")
	check(fx.reduce_motion and _switch(main, "Reduce motion").text == "Reduce motion: on", "one for motion")
	await _press(main, "Reduce motion")
	check(not fx.reduce_motion, "and back")
	await _press(main, "Factory music")
	check(not audio.factory_music and _switch(main, "Factory music").text == "Factory music: off", "one for the music")
	await _press(main, "Factory music")
	await _press(main, "Speech bubbles")
	check(audio.factory_music and not crew.bubbles, "one for speech bubbles")
	await _press(main, "Speech bubbles")
	main.hud.close_dialog()


func _start_over(main: Node) -> void:
	_ship(1, World.of_class("elevator")[0])
	Sim.step(20)
	main.new_game(2)
	check(not fx.ceremony.active() and fx.pool.count == 0 and view.shake == Vector2.ZERO and view.focus == Vector2(World.start_cell), "a new colony ends the show")
	Sim.step(10)
	check(main.hud.alerts.get_parent().visible, "and brings the interface back")
