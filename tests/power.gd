extends RefCounted
## Cables and power networks: how cables join and what they refuse, fuel, shortage, batteries, switches, saving, and
## saves from the time of the power poles.

var fails: int = 0
var p: Object
var m: Object
var alerts: Array = []
const Grid := preload("res://src/systems/power/grid.gd")
const Y := 60


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func equal(got: Variant, want: Variant, what: String) -> void:
	var same: bool = is_equal_approx(got, want) if got is float and want is float else got == want
	check(same, "%s: got %s, expected %s" % [what, got, want])


func put(id: String, x: int, y: int = Y) -> Building:
	var b := World.place(id, Vector2i(x, y), 0, 0, true)
	check(b != null, "placed " + id)
	return b


## Cable along a row of cells, from x to x2, or down a column with `down`.
func wire(x: int, x2: int, y: int = Y) -> Array:
	return line(Vector2i(x, y), Vector2i(x2, y))


func line(from: Vector2i, to: Vector2i) -> Array:
	var out: Array = []
	var d := (to - from).sign()
	var c := from
	while true:
		var b := World.place("t_cable", c, maxi(Iso.dir_index(d), 0), 0, true)
		check(b != null, "cable at %s: %s" % [c, World.can_place("t_cable", c)["reason"]])
		out.append(b)
		if c == to:
			return out
		c += d
	return out


## A machine with work for a long time.
func busy(x: int, y: int = Y) -> Building:
	var b := put("t_mach", x, y)
	feed(b)
	return b


func feed(b: Building) -> void:
	World.insert(b, "t_in", 1000)


## Advances time while carrying away what machines make, so that none stalls. Counted in data.made.
func work(n: int) -> void:
	for i in n:
		Sim.step(1)
		for id in World.buildings:
			var b: Building = World.buildings[id]
			b.data["made"] = made(b)
			b.outbuf.clear()


func made(b: Building) -> int:
	return int(b.data.get("made", 0)) + int(b.outbuf.get("t_out", 0))


func _clear() -> void:
	for id in World.buildings.keys():
		World.remove(World.buildings[id], false)
	Sim.step(1)


func run(_main: Node) -> bool:
	Sim.sys("power").use_weather = false
	p = Sim.sys("power")
	m = Sim.sys("machines")
	World.seen.fill(1)
	World.terrain.fill(World.T.GROUND)
	Defs.add_item("t_in", {"name": "Test in", "color": Color.RED})
	Defs.add_item("t_out", {"name": "Test out", "color": Color.RED})
	Defs.add_item("t_coal", {"name": "Coal", "color": Color.BLACK, "shape": "ore"})
	Defs.add_recipe("t_work", {"machine": "t_mach", "in": {"t_in": 1}, "out": {"t_out": 100}, "time": 3.0})
	World.unlocked_recipes["t_work"] = true
	Defs.add_building("t_mach", {"class": "machine", "machine": "t_mach", "capacity": 1000, "power": 10.0})
	Defs.add_building("t_radar", {"class": "radar", "power": 10.0})
	Defs.add_building("t_gen", {"class": "generator", "gen": 20.0, "params": {"fuel": {"t_coal": 4.0}}})
	Defs.add_building("t_sun", {"class": "generator", "gen": 20.0, "params": {"fuel": {}}})
	Defs.add_building("t_bat", {"class": "battery", "params": {"store": 100.0}})
	Defs.add_building("t_cable", {"name": "Cable", "class": "cable", "height": "buried", "rotatable": false, "cost": {"t_in": 1}})
	Defs.add_building("t_pole", {"name": "Junction box", "class": "pole", "height": "low"})
	Defs.add_building("t_switch", {"name": "Switch box", "class": "switch", "height": "low"})
	Defs.add_building("t_belt", {"name": "Belt", "class": "belt", "height": "low", "params": {"speed": 1.0}})
	Defs.add_building("t_pipe", {"name": "Pipe", "class": "pipe", "height": "low"})
	Defs.add_building("t_floor", {"name": "Floor", "class": "foundation", "height": "floor"})
	World.alert.connect(func(kind: String, text: String, _c: Vector2i) -> void:
		if kind == "power": alerts.append(text))
	World.flags.erase("power_grid")
	_clear()
	_before_flag()
	World.flags["power_grid"] = true
	_unconnected()
	_lines()
	_layers()
	_tool(_main)
	_chain()
	_shortage()
	_battery()
	_switch()
	_saving()
	_old_poles()
	World.flags.erase("power_grid")
	return fails == 0


func _before_flag() -> void:
	var a := busy(60)
	var g := put("t_gen", 80)
	g.inv["t_coal"] = 3
	work(30)
	check(a.powered and made(a) == 100, "full speed before the grid exists")
	equal(int(g.inv["t_coal"]), 3, "no fuel burned before the grid exists")
	equal(p.summary()["gen"], 0.0, "empty summary")
	_clear()


func _unconnected() -> void:
	var a := busy(60)
	put("t_sun", 80)
	work(99)
	check(not a.powered, "unconnected machine has no power")
	equal(made(a), 0, "3 s of work at 30% takes 10 s")
	work(1)
	equal(made(a), 100, "done after 10 s")
	check(m.describe(a).ends_with("Low power: running slowly."), "low power words")
	equal(alerts.size(), 0, "no shortage alert for a machine that is merely unconnected")
	World.flags.erase("power_grid")
	work(1)
	check(a.powered, "powered again without the grid flag")
	World.flags["power_grid"] = true
	_clear()


## How cables join, and what they refuse.
func _lines() -> void:
	var sun := put("t_sun", 60)
	var a := busy(66)
	var row := wire(61, 65)
	work(1)
	check(a.powered, "a cable brings power to a machine")
	check(p.describe(a).begins_with("Uses 10 W."), "a machine says what it uses: " + p.describe(a))
	check(p.describe(a).contains("makes 20 W, 1 machine uses 10 W. That is enough."), "and how the network does")
	var lone := busy(66, Y + 1)
	work(1)
	check(not lone.powered, "a machine beside another one gets nothing from it")
	check(p.describe(lone).contains("No cable reaches this."), "no cable words: " + p.describe(lone))
	# Another line right beside the first one stays a line of its own.
	var side := wire(61, 65, Y + 1)
	work(1)
	check(not lone.powered, "a line beside a full one does not join it")
	check(p.grid.shape[side[2].id].size() == 2 and p.grid.shape[row[2].id].size() == 2, "every piece has two joins")
	World.remove(side[0], false)
	var sun2 := put("t_sun", 61, Y + 1)
	work(1)
	check(lone.powered and not is_same(p._net_of[lone.id], p._net_of[a.id]), "two lines side by side are two networks")
	World.remove(row[2], false)
	work(1)
	check(not a.powered, "a gap in the cable cuts it")
	line(Vector2i(63, Y), Vector2i(63, Y))
	work(1)
	check(a.powered, "and closing it brings the power back")
	check(not World.can_place("t_cable", Vector2i(63, Y))["ok"] and World.can_place("t_cable", Vector2i(63, Y))["reason"] == "Cables cannot cross each other.",
		"crossing is refused")
	check(p.is_end(row[1]) == false, "a cable with both ends taken cannot be laid on from")
	var before: int = p._nets.size()
	line(Vector2i(63, Y - 3), Vector2i(63, Y - 1))
	work(1)
	check(p._nets.size() == before + 1, "a cable that ends beside another one does not branch off it")
	check(sun != null and sun2 != null, "both stand")
	_clear()
	# A piece of cable tied to a box on its side, with a machine at its back: a box in the place of the next piece must not
	# make it let go of the first.
	put("t_sun", 60)
	put("t_pole", 61)
	busy(60, Y + 1)
	Grid.lay(Grid.entries([Vector2i(61, Y + 1), Vector2i(62, Y + 1), Vector2i(63, Y + 1)], "t_cable", Vector2i(61, Y), Vector2i(64, Y + 1)), true)
	var end := busy(64, Y + 1)
	work(1)
	check(end.powered, "a cable from the side of a box")
	World.remove(World.buried_at(Vector2i(62, Y + 1)), false)
	put("t_pole", 62, Y + 1)
	work(1)
	check(end.powered, "and with a second box in it")
	_clear()
	# Three lines at a box, and two generators on one network.
	put("t_sun", 60)
	put("t_sun", 65, Y - 4)
	var box := put("t_pole", 65)
	wire(61, 64)
	line(Vector2i(65, Y - 3), Vector2i(65, Y - 1))
	wire(66, 69)
	var m1 := busy(70)
	line(Vector2i(65, Y + 1), Vector2i(65, Y + 3))
	var m2 := busy(65, Y + 4)
	var m3 := busy(64, Y + 1)
	work(2)
	check(m1.powered and m2.powered, "a box joins several lines")
	check(not m3.powered, "a machine beside a passing cable gets nothing")
	equal([p.summary()["gen"], p.summary()["use"]], [40.0, 20.0], "two generators on one network add up")
	check(p.describe(box).contains("2 power plants make 40 W, 2 machines use 20 W."), "the box tells it: " + p.describe(box))
	var m4 := busy(66, Y + 1)
	work(1)
	check(not m4.powered, "corner to corner is not touching")
	World.remove(box, false)
	work(1)
	check(not m1.powered and not m2.powered, "without the box nothing is joined")
	_clear()


## Belts, pipes and floors over a cable, machines not.
func _layers() -> void:
	put("t_sun", 60)
	var a := busy(66)
	wire(61, 65)
	for id in ["t_belt", "t_pipe", "t_floor"]:
		var c := Vector2i(63, Y)
		var cable := World.buried_at(c)
		var top := put(id, 63)
		work(1)
		check(World.buried_at(c) == cable and a.powered, "%s lies over a cable" % id)
		check(World.walk(c) == (World.Walk.FREE if id == "t_floor" else World.Walk.HOP), "and is walked on as ever")
		World.remove(cable, false)
		work(1)
		check(World.buildings.has(top.id) and World.buried_at(c) == null and not a.powered, "the cable can go from under it")
		line(c, c)
		World.remove(top, false)
		work(1)
		check(World.buried_at(c) != null and a.powered, "the cable goes in under a %s, and stays without it" % id)
	check(World.can_place("t_mach", Vector2i(63, Y))["reason"] == "A cable runs here. Take it out first.", "no machine on a cable")
	check(not World.can_place("t_cable", Vector2i(66, Y))["ok"], "no cable under a machine")
	check(World.walk(Vector2i(64, Y)) == World.Walk.FREE, "a cable is in nobody's way")
	_clear()


## Through the tool: laying a line, what it refuses, and a box put into a cable.
func _tool(main: Node) -> void:
	var hud: Control = main.hud
	var sun := put("t_sun", 60)
	var a := busy(68)
	var b := busy(68, Y + 6)
	World.unlock_building("t_cable")
	World.unlock_building("t_pole")
	var store := 200
	Defs.add_building("t_store", {"class": "storage", "capacity": 500})
	put("t_store", 90).inv["t_in"] = store
	hud.start_tool("t_cable")
	hud.tool_tap(sun.cell)
	hud.tool_tap(a.cell)
	check(hud.tool.can_confirm() and hud.tool.preview.size() == 7, "a line from the generator to the machine: " + hud.tool.status()[0])
	hud.tool_confirm()
	for id in World.buildings.keys():
		World.finish(World.buildings[id])
	work(1)
	check(a.powered and not b.powered, "the cable the tool lays works")
	var middle := Vector2i(64, Y)
	hud.tool_tap(middle)
	hud.tool_tap(b.cell)
	check(not hud.tool.can_confirm() and hud.tool.status()[0] == "Cables cannot branch. Put a junction box here.", "no third join: " + hud.tool.status()[0])
	hud.tool_cancel()
	# From one side of the line to the other: there is a way round the machine at its end, but none through the cable.
	hud.tool_tap(Vector2i(64, Y - 2))
	hud.tool_tap(Vector2i(64, Y + 2))
	check(hud.tool.preview.all(func(e: Dictionary) -> bool: return World.buried_at(e["cell"]) == null), "a line goes round another cable, never through it")
	hud.tool_cancel()
	hud.end_tool()
	hud.start_tool("t_pole")
	hud.tool_tap(middle)
	check(hud.tool.can_confirm(), "a box goes into a cable: " + hud.tool.status()[0])
	hud.tool_confirm()
	hud.end_tool()
	work(1)
	check(World.buried_at(middle) == null and World.object_at(middle).cls() == "pole" and a.powered, "and the line goes on through it")
	hud.start_tool("t_cable")
	hud.tool_tap(middle)
	hud.tool_tap(b.cell)
	hud.tool_confirm()
	hud.end_tool()
	for id in World.buildings.keys():
		World.finish(World.buildings[id])
	work(2)
	check(a.powered and b.powered, "from the box a second line runs")
	var belt := put("t_belt", 62)
	hud.start_remove()
	for i in 2:
		hud.tool_tap(belt.cell)
	check(World.buried_at(belt.cell).remove_marked and not belt.remove_marked, "a second tap means the cable below the belt: " + hud.tool.status()[0])
	hud.tool_tap(belt.cell)
	check(not World.buried_at(belt.cell).remove_marked, "a third one leaves it")
	hud.end_tool()
	# The same on a floor: what is on top comes first, and its card leads to the cable.
	var at := belt.cell
	World.remove(belt, false)
	Defs.add_building("t_floor", {"name": "Floor", "class": "foundation", "height": "floor", "rotatable": false})
	var floor_there := World.place("t_floor", at, 0, 0, true)
	check(floor_there != null and hud.building_at(at) == floor_there, "a floor lies above the cable")
	hud.view.focus = Vector2(at)
	var on_screen: Vector2 = hud.get_viewport_rect().size * 0.5
	check(hud.building_under(on_screen) == floor_there, "also under a finger")
	hud.start_remove()
	hud.tool_tap(at, on_screen)
	check(floor_there.remove_marked and not World.buried_at(at).remove_marked, "Remove takes the floor first")
	hud.tool_tap(at, on_screen)
	check(World.buried_at(at).remove_marked and not floor_there.remove_marked, "a second tap means the cable below the floor")
	hud.tool_tap(at, on_screen)
	check(not World.buried_at(at).remove_marked and not floor_there.remove_marked, "a third one leaves both")
	hud.end_tool()
	hud.select_building(floor_there)
	var down: Array = hud.card.find_children("*", "Button", true, false).filter(func(x: Button) -> bool: return x.text == "Cable below" and x.is_visible_in_tree())
	check(down.size() == 1, "the card of a floor offers the cable below")
	if down.size() == 1:
		down[0].pressed.get_connections()[0]["callable"].call()
	check(hud.card.building == World.buried_at(at), "and opens its card")
	hud.clear_selection()
	hud.select_building(World.buried_at(at))
	check(hud.card._title.text == "Cable", "a cable has a card")
	hud.clear_selection()
	_clear()


func _chain() -> void:
	var g := put("t_gen", 60)
	work(1)
	equal(g.wants, {"t_coal": 8}, "generator asks for fuel")
	check(p.describe(g).begins_with("Makes 20 W. Out of fuel, needs coal.\nNo cable leads away from it."), "no fuel words: " + p.describe(g))
	var box := put("t_pole", 62)
	wire(61, 61)
	line(Vector2i(62, Y + 1), Vector2i(62, Y + 2))
	var near := busy(62, Y + 3)
	wire(63, 75)
	var far := busy(76)
	work(20)
	check(not near.powered and not far.powered, "no power without fuel")
	equal(World.insert(g, "t_coal", 9), 8, "takes eight units of fuel")
	work(10)
	check(near.powered, "machine close to the generator")
	check(far.powered, "machine at the end of a long cable")
	equal([p.summary()["gen"], p.summary()["use"]], [20.0, 20.0], "summary")
	var all := "Whole network: 1 power plant makes 20 W, 2 machines use 20 W. That is enough."
	equal(p.describe(g), "Makes 20 W. Burning coal.\n" + all, "generator words")
	equal(p.describe(box), all, "box words")
	# One unit lasts 4 s, so 40 s use 10 units.
	var given := 0
	for i in 40:
		work(10)
		given += World.insert(g, "t_coal", 9)
	equal(given, 10, "fuel burned in 40 s")
	World.remove(World.buried_at(Vector2i(70, Y)), false)
	work(1)
	check(not far.powered and near.powered, "a cut cable leaves its end dark")
	# An idle generator saves its fuel.
	near.inbuf.clear()
	work(50)
	var had := int(g.inv["t_coal"])
	work(200)
	equal(int(g.inv["t_coal"]), had, "no fuel burned while nothing works")
	check(p.describe(g).begins_with("Makes 20 W. Standing by."), "idle generator words")
	_clear()


func _shortage() -> void:
	alerts.clear()
	put("t_sun", 60)
	put("t_pole", 61)
	var box := put("t_pole", 62)
	var ms := [busy(62, Y + 1), busy(63), busy(62, Y - 1)]
	work(99)
	equal([ms[0].powered, ms[1].powered, ms[2].powered], [true, true, false], "the newest machine loses power")
	equal(made(ms[2]), 0, "slow machine not done early")
	work(1)
	equal([made(ms[0]), made(ms[2])], [300, 100], "the slow one does 30% of the work")
	equal(alerts, ["Not enough power. Some machines are running slowly."], "one alert")
	work(300)
	equal(alerts.size(), 1, "no second alert within a minute")
	work(400)
	equal(alerts.size(), 2, "a reminder after a minute")
	World.remove(ms[0], false)
	work(1)
	check(ms[1].powered and ms[2].powered, "enough for the rest")
	check(p.describe(box).ends_with("That is enough."), "and the box says so")
	put("t_sun", 61, Y - 1)
	var r := put("t_radar", 61, Y + 1)
	work(1)
	check(r.powered and p.summary()["use"] == 30.0, "other buildings that draw power count too")
	_clear()


func _battery() -> void:
	var sun := put("t_sun", 60)
	var bat := put("t_bat", 62)
	wire(61, 61)
	work(1)
	work(30)
	equal(p.charge_of(bat), 60.0, "charges with the surplus")
	work(100)
	equal(p.charge_of(bat), 100.0, "stops when full")
	equal(p.summary()["stored"], 100.0, "summary counts stored power")
	World.remove(sun, false)
	wire(63, 63)
	var a := busy(64)
	work(1)
	check(a.powered, "battery carries the machine")
	check(p.describe(bat).begins_with("Stored 100 of 100. Draining.") and p.describe(bat).ends_with("The batteries give the rest."), "battery words: " + p.describe(bat))
	work(50)
	equal(p.charge_of(bat), 50.0, "drains at the rate of use")
	work(60)
	equal(p.charge_of(bat), 0.0, "runs empty")
	check(not a.powered, "no power once it is empty")
	_clear()


func _switch() -> void:
	put("t_sun", 60)
	put("t_pole", 62)
	var sw := put("t_switch", 68)
	put("t_pole", 74)
	wire(61, 61)
	wire(63, 67)
	wire(69, 73)
	var near := busy(62, Y + 1)
	var far := busy(75)
	work(1)
	check(near.powered and far.powered, "a switch that is on joins both sides")
	equal(p.actions(sw), [{"id": "toggle", "label": "Switch off"}], "switch action")
	p.do_action(sw, "toggle")
	work(1)
	check(near.powered and not far.powered, "switching off splits the network")
	equal(p.describe(sw), "Switched off.", "switch words")
	p.do_action(sw, "toggle")
	work(1)
	check(far.powered, "switching on joins it again")
	_clear()


func _saving() -> void:
	var g := put("t_gen", 60)
	work(1)
	World.insert(g, "t_coal", 5)
	var bat := put("t_bat", 62)
	var a := busy(64)
	var lone := busy(80)
	wire(61, 61)
	wire(63, 63)
	# Two lines side by side must still be two after loading.
	wire(90, 95, Y)
	wire(91, 94, Y + 1)
	work(37)
	var ids := [g.id, bat.id, a.id, lone.id]
	var saved: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	work(63)
	var want := [int(g.inv.get("t_coal", 0)), p.charge_of(bat), a.powered, lone.powered, made(a)]
	check(World.load_dict(saved), "save loads")
	work(63)
	var bs := ids.map(func(id: int) -> Building: return World.buildings[id])
	var got := [int(bs[0].inv.get("t_coal", 0)), p.charge_of(bs[1]), bs[2].powered, bs[3].powered, made(bs[2])]
	equal(got[0], want[0], "same fuel after loading")
	check(absf(got[1] - want[1]) <= 10.0, "about the same charge after loading: %s, %s" % [got[1], want[1]])
	equal(got.slice(2), want.slice(2), "same power and output after loading")
	check(alerts.all(func(t: String) -> bool: return not t.contains("laid for you")), "a save of today needs no new cables")
	var pair := [World.buried_at(Vector2i(92, Y)), World.buried_at(Vector2i(92, Y + 1))]
	check(pair[0] != null and pair[1] != null and not is_same(p._net_of[pair[0].id], p._net_of[pair[1].id]), "two lines stay two lines")
	_clear()


## A colony with poles and no cables, as saved before there were any: everything the poles fed has power after loading.
func _old_poles() -> void:
	alerts.clear()
	World.unlocked_buildings.clear()
	World.milestones_done["2.2"] = true
	World.flags["power_grid"] = true
	var g := put("coal_generator", 60)
	var g2 := put("coal_generator", 60, Y + 6)
	for x in [64, 72, 80]:
		put("power_pole", x, Y + 3)
	var users: Array = []
	for x in range(62, 84, 3):
		for y in [Y, Y + 5]:
			users.append(put("smelter", x + 1, y))
	# A belt all along, right where the cables want to go.
	for x in range(62, 86):
		if World.object_at(Vector2i(x, Y + 2)) == null:
			put("belt", x, Y + 2)
	var far := put("smelter", 120)
	Sim.step(5)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	# That time knew nothing of cables.
	saved["systems"]["power"].erase("cables")
	saved["ub"] = ["coal_generator", "power_pole"]
	check(World.load_dict(saved), "the old save loads")
	check(World.is_unlocked("cable"), "cables can be built")
	check(alerts.any(func(t: String) -> bool: return t.contains("laid for you")), "the player is told: %s" % [alerts])
	check(not p.grid_active() or p._grace <= 0.0, "no grace is needed")
	for b in World.of_class("generator"):
		b.inv["coal"] = 8
	Sim.step(11)
	var dark := users.filter(func(b: Building) -> bool: return not World.buildings[b.id].powered)
	equal(dark.size(), 0, "everything the poles fed has power")
	check(is_same(p._net_of[g.id], p._net_of[g2.id]), "both generators are on one network")
	check(not World.buildings[far.id].powered, "what no pole fed is still without")
	var again: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	var n: int = World.buildings.size()
	World.load_dict(again)
	equal(World.buildings.size(), n, "it is done once")
	_clear()
	World.milestones_done.erase("2.2")
