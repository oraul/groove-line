extends RefCounted
## Trains: carrying goods, waiting for each other, broken track, single lines, saving, and the rover.

const Y := 40
const X := 40

var fails: int = 0
var tr: Object
var alerts: Array = []


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func equal(got: Variant, want: Variant, what: String) -> void:
	check(got == want, "%s: got %s, expected %s" % [what, got, want])


func put(id: String, x: int, y: int, facing: int = 0) -> Building:
	var b := World.place(id, Vector2i(X + x, Y + y), facing, 0, true)
	check(b != null, "placed %s at %d, %d" % [id, x, y])
	return b


func line(from: Vector2i, to: Vector2i) -> void:
	var d := (to - from).sign()
	var c := from
	while true:
		if World.object_at(Vector2i(X, Y) + c) == null:
			put("t_track", c.x, c.y)
		if c == to:
			return
		c += d


## A rectangle of track with one corner at (x, y).
func loop(x: int, y: int, w: int, h: int) -> void:
	line(Vector2i(x, y), Vector2i(x + w, y))
	line(Vector2i(x + w, y), Vector2i(x + w, y + h))
	line(Vector2i(x + w, y + h), Vector2i(x, y + h))
	line(Vector2i(x, y + h), Vector2i(x, y))


func track_piece(x: int, y: int) -> Building:
	return World.object_at(Vector2i(X + x, Y + y))


func reset() -> void:
	for id in World.buildings.keys():
		World.remove(World.buildings[id], false)
	Sim.step(1)
	equal(tr.trains.size(), 0, "no trains left on an empty map")
	alerts.clear()


func alert_count(part: String) -> int:
	return alerts.filter(func(a: String) -> bool: return a.contains(part)).size()


func goods(item: String, places: Array) -> int:
	var n := 0
	for b in places:
		n += int(b.inv.get(item, 0)) + int(b.outbuf.get(item, 0))
	for t in tr.trains:
		for c in t.cars:
			if c["item"] == item:
				n += int(c["n"])
	return n


## No two trains on one cell, none on a cell claimed by another.
func apart() -> bool:
	var owner := {}
	for t in tr.trains:
		var cells: Array = t.body()
		if t.progress > 0.0:
			cells.append(t.path[0])
		for k in cells:
			if owner.get(k, t.id) != t.id:
				return false
			owner[k] = t.id
	return true


## Steps while watching that trains stay apart. Returns how often each train reached a station.
func watch(n: int) -> Dictionary:
	var visits := {}
	var was := {}
	var shared := 0
	var jumps := 0
	var pos := {}
	for t in tr.trains:
		visits[t.id] = 0
		was[t.id] = t.at
	for i in n:
		Sim.step(1)
		if not apart():
			shared += 1
		for t in tr.trains:
			if t.at != 0 and was[t.id] != t.at:
				visits[t.id] += 1
			was[t.id] = t.at
			var middle: Vector2 = t.place(1.5 * 0.86)[0]
			if pos.has(t.id) and middle.distance_to(pos[t.id]) > 0.75:
				jumps += 1
			pos[t.id] = middle
	equal(shared, 0, "ticks with two trains on one cell")
	equal(jumps, 0, "jumps in a train's movement")
	return visits


func run(_main: Node) -> bool:
	tr = Sim.sys("trains")
	World.seen.fill(1)
	World.terrain.fill(World.T.GROUND)
	World.flags.erase("power_grid")
	World.alert.connect(func(_k: String, text: String, _c: Vector2i) -> void: alerts.append(text))
	Defs.add_item("t_nut", {"name": "Test nut", "color": Color.RED})
	Defs.add_item("t_bolt", {"name": "Test bolt", "color": Color.BLUE})
	Defs.add_item("t_oil", {"name": "Test oil", "color": Color.BLACK, "shape": "drop", "fluid": true})
	Defs.add_building("t_track", {"class": "track", "height": "low"})
	Defs.add_building("t_station", {"class": "station", "size": Vector2i(2, 1), "capacity": 100, "params": {"cargo": "solid", "stores": true},
		"ports": [{"io": "in", "kind": "belt", "cell": Vector2i(0, 0), "dir": 3}, {"io": "out", "kind": "belt", "cell": Vector2i(1, 0), "dir": 3}]})
	Defs.add_building("t_tanks", {"class": "station", "size": Vector2i(2, 1), "capacity": 200, "params": {"cargo": "fluid", "stores": true}})
	Defs.add_building("t_store", {"class": "storage", "capacity": 1000})
	Defs.add_building("t_bay", {"class": "rover_bay", "size": Vector2i(2, 2)})
	Defs.add_building("t_wall", {"class": "deco"})
	tr.train_cost = {}
	reset()
	_carry()
	_sorting()
	_price()
	_two_on_a_loop()
	_broken_line()
	_single_line()
	_dumbbell()
	_beside_junction()
	_saving()
	_fluids()
	_random_networks()
	_rover()
	return fails == 0


func _carry() -> void:
	loop(0, 0, 12, 6)
	var a := put("t_station", 4, -1)
	var b := put("t_station", 6, 7, 2)
	check(World.accepts(a, "t_nut"), "a loading station takes goods from belts")
	equal(World.insert(a, "t_nut", 200), 100, "goods that fit into the station")
	equal(World.output_item(a), "", "a loading station offers nothing")
	tr.do_action(b, "mode")
	check(tr.describe(a).contains("No train stops here yet."), "station without a train says so")
	tr.do_action(a, "add_train")
	equal(tr.trains.size(), 1, "trains after adding one")
	equal(tr.trains[0].stops, [a.id, b.id], "its stops")
	var total := 100
	for i in 60:
		watch(10)
		equal(goods("t_nut", [a, b]), total, "goods in all")
	equal(goods("t_nut", [b]), 100, "goods delivered")
	equal(World.output_item(b), "t_nut", "an unloading station offers its goods")
	check(tr.describe(b).begins_with("Unloading test nuts: 100 of 100."), "station description: " + tr.describe(b))
	# A full station holds the train's goods back, and the train goes on after a while.
	World.insert(a, "t_nut", 100)
	var visits := watch(1200)
	check(visits.values()[0] >= 4, "the train keeps going round with a full station")
	equal(goods("t_nut", [a, b]), 200, "goods with a full station")
	equal(int(b.outbuf["t_nut"]), 100, "a station never holds more than fits")
	# Passing by a station.
	tr.do_action(b, "stop")
	equal(tr.trains[0].stops, [a.id], "stops after leaving one out")
	watch(300)
	equal(tr.trains[0].at, a.id, "a train with one station waits there")
	tr.do_action(b, "stop")
	check(watch(200).values()[0] > 0, "it goes on when the station is back")
	tr.do_action(a, "remove_train")
	equal(tr.trains.size(), 0, "trains after taking it off")
	check(tr.driver.claims.is_empty(), "a train that is gone holds nothing")
	reset()


## Two kinds of goods, one unloading station for each.
func _sorting() -> void:
	loop(0, 0, 16, 6)
	var a := put("t_station", 2, -1)
	var b := put("t_station", 10, -1)
	var c := put("t_station", 6, 7, 2)
	World.insert(a, "t_nut", 40)
	World.insert(a, "t_bolt", 30)
	tr.set_mode(b, "unload")
	tr.set_mode(c, "unload")
	tr.add_train(a)
	watch(900)
	equal(b.outbuf.size(), 1, "kinds of goods at the first station")
	equal(c.outbuf.size(), 1, "kinds of goods at the second station")
	equal(goods("t_nut", [a, b, c]) + goods("t_bolt", [a, b, c]), 70, "goods of both kinds")
	check(b.count(b.outbuf) + c.count(c.outbuf) == 70, "both kinds arrived")
	reset()


func _price() -> void:
	tr.train_cost = {"t_nut": 5, "t_missing_item": 3}
	loop(0, 0, 8, 6)
	var a := put("t_station", 2, -1)
	var s := put("t_store", -4, -4)
	World.insert(s, "t_nut", 7)
	check(tr.actions(a)[2]["label"].contains("5 test nuts"), "the price is on the button")
	tr.do_action(a, "add_train")
	equal(tr.trains.size(), 1, "a train that was paid for")
	equal(World.stock("t_nut"), 2, "stock after paying")
	tr.do_action(a, "add_train")
	equal(tr.trains.size(), 1, "a small loop has room for one train")
	tr.do_action(a, "remove_train")
	equal(World.stock("t_nut"), 7, "stock after taking the train off")
	World.stock_take({"t_nut": 3})
	tr.do_action(a, "add_train")
	equal(tr.trains.size(), 0, "a train that cannot be paid")
	tr.train_cost = {}
	reset()


func _two_on_a_loop() -> void:
	loop(0, 0, 12, 8)
	var a := put("t_station", 4, -1)
	var b := put("t_station", 6, 9, 2)
	tr.set_mode(b, "unload")
	World.insert(a, "t_nut", 100)
	tr.add_train(a)
	tr.add_train(b)
	equal(tr.trains.size(), 2, "two trains on one loop")
	check(tr.train_at(Vector2i(X + 5, Y)), "a train stands at the station")
	check(not tr.train_at(Vector2i(X + 12, Y + 4)), "no train at the far side")
	var near := [false]
	for i in 2000:
		Sim.step(1)
		near[0] = near[0] or (tr.train_near(Vector2i(X + 12, Y + 4), 3) and not tr.train_at(Vector2i(X + 12, Y + 4)))
		if not apart():
			check(false, "two trains share a cell at tick %d" % i)
			break
	check(near[0], "a train is announced before it comes")
	for id in watch(1000):
		check(watch(400)[id] > 0, "train %d keeps going" % id)
	equal(goods("t_nut", [a, b]), 100, "goods with two trains")
	reset()


func _broken_line() -> void:
	line(Vector2i(0, 0), Vector2i(30, 0))
	var a := put("t_station", 3, -1)
	var b := put("t_station", 26, -1)
	tr.set_mode(b, "unload")
	World.insert(a, "t_nut", 80)
	tr.add_train(a)
	var t: Object = tr.trains[0]
	var n := 0
	while t.lead() % World.W < X + 9 and n < 400:
		Sim.step(1)
		n += 1
	World.remove(track_piece(20, 0), false)
	Sim.step(100)
	equal(t.state, "lost", "a train whose track is broken")
	equal(alert_count("no way"), 1, "alerts about the broken track")
	var place: int = t.lead()
	Sim.step(100)
	equal(t.lead(), place, "it stays where it is")
	equal(alert_count("no way"), 1, "the alert comes once")
	put("t_track", 20, 0)
	watch(300)
	equal(goods("t_nut", [b]), 80, "goods delivered after the repair")
	# The piece under or right ahead of the train goes.
	n = 0
	while (t.progress < 0.3 or t.state != "go") and n < 400:
		Sim.step(1)
		n += 1
	var ahead: Vector2i = tr.Network.cell_of(t.path[0])
	World.remove(World.object_at(ahead), false)
	watch(60)
	equal(t.state, "lost", "a train that lost the piece ahead of it")
	World.place("t_track", ahead, 0, 0, true)
	check(watch(400).values()[0] >= 1, "it goes on after the repair")
	# A loop with one gap is a line; the train turns back instead of giving up.
	reset()
	loop(0, 0, 12, 6)
	a = put("t_station", 4, -1)
	b = put("t_station", 6, 7, 2)
	tr.add_train(a)
	watch(100)
	World.remove(track_piece(12, 3), false)
	watch(100)
	for i in 3:
		check(watch(300).values()[0] > 0, "the train uses the other way round")
	equal(alert_count("no way"), 0, "alerts when there is another way")
	World.remove(track_piece(0, 3), false)
	watch(300)
	equal(alert_count("no way"), 1, "alerts with both ways gone")
	# Taking the stations away packs the train up.
	World.remove(a, false)
	World.remove(b, false)
	Sim.step(2)
	equal(tr.trains.size(), 0, "a train without stations is packed up")
	reset()


func _single_line() -> void:
	line(Vector2i(0, 0), Vector2i(20, 0))
	line(Vector2i(10, 1), Vector2i(10, 8))
	var a := put("t_station", 0, -1)
	put("t_station", 19, -1)
	put("t_station", 11, 8, 1)
	tr.add_train(a)
	check(tr.add_train(a) == null, "a second train on a line")
	equal(alert_count("Without a loop"), 1, "the reason is told")
	equal(tr.trains[0].stops.size(), 3, "stops on a line with a branch")
	check(watch(1200).values()[0] >= 5, "it serves all three ends")
	reset()
	line(Vector2i(0, 0), Vector2i(2, 0))
	a = put("t_station", 0, -1)
	check(tr.add_train(a) == null, "a train on three pieces of track")
	reset()


## Two loops joined by a single line, a station on each and one on the line, and as many trains as fit.
func _dumbbell() -> void:
	loop(0, 0, 8, 8)
	line(Vector2i(9, 4), Vector2i(23, 4))
	loop(24, 0, 8, 8)
	put("t_station", 3, -1)
	put("t_station", 27, -1)
	put("t_station", 15, 3)
	var ids: Array = tr.net.stations.keys()
	for id in ids:
		for i in 3:
			tr.add_train(World.buildings[id])
			Sim.step(60)
	equal(tr.trains.size(), 3, "trains on two joined loops")
	var visits := watch(5000)
	for id in visits:
		check(visits[id] >= 6, "train %d crosses the single line: %d stops" % [id, visits[id]])
	equal(alert_count("each other"), 0, "alerts about blocked trains")
	reset()


## Stations so close to a junction that the train covers it while loading.
func _beside_junction() -> void:
	line(Vector2i(0, 0), Vector2i(14, 0))
	line(Vector2i(7, 1), Vector2i(7, 3))
	var a := put("t_station", 6, -1)
	put("t_station", 8, 3, 1)
	put("t_station", 0, -1)
	put("t_station", 0, 1, 2)
	tr.add_train(a)
	var got: int = watch(1500).values()[0]
	check(got >= 7, "the train finds its way round a tight junction")
	equal(alert_count("no way"), 0, "alerts beside a junction")
	reset()


func _saving() -> void:
	loop(0, 0, 20, 12)
	line(Vector2i(21, 6), Vector2i(30, 6))
	var a := put("t_station", 4, -1)
	put("t_station", 6, 13, 2)
	put("t_station", 29, 5)
	tr.set_mode(World.object_at(Vector2i(X + 6, Y + 13)), "unload")
	World.insert(a, "t_nut", 100)
	tr.add_train(a)
	tr.add_train(World.object_at(Vector2i(X + 6, Y + 13)))
	var n := 0
	while (tr.trains[0].progress < 0.3 or tr.trains[0].load_count() == 0) and n < 1000:
		Sim.step(1)
		n += 1
	check(tr.trains[0].progress > 0.0, "saved between two cells")
	var text := JSON.stringify(World.save_dict())
	watch(700)
	var want := JSON.stringify(tr.save_state())
	check(World.load_dict(JSON.parse_string(text)), "loads")
	equal(tr.trains.size(), 2, "trains after loading")
	watch(700)
	equal(JSON.stringify(tr.save_state()), want, "a loaded game runs on as before")
	var all: Array = tr.net.stations.values()
	equal(goods("t_nut", all), 100, "goods after loading")
	reset()


func _fluids() -> void:
	loop(0, 0, 12, 6)
	var a := put("t_tanks", 4, -1)
	var b := put("t_tanks", 6, 7, 2)
	put("t_station", 0, -1)
	World.insert(a, "t_oil", 90)
	tr.set_mode(b, "unload")
	var t: Object = tr.add_train(a)
	equal(t.stops, [a.id, b.id], "a tank train visits tank stations only")
	watch(700)
	equal(goods("t_oil", [b]), 90, "fluid delivered")
	reset()


## Random tangles of track with as many trains as fit: they stay apart and keep moving.
func _random_networks() -> void:
	var rng := RandomNumberGenerator.new()
	for round_no in 20:
		rng.seed = 100 + round_no
		for i in rng.randi_range(2, 4):
			loop(rng.randi_range(0, 5) * 4, rng.randi_range(0, 5) * 4, rng.randi_range(2, 4) * 4, rng.randi_range(2, 4) * 4)
		for i in 2:
			var from := Vector2i(rng.randi_range(0, 9) * 4, rng.randi_range(0, 9) * 4)
			line(from, from + Iso.DIRS[rng.randi_range(0, 1)] * rng.randi_range(2, 4) * 4)
		var made := 0
		for i in 300:
			var c := Vector2i(rng.randi_range(-1, 40), rng.randi_range(-1, 40))
			if made < 6 and World.can_place("t_station", Vector2i(X, Y) + c, i & 3)["ok"]:
				var s := put("t_station", c.x, c.y, i & 3)
				if tr.net.stop_keys(s).is_empty():
					World.remove(s, false)
				else:
					made += 1
		for id in tr.net.stations.keys():
			for i in 3:
				tr.add_train(World.buildings[id])
		var before := fails
		watch(1500)
		watch(1500)
		for t in tr.trains:
			if t.state == "lost" or t.waited > 120.0:
				check(false, "round %d: train %d of %d is stuck (%s)" % [round_no, t.id, tr.trains.size(), t.state])
		if fails > before:
			_print_map()
		reset()


func _print_map() -> void:
	for t in tr.trains:
		printerr("%s at %s, %s, station %d to %d, claimed %d, way %s" % [char(97 + tr.trains.find(t)),
			tr.Network.cell_of(t.lead()) - Vector2i(X, Y), t.state, t.at, t.next, t.claimed,
			t.path.map(func(k: int) -> Vector2i: return tr.Network.cell_of(k) - Vector2i(X, Y))])
	for y in range(-1, 42):
		var s := ""
		for x in range(-1, 42):
			var o := track_piece(x, y)
			var ch := "." if o == null else ("#" if o.cls() == "track" else "S")
			for t in tr.trains:
				if t.body().has(tr.Network.key_of(Vector2i(X + x, Y + y))):
					ch = char(97 + tr.trains.find(t))
			s += ch
		if s.replace(".", "") != "":
			printerr(s)


func _rover() -> void:
	World.seen.fill(0)
	World.reveal(Vector2i(X, Y), 12)
	var bay := put("t_bay", 0, 0)
	equal(tr.actions(bay).size(), 4, "ways to send the rover")
	tr.do_action(bay, "scout_east")
	check(tr.actions(bay).is_empty(), "one rover per bay")
	Sim.step(30)
	var text := JSON.stringify(World.save_dict())
	check(World.load_dict(JSON.parse_string(text)), "loads with the rover out")
	bay = World.object_at(Vector2i(X, Y))
	Sim.step(50)
	check(World.is_seen(Vector2i(X + 65, Y)), "the rover clears its way")
	check(not World.is_seen(Vector2i(X + 80, Y)), "it does not go on for ever")
	check(tr.describe(bay).contains("way back"), "the rover comes back: " + tr.describe(bay))
	Sim.step(80)
	equal(alert_count("rover is back"), 1, "it says when it is back")
	check(tr.actions(bay).is_empty(), "it rests first")
	Sim.step(610)
	equal(tr.actions(bay).size(), 4, "ready again after a minute")
	# A cliff stops it early.
	World.terrain[World.idx(Vector2i(X, Y + 15))] = World.T.CLIFF
	tr.do_action(bay, "scout_south")
	Sim.step(60)
	check(World.is_seen(Vector2i(X, Y + 23)) and not World.is_seen(Vector2i(X, Y + 26)), "a cliff turns it back")
	Sim.step(700)
	put("t_wall", 0, -1)
	tr.do_action(bay, "scout_north")
	equal(alert_count("cannot get out"), 1, "a blocked rover says so")
	equal(tr.actions(bay).size(), 4, "a blocked rover stays ready")
	World.seen.fill(1)
	reset()
