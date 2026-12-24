extends RefCounted
## Power networks: reach, fuel, shortage, batteries, switches, saving.

var fails: int = 0
var p: Object
var m: Object
var alerts: Array = []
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
	Defs.add_building("t_pole", {"class": "pole", "params": {"range": 2, "link": 6}})
	Defs.add_building("t_switch", {"class": "switch", "params": {"range": 2, "link": 6}})
	World.alert.connect(func(kind: String, text: String, _c: Vector2i) -> void:
		if kind == "power": alerts.append(text))
	World.flags.erase("power_grid")
	_clear()
	_before_flag()
	World.flags["power_grid"] = true
	_unconnected()
	_chain()
	_shortage()
	_battery()
	_switch()
	_saving()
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


func _chain() -> void:
	var g := put("t_gen", 60)
	work(1)
	equal(g.wants, {"t_coal": 8}, "generator asks for fuel")
	check(p.describe(g).begins_with("Out of fuel. Needs coal."), "no fuel words")
	put("t_pole", 62)
	put("t_pole", 68)
	var last := put("t_pole", 74)
	var near := busy(60, Y + 3)
	var far := busy(76)
	var out_of_range := busy(77)
	work(20)
	check(not near.powered and not far.powered, "no power without fuel")
	equal(World.insert(g, "t_coal", 9), 8, "takes eight units of fuel")
	work(10)
	check(near.powered, "machine right beside the generator")
	check(far.powered, "machine at the end of the pole chain")
	check(not out_of_range.powered, "machine one cell out of range")
	equal([p.summary()["gen"], p.summary()["use"]], [20.0, 20.0], "summary")
	equal(p.describe(g), "Burning coal. 20 of 20 power used.", "generator words")
	equal(p.describe(last), "20 of 20 power used. 2 buildings connected.", "pole words")
	# One unit lasts 4 s, so 40 s use 10 units.
	var given := 0
	for i in 40:
		work(10)
		given += World.insert(g, "t_coal", 9)
	equal(given, 10, "fuel burned in 40 s")
	World.remove(last, false)
	work(1)
	check(not far.powered and near.powered, "removing a pole cuts the end off")
	# An idle generator saves its fuel.
	near.inbuf.clear()
	work(50)
	var had := int(g.inv["t_coal"])
	work(200)
	equal(int(g.inv["t_coal"]), had, "no fuel burned while nothing works")
	equal(p.describe(g), "Standing by. 0 of 20 power used.", "idle generator words")
	_clear()


func _shortage() -> void:
	alerts.clear()
	put("t_sun", 60)
	put("t_pole", 62)
	var ms := [busy(62, Y + 1), busy(62, Y + 2), busy(63, Y + 1)]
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
	put("t_sun", 60, Y + 2)
	var r := put("t_radar", 61, Y + 2)
	work(1)
	check(r.powered and p.summary()["use"] == 30.0, "other buildings that draw power count too")
	_clear()


func _battery() -> void:
	var sun := put("t_sun", 60)
	var bat := put("t_bat", 61)
	work(1)
	work(30)
	equal(p.charge_of(bat), 60.0, "charges with the surplus")
	work(100)
	equal(p.charge_of(bat), 100.0, "stops when full")
	equal(p.summary()["stored"], 100.0, "summary counts stored power")
	World.remove(sun, false)
	var a := busy(62)
	work(1)
	check(a.powered, "battery carries the machine")
	equal(p.describe(bat), "Stored 100 of 100. Draining.", "battery words")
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
	var near := busy(63)
	var far := busy(75)
	work(1)
	check(near.powered and far.powered, "a closed switch joins both sides")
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
	var bat := put("t_bat", 61)
	var a := busy(62)
	var lone := busy(80)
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
	_clear()
