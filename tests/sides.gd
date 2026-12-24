extends RefCounted
## The sides of a building: turning it in place, the words for its sides, lines that snap to its ports, and
## the pads on the ground.

const Sides := preload("res://src/ui/sides.gd")
const Card := preload("res://src/ui/card.gd")
const Common := preload("res://tests/scenarios/ui_common.gd")
const O := Vector2i(150, 150)
var fails: int = 0
var hud: Control
var view: WorldView
var tree: SceneTree


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func clear() -> void:
	hud.end_tool()
	for id in World.buildings.keys():
		World.remove(World.buildings[id], false)


func put(id: String, x: int, y: int, facing: int = 0) -> Building:
	var b := World.place(id, O + Vector2i(x, y), facing, 0, true)
	check(b != null, "%s fits at %d,%d" % [id, x, y])
	return b


static func port(io: String, x: int, y: int, dir: int, kind: String = "belt") -> Dictionary:
	return {"io": io, "kind": kind, "cell": Vector2i(x, y), "dir": dir}


func run(main: Node) -> bool:
	hud = main.hud
	view = main.view
	tree = main.get_tree()
	Sim.sys("crew").astronauts.clear()
	Common.clear_ground()
	World.seen.fill(1)
	view.reload()
	view.set_focus(Vector2(O))
	view.set_zoom(0.8)
	Defs.add_item("t_a", {"shape": "ore", "color": Color.RED})
	Defs.add_item("t_wet", {"shape": "drop", "fluid": true})
	Defs.add_building("t_src", {"class": "t_none", "name": "Smelter", "ports": [port("in", 0, 0, 2), port("out", 0, 0, 0)]})
	Defs.add_building("t_box", {"class": "storage", "name": "Crate", "capacity": 1000, "height": "low", "ports": [port("in", 0, 0, 2)]})
	Defs.add_building("t_long", {"class": "machine", "machine": "t_long", "size": Vector2i(3, 2), "power": 1.0,
		"ports": [port("in", 0, 0, 2), port("in", 0, 1, 2), port("in", 1, 0, 3, "pipe"), port("out", 2, 1, 0)]})
	Defs.add_building("t_rig", {"class": "miner", "size": Vector2i(2, 1), "needs_deposit": ["t_a"], "ports": [port("out", 1, 0, 0)]})
	Defs.add_building("t_fixed", {"class": "deco", "rotatable": false})
	Defs.add_building("t_wall", {"class": "deco"})
	Defs.add_building("t_well", {"class": "t_none", "ports": [port("out", 0, 0, 0, "pipe")]})
	Defs.add_building("t_user", {"class": "tank", "capacity": 50, "ports": [port("in", 0, 0, 2, "pipe")]})
	Defs.add_building("t_under", {"class": "underground", "height": "low", "params": {"speed": 1.0, "range": 4}})
	for c in ["belt", "splitter"]:
		Defs.add_building("t_" + c, {"class": c, "name": c.capitalize(), "height": "low", "params": {"speed": 1.0},
			"ports": [] if c == "belt" else [port("in", 0, 0, 2), port("out", 0, 0, 0), port("out", 0, 0, 3), port("out", 0, 0, 1)]})
	Defs.add_building("t_pipe", {"class": "pipe", "height": "low", "rotatable": false})
	Defs.add_recipe("t_mix", {"machine": "t_long", "in": {"t_wet": 1, "t_a": 1}, "out": {"t_a": 2}, "time": 1.0})
	_square()
	_long()
	_miner()
	_lines_after_turning()
	_words()
	_goods()
	_snapping()
	await _pads()
	await _card()
	clear()
	return fails == 0


# ---------------------------------------------------------------- turning

func _square() -> void:
	clear()
	var b := put("t_src", 0, 0)
	b.outbuf = {"t_a": 3}
	b.data["t_note"] = 7
	var heard: Array = []
	var on_moved := func(x: Building) -> void: heard.append(["moved", x])
	var on_changed := func(x: Building) -> void: heard.append(["changed", x])
	World.building_moved.connect(on_moved)
	World.building_changed.connect(on_changed)
	var id := b.id
	check(World.can_rotate(b)["ok"] and World.rotate(b), "a square building turns")
	World.building_moved.disconnect(on_moved)
	World.building_changed.disconnect(on_changed)
	check(heard == [["moved", b], ["changed", b]], "both signals are sent once")
	check(b.facing == 1 and b.id == id and World.object_at(O) == b and b.outbuf == {"t_a": 3} and b.data["t_note"] == 7, "it keeps its place and contents")
	check(b.ports()[1]["to"] == O + Vector2i(0, 1), "its ports turned with it")
	for i in 3:
		World.rotate(b)
	check(b.facing == 0, "four turns lead back")
	var fixed := put("t_fixed", 3, 0)
	check(not World.can_rotate(fixed)["ok"] and World.can_rotate(fixed)["reason"] != "" and not World.rotate(fixed) and fixed.facing == 0, "some buildings cannot be turned")
	var plan := World.place("t_src", O + Vector2i(5, 0))
	check(World.rotate(plan) and plan.facing == 1 and not plan.built, "a blueprint turns too")


func _long() -> void:
	clear()
	var b := put("t_long", 0, 0)
	b.recipe = "t_mix"
	b.inbuf = {"t_a": 2}
	check(World.rotate(b), "a long building turns where there is room")
	check(b.cell == O and World.object_at(O + Vector2i(1, 2)) == b and World.object_at(O + Vector2i(2, 0)) == null, "the cells it covers are the turned ones")
	check(b.recipe == "t_mix" and b.inbuf == {"t_a": 2}, "recipe and contents are kept")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	check(World.load_dict(saved) and World.object_at(O + Vector2i(1, 2)).facing == 1 and World.object_at(O + Vector2i(2, 0)) == null, "a turned building is saved as it stands")
	view.reload()
	b = World.object_at(O)
	var wall := put("t_wall", 2, 1)
	var r := World.can_rotate(b)
	check(not r["ok"] and r["reason"] != "" and not World.rotate(b), "something in the way keeps it from turning")
	check(b.facing == 1 and World.object_at(O + Vector2i(1, 2)) == b and World.object_at(O + Vector2i(2, 1)) == wall, "and nothing has changed")
	World.remove(wall, false)
	World.terrain[World.idx(O + Vector2i(2, 1))] = World.T.ROUGH
	check(not World.can_rotate(b)["ok"], "rough ground counts as for placing")
	World.terrain[World.idx(O + Vector2i(2, 1))] = World.T.GROUND
	check(World.rotate(b) and b.facing == 2 and World.object_at(O + Vector2i(2, 1)) == b, "with the way clear it turns on")


func _miner() -> void:
	clear()
	for x in 2:
		for y in 2:
			World.deposits[O + Vector2i(x, y)] = {"item": "t_a", "quality": 1, "found": true, "quality_known": true}
	World.deposits.erase(O)
	var b := put("t_rig", 0, 0)
	Sim.step(1)
	check(b.data.get("cell", "") == World.pack(O + Vector2i(1, 0)), "the miner digs beside its corner")
	check(World.rotate(b) and b.data["item"] == "t_a" and b.data["cell"] == World.pack(O + Vector2i(0, 1)), "turned away from it, it digs under its new cells")
	World.deposits.erase(O + Vector2i(1, 0))
	check(not World.can_rotate(b)["ok"], "it does not turn off its deposit")
	World.deposits.clear()


func _flows(src: Building, box: Building) -> bool:
	var before := int(box.inv.get("t_a", 0))
	src.outbuf = {"t_a": 2}
	Sim.step(80)
	return int(box.inv.get("t_a", 0)) >= before + 2


## An item path that worked stops when a piece is turned away and works again once it is back.
func _lines_after_turning() -> void:
	clear()
	var src := put("t_src", 0, 0)
	var belts: Array = []
	for x in range(1, 4):
		belts.append(put("t_belt", x, 0))
	var box := put("t_box", 4, 0)
	check(_flows(src, box), "goods reach the crate")
	for piece: Building in [src, belts[1], box]:
		World.rotate(piece)
		check(not _flows(src, box), "%s turned: nothing arrives" % piece.def["name"])
		for i in 3:
			World.rotate(piece)
		Sim.step(60)
		check(_flows(src, box), "%s turned back: goods arrive again" % piece.def["name"])
	clear()
	src = put("t_src", 0, 0)
	box = put("t_box", 5, 0)
	put("t_under", 1, 0)
	var way_out := put("t_under", 4, 0)
	check(_flows(src, box), "goods pass underground")
	World.rotate(way_out)
	check(not _flows(src, box), "an exit turned away ends the tunnel")
	for i in 3:
		World.rotate(way_out)
	check(_flows(src, box), "and turned back it opens again")
	clear()
	var split := put("t_splitter", 0, 0)
	src = put("t_src", -1, 0)
	box = put("t_box", 1, 0)
	check(_flows(src, box), "a splitter hands on what it gets")
	World.rotate(split)
	src.outbuf = {"t_a": 2}
	Sim.step(40)
	check(int(src.outbuf.get("t_a", 0)) == 2, "turned, it no longer takes from behind")
	clear()
	var well := put("t_well", 0, 0)
	for x in range(1, 3):
		put("t_pipe", x, 0)
	var user := put("t_user", 3, 0)
	well.outbuf = {"t_wet": 2}
	Sim.step(30)
	check(int(user.inv.get("t_wet", 0)) == 2, "water arrives through the pipes")
	World.rotate(well)
	well.outbuf = {"t_wet": 2}
	Sim.step(30)
	check(int(user.inv.get("t_wet", 0)) == 2, "turned away nothing flows")
	for i in 3:
		World.rotate(well)
	Sim.step(30)
	check(int(user.inv.get("t_wet", 0)) == 4, "turned back it flows again")


# ---------------------------------------------------------------- words

func _words() -> void:
	clear()
	for facing in 4:
		var b := put("t_long", 0, 0, facing)
		var ports := b.ports()
		for rot in 4:
			var by_io := {"in": {}, "out": {}}
			for p in ports:
				# What the player sees: which way the port's cell lies from the edge it is on.
				var d := Iso.to_screen(Vector2(p["to"]), rot) - Iso.to_screen(Vector2(p["cell"]), rot)
				var seen := "%s %s" % ["upper" if d.y < 0 else "lower", "left" if d.x < 0 else "right"]
				check(Sides.side(p["dir"], rot) == seen, "facing %d, view %d: %s is %s" % [facing, rot, Sides.side(p["dir"], rot), seen])
				by_io[p["io"]][seen] = true
			for io in by_io:
				var text := Sides.where(ports, io, rot)
				for side in Sides.SIDE:
					check(text.contains(side) == by_io[io].has(side), "facing %d, view %d: %s is \"%s\"" % [facing, rot, io, text])
		World.remove(b, false)
	var one := put("t_src", 0, 0)
	check(Card.side_words(one, 0).map(func(l: Array) -> String: return l[0]) == ["In: upper left side.", "Out: lower right side."], "the card says it in words")
	World.rotate(one)
	check(Card.side_words(one, 0)[1][0] == "Out: lower left side.", "the words follow a turn of the building")
	check(Card.side_words(one, 1)[1][0] == "Out: upper left side.", "and a turn of the view")


func _goods() -> void:
	clear()
	var b := put("t_long", 0, 0)
	check(Sides.goods(b, b.ports()) == [[], [], [], []], "without a recipe nothing is known")
	b.recipe = "t_mix"
	check(Sides.goods(b, b.ports()) == [["t_a"], [], ["t_wet"], ["t_a"]], "inputs go to the ports of their kind in order: %s" % [Sides.goods(b, b.ports())])
	var box := put("t_box", 6, 0)
	check(Sides.goods(box, box.ports()) == [["any"]], "a store takes anything")


# ---------------------------------------------------------------- snapping

func _snapping() -> void:
	clear()
	hud.clear_selection()
	var a := put("t_src", 0, 0)
	var z := put("t_box", 8, 0)
	hud.start_tool("t_belt")
	hud.tool_tap(O + Vector2i(2, 1))
	check(hud.tool.start_port.get("b") == a and hud.tool.start_port["io"] == "out", "a tap near an output snaps to it")
	hud.tool_tap(O + Vector2i(6, -1))
	check(hud.tool.end_port.get("b") == z and not hud.tool.is_reversed(), "a tap near an input snaps to it")
	var line: Array = hud.tool.preview
	check(line.size() == 7 and line[0]["cell"] == a.ports()[1]["to"] and line[-1]["cell"] == z.ports()[0]["to"] and line[-1]["facing"] == 0, "the line joins both ports")
	check(hud.tool.status()[0].begins_with("Belt runs from the smelter to the crate."), "the hint names both: %s" % hud.tool.status()[0])
	hud.tool_cancel()
	hud.tool_tap(O + Vector2i(5, 3))
	check(hud.tool.start_port.is_empty(), "open ground further away stays as it is")
	hud.tool_cancel()
	# From the crate back to the smelter, by a drag.
	hud.tool_tap(z.cell)
	check(hud.tool.start_port.get("io", "") == "in", "a machine without an output offers its input")
	hud.tool.drag(Vector2(O) + Vector2(1.3, 0.8), true)
	check(hud.tool.end_port.get("b") == a and hud.tool.is_reversed(), "from an input the other end looks for an output")
	check(hud.tool.preview[0]["cell"] == O + Vector2i(1, 0) and hud.tool.preview[-1]["cell"] == O + Vector2i(7, 0)
		and hud.tool.preview.all(func(p: Dictionary) -> bool: return p["facing"] == 0), "the line is turned round so goods run out to in")
	check(hud.tool.status()[0].begins_with("Belt runs from the smelter to the crate."), "and the hint says so")
	check(hud.tool_confirm() == 7, "it is placed")
	for id in World.buildings.keys():
		World.finish(World.buildings[id])
	a.outbuf = {"t_a": 3}
	Sim.step(120)
	check(int(z.inv.get("t_a", 0)) == 3, "goods run along it")
	hud.tool_tap(a.cell)
	check(hud.tool.start_port.get("io", "") == "in", "a taken output is not offered again")
	# One cell between two ports, and a corner into a port.
	clear()
	a = put("t_src", 0, 0, 1)
	z = put("t_box", 1, 1)
	hud.start_tool("t_belt")
	hud.tool_tap(a.cell)
	hud.tool_tap(z.cell)
	check(hud.tool.preview.size() == 1 and hud.tool.preview[0]["cell"] == O + Vector2i(0, 1) and hud.tool.preview[0]["facing"] == 0, "a single piece faces the input")
	# Machines with several inputs: the one nearest to the finger.
	clear()
	put("t_src", -6, 0)
	var big := put("t_long", 0, 0)
	hud.start_tool("t_belt")
	hud.tool_tap(O + Vector2i(-6, 0))
	hud.tool_tap(O + Vector2i(0, 1))
	check(hud.tool.end_port.get("b") == big and hud.tool.preview[-1]["cell"] == O + Vector2i(-1, 1), "the nearest input of a big machine is chosen")
	put("t_wall", -1, 1)
	hud.tool.refresh()
	check(hud.tool.end_port["to"] == O + Vector2i(-1, 0), "a port that is walled up is not free")
	hud.end_tool()
	hud.start_tool("t_pipe")
	hud.tool_tap(O + Vector2i(1, -2))
	check(hud.tool.start_port.get("kind", "") == "pipe", "pipes snap to pipe ports only")
	hud.end_tool()


# ---------------------------------------------------------------- pads and the card

func _pads() -> void:
	clear()
	var a := put("t_src", 0, 0)
	var z := put("t_box", 3, 0)
	var pads: RefCounted = view.pads
	check(pads.shows(a, 0) and pads.shows(a, 1) and pads.shows(z, 0), "sides without a belt have pads")
	for i in 5:
		await tree.process_frame
	var drawn := func(b: Building) -> Array: return Array(pads._entries[b.id].open)
	check(drawn.call(a) == [1, 1] and drawn.call(z) == [1] and not pads._index.is_empty(), "and they are drawn")
	put("t_belt", 1, 0)
	var last := World.place("t_belt", O + Vector2i(2, 0))
	check(not pads.shows(a, 1) and pads.shows(z, 0), "a blueprint does not count as a belt")
	World.finish(last)
	check(pads.shows(a, 0) and not pads.shows(a, 1) and not pads.shows(z, 0), "connected sides have none")
	for i in 5:
		await tree.process_frame
	check(drawn.call(a) == [1, 0] and drawn.call(z) == [0], "and the drawn pads go away")
	World.rotate(z)
	for i in 5:
		await tree.process_frame
	check(drawn.call(z) == [1], "turned away from the belt the pad is back")
	var well := put("t_well", 0, 3)
	check(pads.shows(well, 0), "a pipe side has a pad")
	put("t_pipe", 1, 3)
	check(not pads.shows(well, 0), "until a pipe is there")
	view.set_zoom(0.3)
	await tree.process_frame
	var out: Array = []
	pads.collect(out)
	check(out.is_empty(), "from far away no pads are drawn")
	view.set_zoom(0.8)


func _card() -> void:
	clear()
	var b := put("t_long", 0, 0)
	hud.select_building(b)
	await tree.process_frame
	var press := func(text: String) -> bool:
		for c in hud.card._buttons.get_children():
			if c.text == text:
				c.pressed.emit()
				return true
		return false
	check(press.call("Rotate"), "the card has a button to turn it")
	await tree.process_frame
	await tree.process_frame
	check(b.facing == 1 and hud.card.building == b, "it turns the building and the card stays")
	put("t_wall", 2, 0)
	press.call("Rotate")
	await tree.process_frame
	await tree.process_frame
	check(b.facing == 1 and hud.alerts.get_child_count() > 0, "a turn that does not fit is explained")
	var fixed := put("t_fixed", 5, 5)
	hud.select_building(fixed)
	await tree.process_frame
	check(not press.call("Rotate"), "no button where turning is not possible")
	hud.clear_selection()
