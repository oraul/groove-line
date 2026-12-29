extends RefCounted
## Bringing power to machines without work for the player: "Connect power", a cable that ends on another one, what the coach
## says when some machine cannot be reached, how long all that may take, and old saves with switches.

const Grid := preload("res://src/systems/power/grid.gd")
const Seeker := preload("res://src/systems/power/seeker.gd")
const Y := 60

var fails: int = 0
var p: Object
var hud: Control
var coach: Object
var store: Building
var said: Array = []


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func put(id: String, x: int, y: int = Y, instant: bool = true) -> Building:
	var b := World.place(id, Vector2i(x, y), 0, 0, instant)
	check(b != null, "placed %s at %d, %d: %s" % [id, x, y, World.can_place(id, Vector2i(x, y))["reason"]])
	return b


func wire(from: Vector2i, to: Vector2i) -> void:
	var c := from
	while true:
		check(World.place("t_cable", c, maxi(Iso.dir_index((to - from).sign()), 0), 0, true) != null, "cable at %s" % c)
		if c == to:
			return
		c += (to - from).sign()


func clear() -> void:
	hud.end_tool()
	hud.clear_selection()
	p._grace = 0.0
	for id in World.buildings.keys():
		World.remove(World.buildings[id], false)
	World.terrain.fill(World.T.GROUND)
	store = put("t_store", 20, 20)
	store.inv = {"t_ingot": 400, "t_rod": 100}
	Sim.step(1)


func finish_all() -> void:
	for id in World.buildings.keys():
		if World.buildings.has(id):
			World.finish(World.buildings[id])
	Sim.step(11)


## Walls on every free cell of the rim of a rectangle.
func wall(r: Rect2i) -> void:
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			var c := Vector2i(x, y)
			if x == r.position.x or y == r.position.y or x == r.end.x - 1 or y == r.end.y - 1:
				put("t_wall", c.x, c.y)


func labels(b: Building) -> Array:
	return p.actions(b).map(func(a: Dictionary) -> String: return a["label"])


func run(main: Node) -> bool:
	hud = main.hud
	p = Sim.sys("power")
	coach = Sim.sys("coach")
	p.use_weather = false
	World.seen.fill(1)
	World.deposits.clear()
	Defs.add_item("t_ingot", {"name": "Test ingot", "color": Color.RED})
	Defs.add_item("t_rod", {"name": "Test rod", "color": Color.RED})
	Defs.add_building("t_mach", {"name": "Test mill", "class": "machine", "machine": "t_mach", "power": 4.0})
	Defs.add_building("t_sun", {"name": "Test panel", "class": "generator", "gen": 40.0, "params": {"fuel": {}}})
	Defs.add_building("t_cable", {"name": "Cable", "class": "cable", "height": "buried", "rotatable": false, "cost": {"t_ingot": 1}})
	Defs.add_building("t_pole", {"name": "Junction box", "class": "pole", "height": "low", "cost": {"t_rod": 2}})
	Defs.add_building("t_store", {"name": "Test store", "class": "storage", "capacity": 2000})
	Defs.add_building("t_wall", {"name": "Test wall", "class": "deco"})
	Defs.add_building("t_belt", {"name": "Belt", "class": "belt", "height": "low", "params": {"speed": 1.0}})
	World.alert.connect(func(kind: String, text: String, _c: Vector2i) -> void:
		if kind == "power": said.append(text))
	World.flags["power_grid"] = true
	p._grace = 0.0
	World.unlocked_buildings.clear()
	for id in ["t_cable", "t_pole"]:
		World.unlock_building(id)
	clear()
	_same_rules()
	await _connect(main)
	_connect_short()
	_connect_all()
	_no_way()
	_from_generator()
	_onto_cable()
	_boxes()
	_moving()
	_coach()
	_times()
	_finishing()
	_old_switches()
	_old_large()
	World.flags.erase("power_grid")
	return fails == 0


## The search has its own quick look at a cell. It must say what World says.
func _same_rules() -> void:
	put("t_mach", 60)
	put("t_belt", 62)
	wire(Vector2i(64, Y), Vector2i(66, Y))
	put("t_belt", 65)
	World.terrain[World.idx(Vector2i(68, Y))] = World.T.ROCK
	World.terrain[World.idx(Vector2i(69, Y))] = World.T.CLIFF
	World.terrain[World.idx(Vector2i(70, Y))] = World.T.ROUGH
	World.terrain[World.idx(Vector2i(71, Y))] = World.T.PIT
	World.seen[World.idx(Vector2i(72, Y))] = 0
	for x in range(58, 75):
		var c := Vector2i(x, Y)
		check(Seeker.may_lie(c) == World.can_place("t_cable", c)["ok"], "the same rules at %s" % c)
	World.seen.fill(1)
	clear()


## One tap on the card, one to confirm.
func _connect(main: Node) -> void:
	put("t_sun", 60)
	var a := put("t_mach", 68)
	wire(Vector2i(61, Y), Vector2i(67, Y))
	var b := put("t_mach", 64, Y + 5)
	Sim.step(1)
	check(labels(a) == [], "a machine with power has nothing to connect: %s" % [labels(a)])
	check(labels(b) == ["Connect power"], "a dark one has: %s" % [labels(b)])
	hud.select_building(b)
	check(hud.card._offers.visible and hud.card._offers.get_child(0).text == "Connect power", "the card has the button")
	hud.card._offers.get_child(0).pressed.emit()
	await main.get_tree().process_frame
	check(hud.tool != null and hud.tool.mode == "connect", "it shows the way")
	var say: Array = hud.tool.status()
	check(say == ["4 cables and 1 junction box: 4 test ingots and 2 test rods. Confirm to build.", "ok"], "and what it costs: %s" % [say])
	check(hud.tool.price() == {"t_ingot": 4, "t_rod": 2}, "the price: %s" % hud.tool.price())
	check(hud._tool_buttons.get_children().any(func(x: Node) -> bool: return x.get_meta("role") == "confirm" and not x.disabled), "Confirm is there")
	check(World.of_class("pole", false).is_empty(), "nothing is laid yet")
	check(hud.tool_confirm() == 5, "one more tap lays it")
	check(hud.tool == null and hud.card.building == b, "and the card is back")
	check(labels(b) == [], "with nothing left to connect")
	check(p.describe(b).contains("A cable is on its way."), "it says so: " + p.describe(b))
	check(a.powered, "the first machine keeps its power")
	finish_all()
	check(a.powered and b.powered, "both have power")
	# Right beside a box no cable is needed, and past a cable a box is all it takes.
	var box: Building = World.of_class("pole")[0]
	var c := put("t_mach", box.cell.x + 1 if World.object_at(box.cell + Vector2i(1, 0)) == null else box.cell.x - 1, box.cell.y - 1)
	Sim.step(1)
	hud.start_connect([c])
	check(hud.tool.way["plan"].cables() == 0 and hud.tool.way["plan"].boxes() == 1 and hud.tool.status()[0].begins_with("1 junction box: 2 test rods."), "a box alone will do: %s" % hud.tool.status()[0])
	hud.tool_tap(hud.tool.way["plan"].steps[0]["box"])
	finish_all()
	check(c.powered and a.powered and b.powered, "a tap on what is shown confirms too")
	check(p.describe(c).contains("no cable needed"), "fed by the box beside it: " + p.describe(c))
	clear()


## Without the parts it is planned all the same, and nobody loses power meanwhile.
func _connect_short() -> void:
	put("t_sun", 60)
	var a := put("t_mach", 68)
	wire(Vector2i(61, Y), Vector2i(67, Y))
	var b := put("t_mach", 64, Y + 5)
	store.inv = {"t_ingot": 1}
	Sim.step(11)
	hud.start_connect([b])
	check(hud.tool.can_confirm() and hud.tool.status()[0].contains("Still missing: 3 test ingots and 2 test rods."), "it says what is missing: " + hud.tool.status()[0])
	hud.tool_confirm()
	var box: Building = World.of_class("pole", false)[0]
	check(not box.built and int(box.wants.get("t_rod", 0)) == 2, "the box waits for its parts")
	Sim.step(11)
	check(a.powered and not b.powered, "the old line goes on through the planned box")
	for k in World.of_class("cable", false):
		World.finish(k)
	Sim.step(11)
	check(a.powered and not b.powered, "the new one waits for it")
	# The same after loading.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	World.load_dict(saved.duplicate(true))
	Sim.step(11)
	check(World.buildings[a.id].powered and not World.buildings[b.id].powered, "loaded as it was")
	var there := Vector2i(box.cell)
	box = World.buildings[box.id]
	var before := World.stock("t_ingot")
	World.finish(box)
	Sim.step(11)
	check(World.buildings[a.id].powered and World.buildings[b.id].powered, "the box joins all three")
	check(World.stock("t_ingot") == before + 1 and not box.data.has("keeps"), "and the cable it replaced comes back")
	# Given up before it stood, the cable is back.
	World.load_dict(saved)
	Sim.step(1)
	World.mark_remove(World.object_at(there))
	p.grid.put_back(there, saved["buildings"].filter(func(e: Dictionary) -> bool: return e["id"] == box.id)[0]["data"]["keeps"])
	Sim.step(11)
	check(World.buried_at(there) != null and World.buildings[a.id].powered and not World.buildings[b.id].powered, "a plan that is dropped leaves the old cable")
	store = World.of_class("storage")[0]
	clear()


func _connect_all() -> void:
	put("t_sun", 60)
	var dark: Array = []
	for at in [Vector2i(70, Y), Vector2i(70, Y + 6), Vector2i(64, Y - 7), Vector2i(75, Y - 3), Vector2i(58, Y + 8), Vector2i(66, Y + 12), Vector2i(80, Y + 4)]:
		dark.append(put("t_mach", at.x, at.y))
	Sim.step(11)
	check(labels(dark[3]) == ["Connect power", "Connect all (7)"], "several dark ones: %s" % [labels(dark[3])])
	p.do_action(dark[3], "connect_all")
	check(hud.tool != null and hud.tool.status()[0].begins_with("7 buildings need "), "all at once: " + (hud.tool.status()[0] if hud.tool != null else "no tool"))
	var plan: Object = hud.tool.way["plan"]
	var been := {}
	for s in plan.steps:
		for c in s["path"]:
			check(not been.has(c), "no cable crosses another, at %s" % c)
			been[c] = true
	check(hud.tool_confirm() == plan.cables() + plan.boxes(), "all of it is laid")
	finish_all()
	check(dark.all(func(b: Building) -> bool: return b.powered), "and all have power")
	check(p.unserved().is_empty(), "none is left")
	# One that nobody can reach does not keep the others dark.
	wall(Rect2i(90, Y - 1, 3, 3))
	var shut := put("t_mach", 91)
	var free := put("t_mach", 95)
	hud.start_connect([shut, free])
	check(hud.tool.status()[0].begins_with("1 building needs ") and hud.tool.status()[0].contains("1 cannot be reached."), "it says how many: " + hud.tool.status()[0])
	hud.tool_confirm()
	finish_all()
	check(free.powered and not shut.powered, "the rest is served")
	clear()


func _no_way() -> void:
	var a := put("t_mach", 70)
	check(p.plan_connect([a])["reason"] == "There is no power plant yet. Build one first.", "no power plant: " + p.plan_connect([a])["reason"])
	var sun := put("t_sun", 60)
	wall(Rect2i(69, Y - 1, 3, 3))
	check(p.plan_connect([a])["reason"].contains("test mill is closed in"), "walled in: " + p.plan_connect([a])["reason"])
	hud.start_connect([a])
	check(hud.tool == null, "nothing to confirm then")
	World.remove(World.object_at(Vector2i(71, Y)), false)
	check(p.plan_connect([a])["reason"] == "", "a gap is enough")
	wall(Rect2i(58, Y - 2, 5, 5))
	check(p.plan_connect([a])["reason"].begins_with("The power plant is closed in"), "the power plant is: " + p.plan_connect([a])["reason"])
	check(sun != null, "it stands")
	clear()


func _from_generator() -> void:
	var a := put("t_mach", 70)
	var sun := put("t_sun", 60)
	put("t_mach", 90)
	Sim.step(1)
	check(labels(sun)[0] == "Connect power", "a generator that serves nobody: %s" % [labels(sun)])
	p.do_action(sun, "connect")
	hud.tool_confirm()
	finish_all()
	check(a.powered, "goes to the nearest machine")
	check(labels(sun) == [], "and has served its purpose")
	var second := put("t_sun", 60, Y + 5)
	check(labels(second)[0] == "Connect power", "a second one too")
	p.do_action(second, "connect")
	hud.tool_confirm()
	finish_all()
	check(is_same(p._net_of[sun.id], p._net_of[second.id]), "it joins the network that is there")
	# What the player switched off is left alone.
	Defs.add_building("t_switch", {"name": "Switch box", "class": "switch", "height": "low"})
	clear()
	put("t_sun", 60)
	var sw := put("t_switch", 62)
	wire(Vector2i(61, Y), Vector2i(61, Y))
	wire(Vector2i(63, Y), Vector2i(65, Y))
	a = put("t_mach", 66)
	Sim.step(1)
	check(a.powered, "through the switch")
	p.set_on(sw, false)
	Sim.step(11)
	check(not a.powered and labels(a) == [] and p.unserved().is_empty(), "switched off is no reason to lay a cable")
	check(p.describe(a).contains("Its switch box is off."), "the card says why: " + p.describe(a))
	clear()


## Dragged onto the middle of another cable, with the box in the preview.
func _onto_cable() -> void:
	put("t_sun", 60)
	var a := put("t_mach", 68)
	wire(Vector2i(61, Y), Vector2i(67, Y))
	var b := put("t_mach", 64, Y + 5)
	Sim.step(1)
	var middle := Vector2i(64, Y)
	hud.start_tool("t_cable")
	hud.tool_tap(b.cell)
	hud.tool_tap(middle)
	check(hud.tool.can_confirm() and hud.tool.split == middle, "it may end there: " + hud.tool.status()[0])
	check(hud.tool.status()[0] == "Cable from the test mill to a new junction box. 4 pieces. Confirm to build.", "and says what comes there: " + hud.tool.status()[0])
	check(hud.tool.price() == {"t_ingot": 4, "t_rod": 2}, "with the box in the price: %s" % hud.tool.price())
	hud.tool_confirm()
	check(World.object_at(middle) != null and World.object_at(middle).cls() == "pole", "the box is there")
	hud.end_tool()
	finish_all()
	check(a.powered and b.powered, "both have power")
	# Without the parts the box is a plan, and Undo brings the cable back.
	var c := put("t_mach", 66, Y - 5)
	store.inv = {"t_ingot": 9}
	hud.start_tool("t_cable")
	hud.tool_tap(c.cell)
	hud.tool_tap(Vector2i(66, Y))
	hud.tool_confirm()
	Sim.step(11)
	check(World.object_at(Vector2i(66, Y)) != null and not World.object_at(Vector2i(66, Y)).built and a.powered, "planned, with the power on")
	# Under a belt there is no room for a box.
	put("t_belt", 62)
	hud.tool_tap(c.cell)
	hud.tool_tap(Vector2i(62, Y))
	check(not hud.tool.can_confirm() and hud.tool.status()[0].begins_with("Something lies above the cable"), "not under a belt: " + hud.tool.status()[0])
	hud.tool_cancel()
	hud.end_tool()
	clear()


func _boxes() -> void:
	var text: String = Defs.buildings["power_pole"]["desc"]
	check(text.contains("beside it needs no cable"), "Build says what a box does: " + text)


func _moving() -> void:
	put("t_sun", 60)
	var a := put("t_mach", 66)
	wire(Vector2i(61, Y), Vector2i(65, Y))
	Sim.step(1)
	hud.start_move(a)
	hud.tool_move(Vector2(70, Y + 4))
	check(hud.tool.status()[0] == "It fits here. Confirm to move it. It will need a new cable.", "moving cuts the cable: " + hud.tool.status()[0])
	hud.tool_confirm()
	var b: Building = hud.card.building
	check(b != null and b.cell == Vector2i(70, Y + 4) and labels(b) == ["Connect power"], "and the card offers a new one")
	hud.start_connect([b])
	hud.tool_confirm()
	finish_all()
	check(b.powered, "which works")
	hud.start_move(put("t_mach", 80))
	hud.tool_move(Vector2(82, Y))
	check(not hud.tool.status()[0].contains("cable"), "nothing of the kind without one")
	clear()


## A machine that no cable can reach is not the only thing the guide has to say.
func _coach() -> void:
	var sun := put("t_sun", 60)
	wall(Rect2i(63, Y - 1, 3, 3))
	var shut := put("t_mach", 64)
	var free := put("t_mach", 80)
	coach._facts.refresh()
	var s := _step()
	check(s["id"] == "cable:%d" % free.id and s["ends"] == [sun.cell, free.cell], "the next one gets its cable: %s %s" % [s["id"], s["text"]])
	check(s["text"].contains("Connect power"), "and the guide knows the button: " + s["text"])
	hud.start_connect([free])
	hud.tool_confirm()
	finish_all()
	s = _step()
	check(s["id"] == "nocable:%d" % shut.id and s["blocked"], "only then there is no way: %s" % s["id"])
	World.remove(World.object_at(Vector2i(65, Y)), false)
	s = _step()
	check(not s["blocked"], "until something next to it goes: %s" % s["id"])
	clear()


## What the guide says once it has had time to look.
func _step() -> Dictionary:
	coach._facts.refresh()
	var s := {}
	for i in 40:
		s = coach._cables.next()
		if not s["id"].begins_with("seek:"):
			break
	return s


static func ms(from: int) -> float:
	return (Time.get_ticks_usec() - from) / 1000.0


## How long the guide takes, in cells looked at, which is the same on every machine, and in time with room to spare.
func _times() -> void:
	for what in ["50 cells", "80 cells", "a closed in generator", "no way at all"]:
		var far := 80 if what == "80 cells" else 50
		put("t_sun", 100, 100)
		var b := put("t_mach", 100 + far, 110)
		if what == "a closed in generator":
			wall(Rect2i(98, 98, 5, 5))
		elif what == "no way at all":
			for y in World.H:
				World.terrain[World.idx(Vector2i(125, y))] = World.T.ROCK
		p.unserved()
		var worst := 0.0
		var all := 0.0
		var most := 0
		var calls := 0
		var e := {}
		while calls < 200 and e.get("state", "looking") == "looking":
			calls += 1
			coach._cables._budget = coach._cables.A_CALL
			var t := Time.get_ticks_usec()
			var before: int = e["seeker"].visits if e.has("seeker") else 0
			e = coach._cables._look(p, b)
			worst = maxf(worst, ms(t))
			all += ms(t)
			if e.has("seeker"):
				most = maxi(most, e["seeker"].visits - before)
		check(e["state"] == ("found" if what.ends_with("cells") else "none"), "%s: %s" % [what, e["state"]])
		check(most <= coach._cables.A_CALL, "%s: at most %d cells in one call" % [what, most])
		check(worst < 40.0, "%s: %.1f ms in one call" % [what, worst])
		# Other buildings far away do not make it start again.
		var again := 0.0
		for i in 10:
			put("t_wall", 200 + i, 250)
			var t := Time.get_ticks_usec()
			var same: Dictionary = coach._cables._look(p, b)
			again = maxf(again, ms(t))
			check(is_same(same, e), "%s: the answer is kept" % what)
		print("  %s: %d calls, %.1f ms the longest, %.1f ms in all, %.2f ms when something else is built" % [what, calls, worst, all, again])
		clear()


## The crew finishing one piece after another: the networks are worked out once a second at most.
func _finishing() -> void:
	put("t_sun", 60)
	var a := put("t_mach", 122)
	var line: Array = Sim.sys("belts").plan_route("t_cable", Vector2i(60, Y), a.cell, 0)
	var pieces: Array = p.lay(line)
	check(pieces.size() == 61, "a long line")
	Sim.step(11)
	var times := 0
	var last: float = p._rebuilt_at
	for b in pieces:
		World.finish(b)
		for i in 2:
			Sim.step(1)
			p.summary()
			if p._rebuilt_at != last:
				times += 1
				last = p._rebuilt_at
	check(times <= 14, "%d times in %d pieces and 12 seconds" % [times, pieces.size()])
	Sim.step(11)
	check(a.powered, "and the end of it has power within a second")
	clear()


# ---------------------------------------------------------------- old saves

func _reload_old() -> void:
	Sim.step(3)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	saved["systems"]["power"].erase("cables")
	said.clear()
	check(World.load_dict(saved), "the old save loads")


## Poles on one side, and behind each switch box more of them.
func _old_switches() -> void:
	World.milestones_done["2.2"] = true
	put("solar_panel", 100, 100)
	put("power_pole", 103, 100)
	var near := put("smelter", 105, 101)
	var on := put("power_switch", 110, 100)
	put("power_pole", 117, 100)
	var lit := [put("smelter", 119, 98), put("smelter", 119, 102)]
	var off := put("power_switch", 103, 107)
	off.data["on"] = false
	put("power_pole", 103, 114)
	var dark := [put("smelter", 105, 115), put("smelter", 100, 115)]
	var plan := put("smelter", 105, 97, false)
	var beside := put("smelter", 111, 103)
	_reload_old()
	Sim.step(30)
	check(p.grid_active(), "all is laid")
	check(said.any(func(t: String) -> bool: return t.contains("laid for you") and not t.contains("could not")), "and nothing is missing: %s" % [said])
	var b := func(x: Building) -> Building: return World.buildings[x.id]
	check(World.of_class("pole").all(func(x: Building) -> bool: return x.data.is_empty()), "boxes only where a cable splits")
	check(near.id in World.buildings and b.call(near).powered and lit.all(func(x: Building) -> bool: return b.call(x).powered) and b.call(beside).powered, "what had power has it")
	check(dark.all(func(x: Building) -> bool: return not b.call(x).powered and p.switched_off(b.call(x))), "what was off is off, with a cable")
	check(p.grid.planned()["of"].get(plan.id, {}).get("gens", []).size() == 1, "the plan has a cable")
	p.set_on(b.call(on), false)
	p.set_on(b.call(off), true)
	Sim.step(11)
	check(lit.all(func(x: Building) -> bool: return not b.call(x).powered) and b.call(near).powered, "the switch still turns its side off")
	check(dark.all(func(x: Building) -> bool: return b.call(x).powered), "and the other one turns its side on")
	clear()
	# What cannot be reached is counted, also behind a switch that is off.
	put("solar_panel", 100, 100)
	put("power_pole", 103, 100)
	put("smelter", 105, 101)
	var shut := put("smelter", 100, 103)
	wall(Rect2i(shut.cell - Vector2i.ONE, shut.size() + Vector2i(2, 2)))
	off = put("power_switch", 108, 98)
	off.data["on"] = false
	var behind := put("smelter", 110, 95)
	wall(Rect2i(behind.cell - Vector2i.ONE, behind.size() + Vector2i(2, 2)))
	_reload_old()
	Sim.step(60)
	check(said.any(func(t: String) -> bool: return t.contains("2 machines could not be reached. Use Connect power on them.")), "it counts them: %s" % [said])
	clear()


## A large colony: no single step takes long, it may be saved in between, and everything has power until it is done.
func _old_large() -> void:
	var users: Array = []
	for gx in 3:
		for x in 12:
			for y in 5:
				var o := Vector2i(40 + gx * 60 + x * 4, 60 + y * 6)
				users.append(put("smelter", o.x, o.y))
				if x % 2 == 0:
					put("power_pole", o.x + 3, o.y + 3)
		put("coal_generator", 44 + gx * 60, 62)
	for g in World.of_class("generator"):
		g.inv["coal"] = 8
	Sim.step(1)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	var t := Time.get_ticks_usec()
	World.load_dict(saved.duplicate(true))
	var plain := ms(t)
	saved["systems"]["power"].erase("cables")
	said.clear()
	t = Time.get_ticks_usec()
	World.load_dict(saved)
	var load_time := ms(t)
	check(said.size() == 1 and said[0].contains("Laying cables") and not p.grid_active(), "it takes a moment: %s" % [said])
	check(not World.save_dict()["systems"]["power"]["cables"], "saved now, it starts again next time")
	var steps := 0
	var worst := 0.0
	var all := 0.0
	var again := false
	while p._job != null and steps < 1000:
		if p._job.laid == 40 and not again:
			again = true
			# Saved in the middle of it, and read in again.
			World.load_dict(JSON.parse_string(JSON.stringify(World.save_dict())))
		t = Time.get_ticks_usec()
		p._process(0.02)
		worst = maxf(worst, ms(t))
		all += ms(t)
		steps += 1
	print("  an old save with %d buildings: loading takes %.0f ms instead of %.0f, then %d frames, the longest %.0f ms, %.0f in all" % [saved["buildings"].size(), load_time, plain, steps, worst, all])
	check(worst < 400.0, "%.0f ms in one frame" % worst)
	Sim.step(11)
	check(users.all(func(b: Building) -> bool: return p._net_of.has(b.id)), "everything has a cable")
	clear()
	World.milestones_done.erase("2.2")
