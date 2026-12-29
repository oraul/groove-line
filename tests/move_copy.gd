extends RefCounted
## Moving a building: nothing lost, nothing doubled, everything it knew kept, and never to where it does not fit.
## Copying one: the same direction, recipe and filter, at the normal price.

const Depot := preload("res://tests/play/depot.gd")
const Move := preload("res://src/systems/logistics/move.gd")
const O := Vector2i(150, 150)

var fails: int = 0
var hud: Control
var tree: SceneTree
var heard: Array = []


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func run(main: Node) -> bool:
	hud = main.hud
	tree = main.get_tree()
	Sim.running = false
	Sim.sys("crew").astronauts.clear()
	World.terrain.fill(World.T.GROUND)
	World.deposits.clear()
	_clear()
	for i in ["t_a", "t_b", "t_c"]:
		Defs.add_item(i, {"color": Color.RED, "shape": "ingot"})
	Defs.add_recipe("t_make", {"machine": "t_press", "in": {"t_a": 2}, "out": {"t_b": 1}, "time": 2.0})
	Defs.add_recipe("t_other", {"machine": "t_press", "in": {"t_a": 1}, "out": {"t_c": 1}, "time": 2.0})
	for r in ["t_make", "t_other"]:
		World.unlocked_recipes[r] = true
	Defs.add_building("t_press", {"class": "machine", "machine": "t_press", "size": Vector2i(3, 2), "cost": {"t_c": 2}, "capacity": 10,
		"ports": [{"io": "in", "kind": "belt", "cell": Vector2i(0, 0), "dir": 2}]})
	Defs.add_building("t_box", {"class": "storage", "category": "storage", "height": "low", "capacity": 100, "cost": {"t_c": 1}})
	Defs.add_building("t_end", {"class": "storage", "category": "storage", "height": "low", "capacity": 100,
		"ports": [{"io": "in", "kind": "belt", "cell": Vector2i(0, 0), "dir": 2}]})
	Defs.add_building("t_line", {"class": "belt", "category": "belts", "height": "low", "cost": {"t_c": 1}, "params": {"speed": 2.0}})
	Defs.add_building("t_split", {"class": "splitter", "category": "belts", "height": "low", "params": {"speed": 2.0}})
	Defs.add_building("t_floor", {"class": "foundation", "height": "floor"})
	Defs.add_building("t_home", {"class": "habitat", "size": Vector2i(2, 2), "params": {"beds": 2}})
	Defs.add_building("t_drill", {"class": "miner", "size": Vector2i(2, 2), "needs_deposit": ["t_a", "t_b"], "capacity": 10, "params": {"rate": 1.0}})
	Defs.add_building("t_dynamo", {"class": "generator", "gen": 10.0, "params": {"fuel": {"t_a": 30.0}}})
	for id in ["t_press", "t_box", "t_split"]:
		World.unlock_building(id)
	Depot.put(O + Vector2i(20, 20))
	World.building_moved.connect(func(b: Building) -> void: heard.append(["moved", b.id]))
	World.building_changed.connect(func(b: Building) -> void: heard.append(["changed", b.id]))
	_machine()
	_places()
	_others()
	_full_stores()
	_plans()
	_crew()
	_lived_in()
	await _tool()
	await _copy()
	_saving()
	return fails == 0


func _clear() -> void:
	World.seen.fill(1)
	for id in World.buildings.keys():
		if World.buildings.has(id) and World.buildings[id].def_id != "t_depot":
			World.remove(World.buildings[id], false)


## Everything there is of the test's goods, wherever it is: held, on belts, built into things, or being worked on.
func _all_goods() -> Dictionary:
	var out := {}
	var add := func(buf: Dictionary) -> void:
		for k in buf:
			out[k] = int(out.get(k, 0)) + int(buf[k])
	for id in World.buildings:
		var b: Building = World.buildings[id]
		for buf in [b.inv, b.inbuf, b.outbuf, b.delivered]:
			add.call(buf)
		if b.built:
			add.call(b.def["cost"])
		if b.data.get("busy", false):
			add.call(Defs.recipes[b.recipe]["in"])
		for it: Array in b.data.get("items", []):
			add.call({it[0]: 1})
	return out


func _machine() -> void:
	var b := World.place("t_press", O, 1, 0, true)
	Sim.sys("machines").set_recipe(b, "t_make")
	b.inbuf = {"t_a": 7}
	Sim.step(25)
	Sim.sys("machines").help(b)
	var held := [b.inbuf.duplicate(), b.outbuf.duplicate(), b.data.duplicate(true)]
	check(b.data["busy"] and b.outbuf == {"t_b": 1}, "it is in the middle of its work")
	var all := _all_goods()
	var count := World.buildings.size()
	heard.clear()
	var n := Move.apply(b, O + Vector2i(6, 0), 1, 0)
	check(n != null and World.object_at(O + Vector2i(6, 0)) == n and World.object_at(O) == null, "it stands at the new place only")
	check(n.built and n.recipe == "t_make" and n.facing == 1 and [n.inbuf, n.outbuf, n.data] == held, "with its recipe, direction, contents and work")
	check(_all_goods() == all and World.buildings.size() == count, "no goods lost or doubled: %s and %s" % [all, _all_goods()])
	check(heard.has(["moved", n.id]) and heard[-1] == ["changed", n.id], "the systems hear that it moved")
	Sim.step(60)
	check(n.outbuf == {"t_b": 3}, "and it works on: %s" % [n.outbuf])
	# Back and forth, with an overlap, many times.
	all = _all_goods()
	for i in 40:
		n = Move.apply(n, n.cell + (Vector2i(1, 1) if i % 2 == 0 else Vector2i(-1, -1)), i & 3, 0)
		check(n != null, "one step to the side is a move too")
		if n == null:
			return
	check(_all_goods() == all, "forty moves lose nothing")


func _places() -> void:
	_clear()
	var b := World.place("t_press", O, 0, 0, true)
	var w := World.place("t_box", O + Vector2i(5, 0), 0, 0, true)
	w.inv = {"t_a": 9}
	var ids := World.buildings.keys()
	var all := _all_goods()
	check(Move.check(b, O + Vector2i(3, 0), 0, 0)["reason"] == "Something is already here.", "not onto another building")
	check(Move.check(b, O + Vector2i(2, 0), 0, 0)["ok"] and not Move.check(b, O + Vector2i(2, 0), 0, 1)["ok"], "its own cells are free, the air is not")
	World.seen[World.idx(O + Vector2i(0, 9))] = 0
	World.terrain[World.idx(O + Vector2i(-1, 1))] = World.T.ROCK
	for at in [O + Vector2i(3, 0), O + Vector2i(0, 9), O + Vector2i(-1, 0), O + Vector2i(-1, 1), Vector2i(298, 5)]:
		check(Move.apply(b, at, 0, 0) == null, "no move to %s" % at)
	check(World.buildings.keys() == ids and _all_goods() == all and World.object_at(O) == b, "a refused move changes nothing")
	World.terrain.fill(World.T.GROUND)
	World.seen.fill(1)
	# For every place around it the rules are those for a new piece, once the old one is gone.
	var home := World.place("t_home", O + Vector2i(-4, 0), 0, 0, true)
	for c in [Vector2i(1, -1), Vector2i(-1, 2)]:
		World.terrain[World.idx(O + c)] = World.T.ROUGH
	var said := {}
	for y in range(-3, 4):
		for x in range(-5, 7):
			for f in 2:
				said[[x, y, f]] = Move.check(b, O + Vector2i(x, y), f, 0)["ok"]
	World.remove(b, false)
	var wrong := said.keys().filter(func(k: Array) -> bool: return said[k] != World.can_place("t_press", O + Vector2i(k[0], k[1]), k[2], 0)["ok"])
	check(wrong.is_empty(), "the rules agree with those for building: %s" % [wrong])
	World.terrain.fill(World.T.GROUND)
	var door: Dictionary = home.door()
	check(Move.apply(home, door["to"], 0, 0) != null, "its own door is not in its way")
	var pile_at := O + Vector2i(0, 8)
	World.drop_loose("t_b", 5, pile_at)
	all = _all_goods()
	w = Move.apply(w, World.of_class("pile")[0].cell, 0, 0)
	check(w != null and w.inv == {"t_a": 9} and _all_goods() == all, "loose goods make way and stay")


func _others() -> void:
	_clear()
	check(not Move.offers(World.place("t_line", O, 0, 0, true)), "a piece of belt has no Move")
	var hub: Building = World.place("hub", O + Vector2i(-9, -9), 0, 0, true)
	check(not Move.offers(hub) and Move.apply(hub, O + Vector2i(-9, 5), 0, 0) == null, "the hub stays")
	# What rides on a splitter goes with it.
	var s := World.place("t_split", O + Vector2i(1, 0), 0, 0, true)
	World.object_at(O).data["items"] = [["t_a", 0.5, 0, 0.0]]
	Sim.step(8)
	var all := _all_goods()
	check(s.data.get("items", []).size() == 1, "something rides on the splitter")
	s = Move.apply(s, O + Vector2i(1, 3), 0, 0)
	check(s != null and s.data["items"].size() == 1 and _all_goods() == all, "it is still on it after the move")
	World.place("t_end", O + Vector2i(2, 3), 0, 0, true)
	Sim.step(40)
	check(World.object_at(O + Vector2i(2, 3)).inv == {"t_a": 1}, "and rolls on at the new place")
	# A miner looks at the ground it stands on now.
	for c in [[Vector2i(6, 6), "t_a"], [Vector2i(10, 6), "t_b"]]:
		World.deposits[O + c[0]] = {"item": c[1], "quality": 1, "found": true, "quality_known": true}
	var d := World.place("t_drill", O + Vector2i(6, 6), 0, 0, true)
	Sim.step(25)
	check(Move.check(d, O + Vector2i(6, 12), 0, 0)["reason"] == "Must stand on a deposit you have found.", "a miner needs a deposit")
	d = Move.apply(d, O + Vector2i(5, 5), 0, 0)
	check(d != null and d.data["item"] == "t_a" and d.outbuf == {"t_a": 2}, "one step aside it digs the same")
	d = Move.apply(d, O + Vector2i(10, 6), 0, 0)
	Sim.step(25)
	check(d.outbuf.get("t_a", 0) == 2 and d.outbuf.get("t_b", 0) == 2, "on another deposit it digs that, and keeps what it had: %s" % [d.outbuf])
	# Fuel that is burning.
	var g := World.place("t_dynamo", O + Vector2i(-3, 5), 0, 0, true)
	g.inv = {"t_a": 3}
	g.data["burn"] = 12.5
	g.data["fuel"] = "t_a"
	g = Move.apply(g, O + Vector2i(-3, 8), 0, 0)
	check(g.inv == {"t_a": 3} and g.data["burn"] == 12.5, "a generator keeps its fuel")
	# A floor with something on it.
	var f := World.place("t_floor", O + Vector2i(-6, 0), 0, 0, true)
	World.place("t_box", O + Vector2i(-6, 0), 0, 0, true)
	check(Move.can_lift(f)["reason"] == "Something stands on it." and Move.apply(f, O + Vector2i(-7, 0), 0, 0) == null, "a floor in use stays")


## What is in a store does not jump across the map with it.
func _full_stores() -> void:
	const FAR := "Empty it first to move it this far."
	_clear()
	Defs.add_building("t_tank", {"class": "tank", "capacity": 100})
	Defs.add_building("t_table", {"class": "canteen", "capacity": 40, "params": {"stores": true, "accept": ["t_a"]}})
	for id in ["t_box", "t_tank", "t_table"]:
		var b := World.place(id, O, 0, 0, true)
		check(Move.check(b, O + Vector2i(30, 0), 0, 0)["ok"], "an empty one goes anywhere: %s" % id)
		b.inv = {"t_a": 9}
		check(Move.check(b, O + Vector2i(13, 0), 0, 0)["reason"] == FAR and Move.apply(b, O + Vector2i(13, 0), 0, 0) == null, "a full one does not: %s" % id)
		check(Move.check(b, O + Vector2i(0, 12), 0, 0)["ok"], "but as far as the crew carries: %s" % id)
		World.remove(b, false)
	var p := World.place("t_press", O, 0, 0, true)
	p.inbuf = {"t_a": 9}
	check(Move.check(p, O + Vector2i(30, 0), 0, 0)["ok"], "a machine takes its few pieces along")


func _plans() -> void:
	_clear()
	var b := World.place("t_press", O)
	Sim.sys("machines").set_recipe(b, "t_other")
	World.insert(b, "t_c", 1)
	b.progress = 0.0
	var n := Move.apply(b, O + Vector2i(5, 1), 3, 0)
	check(n != null and not n.built and n.wants == {"t_c": 1} and n.delivered == {"t_c": 1} and n.recipe == "t_other", "a plan moves with the parts it has")
	World.insert(n, "t_c", 1)
	check(n.wants.is_empty(), "and takes the rest there")


func _crew() -> void:
	_clear()
	var crew := Sim.sys("crew")
	var home := World.place("t_home", O, 0, 0, true)
	var a: Object = crew.spawn(O + Vector2i(4, 4))
	Sim.step(20)
	check(a.home == home.id, "someone lives there")
	home = Move.apply(home, O + Vector2i(0, 6), 0, 0)
	check(a.home == home.id, "and keeps the bed")
	Sim.step(20)
	check(a.home == home.id, "for good")
	crew.astronauts.clear()


func _tool() -> void:
	_clear()
	var b := World.place("t_press", O, 0, 0, true)
	World.place("t_box", O + Vector2i(8, 0), 0, 0, true)
	hud.select_building(b)
	await tree.process_frame
	check(_labels() == ["Rotate", "Move", "Copy", "Remove"], "the card offers Move and Copy: %s" % [_labels()])
	check(_press("Move"), "Move can be pressed")
	await tree.process_frame
	await tree.process_frame
	check(hud.tool != null and World.object_at(O) == b and hud.tool.cell == O and not hud.tool.can_confirm(), "it starts where the building is")
	hud.tool_move(b.centre() + Vector2(0, 5))
	hud.tool_cancel()
	check(hud.tool == null and World.object_at(O) == b and hud.card.building == b, "cancel leaves it there")
	hud.start_move(b)
	hud.tool_move(Vector2(O + Vector2i(8, 0)))
	check(not hud.tool.ok and hud.tool.status() == ["Something is already here.", "bad"] and hud.tool_confirm() == 0, "a bad place says why")
	hud.tool_move(b.centre() + Vector2(0, 5))
	hud.tool_rotate()
	var at: Vector2i = hud.tool.cell
	check(hud.tool.price().is_empty() and hud.tool_confirm() == 1, "confirm moves it for nothing")
	var n := World.object_at(at)
	check(hud.tool == null and World.object_at(O) == null and n != null and n.built and n.facing == 1 and hud.card.building == n, "turned, and its card is open")
	hud.start_move(n)
	World.remove(n, false)
	hud.refresh()
	check(hud.tool_confirm() == 0, "nothing happens when it is gone meanwhile")
	hud.tool_cancel()
	check(hud.tool == null, "and the tool can be put away")
	hud.select_building(World.place("t_line", O, 0, 0, true))
	await tree.process_frame
	check(not _labels().has("Move") and not _labels().has("Copy"), "a belt has neither")
	hud.select_building(World.place("t_home", O + Vector2i(0, 3), 0, 0, true))
	await tree.process_frame
	check(_labels().has("Move") and not _labels().has("Copy"), "what is not unlocked cannot be copied")
	hud.clear_selection()


func _labels() -> Array:
	return hud.card._buttons.get_children().map(func(c: Node) -> String: return c.text)


func _press(text: String) -> bool:
	for c in hud.card._buttons.get_children():
		if c.text == text:
			c.pressed.emit()
			return true
	return false


func _copy() -> void:
	_clear()
	var b := World.place("t_press", O, 3, 0, true)
	Sim.sys("machines").set_recipe(b, "t_other")
	b.inbuf = {"t_a": 5}
	hud.start_copy(b)
	check(hud.tool.ok and hud.tool.facing == 3 and hud.tool.price() == {"t_c": 2}, "a copy starts where it fits, turned the same way, at the normal price")
	var first: Vector2i = hud.tool.cell
	check(hud.tool_confirm() == 1 and hud.tool != null, "the tool stays")
	hud.tool_move(Vector2(O) + Vector2(12, 0))
	var second: Vector2i = hud.tool.cell
	check(hud.tool_confirm() == 1, "for the next one")
	for c in [first, second]:
		var n := World.object_at(c)
		check(n != null and not n.built and n.recipe == "t_other" and n.facing == 3 and n.wants == {"t_c": 2} and n.inbuf.is_empty(), "a plan with the recipe and nothing inside")
		World.finish(n)
		Sim.step(2)
		check(n.recipe == "t_other", "the recipe is still there when it is built")
	hud.end_tool()
	var box := World.place("t_box", O + Vector2i(0, 8), 0, 0, true)
	World.set_filter(box, ["t_b"])
	hud.start_copy(box)
	first = hud.tool.cell
	hud.tool_confirm()
	hud.end_tool()
	var n := World.object_at(first)
	check(n != null and World.filter_of(n) == ["t_b"], "a store is copied with its filter")
	World.set_filter(n, ["t_a"])
	check(World.filter_of(box) == ["t_b"], "and each has its own")
	for e in [[true, false, true], [false, false, false], [true, true, null]]:
		World.set_belts_only(box, e[0], e[1])
		hud.start_copy(box)
		first = hud.tool.cell
		hud.tool_confirm()
		hud.end_tool()
		check(World.object_at(first).data.get("belts_only") == e[2], "who uses it is copied when the player chose it: %s, %s" % [e, World.object_at(first).data])
	await tree.process_frame


func _saving() -> void:
	_clear()
	var b := World.place("t_press", O, 0, 0, true)
	Sim.sys("machines").set_recipe(b, "t_make")
	b.inbuf = {"t_a": 6}
	Sim.step(5)
	b = Move.apply(b, O + Vector2i(1, 1), 2, 0)
	var all := _all_goods()
	check(World.load_dict(JSON.parse_string(JSON.stringify(World.save_dict()))), "it loads")
	b = World.object_at(O + Vector2i(1, 1))
	check(b != null and b.facing == 2 and b.recipe == "t_make" and _all_goods() == all and World.object_at(O) == null, "a moved building is saved where it is")
	Sim.step(80)
	check(b.outbuf == {"t_b": 3}, "and goes on working")


## People, gear and music move along or come out safely.
func _lived_in() -> void:
	_clear()
	var crew := Sim.sys("crew")
	crew.astronauts.clear()
	var home := World.place("t_home", O, 0, 0, true)
	var a: Object = crew.spawn(O + Vector2i(3, 5))
	a.awake = Sim.DAY * 2.0
	for i in 60:
		Sim.step(10)
		if a.inside == home.id:
			break
	check(a.inside == home.id, "someone sleeps inside")
	home = Move.apply(home, O + Vector2i(0, 12), 0, 0)
	check(home != null and a.inside == 0 and a.home == home.id, "they stand outside and keep the bed")
	check(World.object_at(Vector2i(a.pos.round())) == null, "on open ground: %s" % a.pos)
	for i in 60:
		Sim.step(10)
		if a.inside == home.id:
			break
	check(a.inside == home.id and crew.residents(home) == [a], "and find the way to the new place")
	crew.astronauts.clear()
	_gear()
	_music()


func _gear() -> void:
	_clear()
	var crew := Sim.sys("crew")
	Defs.add_building("t_locker", {"class": "storage", "category": "storage", "height": "low", "capacity": 30, "params": {"gear": true, "accept": ["carry_frame", "tool_belt"]}})
	var l := World.place("t_locker", O, 0, 0, true)
	l.inv = {"carry_frame": 2}
	var a: Object = crew.spawn(O + Vector2i(8, 0))
	a.awake = 0.0
	crew.gear.lock(a, "pack", "carry_frame")
	for i in 20:
		Sim.step(1)
		if a.job.get("kind", "") == "gear":
			break
	check(a.job.get("kind", "") == "gear", "someone is on the way to the locker")
	l = Move.apply(l, O + Vector2i(0, 6), 0, 0)
	check(l != null and l.inv == {"carry_frame": 2} and crew.gear.lockers().keys() == [l.id], "a moved locker keeps its gear and is the locker")
	for i in 40:
		Sim.step(10)
		if a.gear.has("pack"):
			break
	check(a.gear.get("pack", "") == "carry_frame" and l.inv == {"carry_frame": 1}, "they fetch it at the new place, once: %s %s" % [a.gear, l.inv])
	crew.astronauts.clear()


func _music() -> void:
	_clear()
	var crew := Sim.sys("crew")
	var band := Sim.sys("band")
	if band == null:
		return
	Defs.add_building("t_ring", {"class": "music_spot", "height": "low", "size": Vector2i(2, 2), "params": {"players": 4, "radius": 5}})
	var b := World.place("t_ring", O, 0, 0, true)
	for i in 3:
		var a: Object = crew.spawn(O + Vector2i(4, i))
		a.awake = 0.0
		a.owns = {"item": "bell", "day": 1}
	var name: String = b.data["name"]
	band.sessions.shipped = -1
	check(band.sessions.start("called", b), "an evening begins: %s" % band.sessions.block())
	hud.select_building(b)
	hud.start_move(b)
	check(hud.tool == null, "the place is not picked up while they come together")
	check(not Move.can_lift(b)["ok"] and Move.apply(b, O + Vector2i(0, 8), 0, 0) == null and band.sessions.on(), "nor moved, and the evening goes on")
	Sim.step(200)
	check(band.sessions.playing() and not Move.can_lift(b)["ok"], "nor while they play")
	band.sessions.finish(true)
	b = Move.apply(b, O + Vector2i(0, 8), 0, 0)
	check(b != null and b.data["name"] == name and band.spots.keys() == [b.id] and band.best_spot() == b, "afterwards it moves with its name")
	Sim.step(20)
	band.sessions.called_at = -1e6
	check(band.sessions.start("called", b), "and they play there")
	# Whatever takes it away, nobody stays seated.
	Sim.step(200)
	World.remove(b, false)
	Sim.step(5)
	check(not band.sessions.on() and crew.astronauts.all(func(a: Object) -> bool: return a.pose == ""), "without the place the evening is over and everyone gets up")
	hud.clear_selection()
	crew.astronauts.clear()
