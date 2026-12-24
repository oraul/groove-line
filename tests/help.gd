extends RefCounted
## Tap to help: half as fast again while the player keeps tapping, never goods out of nothing, saved with the building,
## and reached from the card and from a second tap on the map.

const Help := preload("res://src/systems/production/help.gd")
const O := Vector2i(60, 60)

var fails: int = 0
var m: Object
var hud: Control
var tree: SceneTree


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func run(main: Node) -> bool:
	m = Sim.sys("machines")
	hud = main.hud
	tree = main.get_tree()
	Sim.running = false
	Sim.sys("crew").astronauts.clear()
	World.seen.fill(1)
	World.terrain.fill(World.T.GROUND)
	World.deposits.clear()
	World.flags.erase("power_grid")
	for id in World.buildings.keys():
		World.remove(World.buildings[id], false)
	Defs.add_item("t_ore", {"color": Color.RED, "shape": "ore"})
	Defs.add_item("t_bar", {"color": Color.BLUE, "shape": "ingot"})
	Defs.add_recipe("t_melt", {"machine": "t_oven", "in": {"t_ore": 2}, "out": {"t_bar": 1}, "time": 2.0})
	World.unlocked_recipes["t_melt"] = true
	Defs.add_building("t_oven", {"class": "machine", "machine": "t_oven", "capacity": 1000})
	Defs.add_building("t_digger", {"class": "miner", "needs_deposit": ["t_ore"], "capacity": 1000, "params": {"rate": 0.5}})
	Defs.add_building("t_small", {"class": "miner", "needs_deposit": ["t_ore"], "capacity": 2, "params": {"rate": 0.5}})
	Defs.add_building("t_wall", {"class": "deco"})
	_speed()
	_limits()
	_saving()
	await _hands(main)
	return fails == 0


func _miner(id: String, x: int) -> Building:
	var c := O + Vector2i(x, 0)
	World.deposits[c] = {"item": "t_ore", "quality": 1, "found": true, "quality_known": true}
	return World.place(id, c, 0, 0, true)


func _speed() -> void:
	var a := _miner("t_digger", 0)
	var b := _miner("t_digger", 2)
	var x := World.place("t_oven", O + Vector2i(4, 0), 0, 0, true)
	var y := World.place("t_oven", O + Vector2i(6, 0), 0, 0, true)
	for o in [x, y]:
		o.inbuf = {"t_ore": 500}
	Sim.step(1)
	for i in 60:
		check(m.help(a), "what is at work can be helped")
		Sim.step(20)
	check(int(b.outbuf["t_ore"]) == 60, "alone it digs 60, got %d" % int(b.outbuf["t_ore"]))
	check(absi(int(a.outbuf["t_ore"]) - 90) <= 1, "with steady taps it digs 90, got %d" % int(a.outbuf["t_ore"]))
	var alone := x.count(y.outbuf)
	check(alone >= 3 and x.data["busy"] == false, "machines stop when their output is full")
	x.outbuf.clear()
	y.outbuf.clear()
	x.data.erase("helped")
	var made := {x.id: 0, y.id: 0}
	for i in 30:
		if m.can_help(x):
			m.help(x)
		Sim.step(20)
		for o in [x, y]:
			made[o.id] += int(o.outbuf.get("t_bar", 0))
			o.outbuf.clear()
	check(made[x.id] >= 42 and made[x.id] <= 46 and absi(made[y.id] - 30) <= 1, "a machine makes 45 for 30, got %s" % [made])
	for i in 40:
		m.help(a)
	check(Help.left(a) == Help.MOST, "a storm of taps is worth no more than the cap")
	var before := int(a.outbuf["t_ore"])
	Sim.step(61)
	check(not a.data.has("helped") and int(a.outbuf["t_ore"]) - before <= 5, "and it runs out")


func _limits() -> void:
	var s := _miner("t_small", 10)
	Sim.step(60)
	check(int(s.outbuf["t_ore"]) == 2 and not m.can_help(s) and not m.help(s), "a full miner cannot be helped")
	s.data["helped"] = 6.0
	Sim.step(50)
	check(int(s.outbuf["t_ore"]) == 2, "nor does it dig without room")
	var o := World.place("t_oven", O + Vector2i(12, 0), 0, 0, true)
	Sim.step(20)
	check(not m.help(o), "a machine without inputs cannot be helped")
	o.data["helped"] = 6.0
	Sim.step(50)
	check(o.outbuf.is_empty(), "and makes nothing")
	o.inbuf = {"t_ore": 6}
	for i in 100:
		m.help(o)
		Sim.step(2)
	check(o.outbuf == {"t_bar": 3} and o.inbuf.is_empty(), "six ore give three bars, however often it is tapped")
	var plan := World.place("t_oven", O + Vector2i(14, 0))
	plan.built = false
	check(not m.help(plan), "nothing to help at a blueprint")
	check(not m.help(World.place("t_wall", O + Vector2i(16, 0), 0, 0, true)), "or at a wall")


func _saving() -> void:
	var a := World.object_at(O)
	m.help(a)
	m.help(a)
	Sim.step(5)
	var left := Help.left(a)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	check(World.load_dict(saved), "it loads")
	a = World.object_at(O)
	check(absf(Help.left(a) - left) < 0.001 and left > 3.0, "help is saved with the building")
	var before := int(a.outbuf["t_ore"])
	Sim.step(20)
	check(absf(float(a.data["prog"]) + int(a.outbuf["t_ore"]) - before - 1.5) < 1.01, "and goes on after loading")
	Sim.step(40)
	check(not a.data.has("helped"), "until it is used up")


func _hands(main: Node) -> void:
	var a := World.object_at(O)
	a.outbuf.clear()
	Sim.step(1)
	var view: WorldView = main.view
	view.reload()
	view.set_zoom(0.8)
	view.set_focus(Vector2(O))
	hud.select_building(a)
	for i in 5:
		await tree.process_frame
	var bar: Control = hud.card._help
	check(bar.visible and bar._button.size.y >= 88.0 and bar._button.size.x >= 88.0, "the card has a large Help button")
	bar._button.pressed.emit()
	await tree.process_frame
	await tree.process_frame
	check(Help.left(a) > 0.0 and bar._say.text.begins_with("Helped: runs faster for"), "it helps, and says so: " + bar._say.text)
	a.data.erase("helped")
	view.set_focus(Vector2(O))
	await tree.process_frame
	hud.tap(view.cell_to_screen(Vector2(O)))
	check(Help.left(a) > 0.0 and hud.card.building == a, "a second tap on the building helps too")
	hud.select_building(World.object_at(O + Vector2i(16, 0)))
	await tree.process_frame
	check(not bar.visible, "a wall has no Help button")
	hud.tap(view.cell_to_screen(Vector2(O)))
	check(hud.card.building == a, "a first tap selects")
	hud.clear_selection()
