extends RefCounted
## Belts, splitters, mergers, undergrounds, bridges, lifts, routes, and saving while items travel.

var fails: int = 0
var o := Vector2i(100, 100)
var made: int = 0


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func clear() -> void:
	for id in World.buildings.keys():
		World.remove(World.buildings[id], false)
	# What was riding on the belts lies on the ground now.
	for b in World.of_class("pile"):
		World.remove(b, false)
	made = 0


func put(id: String, x: int, y: int, facing: int = 0, level: int = 0) -> Building:
	var b := World.place(id, o + Vector2i(x, y), facing, level, true)
	check(b != null, "%s fits at %d,%d" % [id, x, y])
	return b


func line(x: int, y: int, facing: int, n: int, id: String = "t_belt", level: int = 0) -> void:
	for i in n:
		put(id, x + Iso.DIRS[facing].x * i, y + Iso.DIRS[facing].y * i, facing, level)


func fill(src: Building, item: String, n: int) -> void:
	src.outbuf[item] = int(src.outbuf.get(item, 0)) + n
	made += n


## Every item on the map, wherever it is.
func total() -> int:
	var n := 0
	for id in World.buildings:
		var b: Building = World.buildings[id]
		n += b.count(b.inv) + b.count(b.inbuf) + b.count(b.outbuf) + b.data.get("items", []).size() + b.data.get("items2", []).size()
	return n


## Items on a lane keep their distance and their order.
func spaced() -> bool:
	for id in World.buildings:
		for key in ["items", "items2"]:
			var prev := 1000.0
			for it in World.buildings[id].data.get(key, []):
				if it[1] > prev - 0.249:
					return false
				prev = it[1]
	return true


func got(b: Building, item: String = "t_a") -> int:
	return int(b.inv.get(item, 0))


func run(main: Node) -> bool:
	World.seen.fill(1)
	World.terrain.fill(World.T.GROUND)
	for id in ["t_a", "t_b", "t_c"]:
		Defs.add_item(id, {"shape": "ore", "color": Color.RED})
	Defs.add_item("t_wet", {"shape": "drop", "fluid": true})
	var one_in := [{"io": "in", "kind": "belt", "cell": Vector2i.ZERO, "dir": 2}]
	Defs.add_building("t_src", {"class": "t_none", "ports": [{"io": "out", "kind": "belt", "cell": Vector2i.ZERO, "dir": 0}]})
	Defs.add_building("t_box", {"class": "storage", "capacity": 1000, "ports": one_in})
	Defs.add_building("t_small", {"class": "storage", "capacity": 2, "ports": one_in})
	Defs.add_building("t_big", {"class": "storage", "capacity": 100, "size": Vector2i(3, 2),
		"ports": [{"io": "in", "kind": "belt", "cell": Vector2i(0, 1), "dir": 2}]})
	Defs.add_building("t_wall", {"class": "deco"})
	Defs.add_building("t_deck", {"class": "platform", "height": "floor", "params": {"level": 1}})
	for c in ["belt", "splitter", "merger", "smart_splitter", "belt_bridge", "belt_lift"]:
		Defs.add_building("t_" + c, {"class": c, "height": "low", "params": {"speed": 1.0}, "cost": {"t_c": 1}})
	Defs.add_building("t_under", {"class": "underground", "height": "low", "params": {"speed": 1.0, "range": 4}})
	Defs.add_building("t_fast", {"class": "belt", "height": "low", "params": {"speed": 4.0}})
	Defs.add_building("t_pipe", {"class": "pipe", "height": "low"})
	Defs.add_building("t_track", {"class": "track", "height": "low"})

	_line_and_corner()
	_queue()
	_blueprints()
	_splitter()
	_merger()
	_smart()
	_underground()
	_bridge()
	_lift()
	_ring()
	_routes()
	_save()
	_load_test()
	clear()
	return fails == 0


func _line_and_corner() -> void:
	clear()
	var src := put("t_src", 0, 0)
	line(1, 0, 0, 3)
	line(4, 0, 1, 3)
	var box := put("t_box", 4, 3, 1)
	check(not World.accepts(src, "t_a"), "the test source takes nothing back")
	fill(src, "t_a", 1)
	Sim.step(30)
	check(got(box) == 0 and total() == 1, "the item is still on its way after 3 seconds")
	var it: Array = World.object_at(o + Vector2i(3, 0)).data["items"]
	check(it.size() == 1, "one item, three cells in")
	Sim.step(35)
	check(got(box) == 1, "it arrives round the corner in about 6 seconds")
	fill(src, "t_a", 60)
	Sim.step(210)
	check(got(box) >= 28 and got(box) <= 36, "a belt of speed 1 moves 2 items a second (%d)" % got(box))
	Sim.step(170)
	check(got(box) == 61, "all of them arrive (%d of 61)" % got(box))
	fill(src, "t_wet", 3)
	Sim.step(20)
	check(int(src.outbuf.get("t_wet", 0)) == 3, "fluids stay off belts")
	src.outbuf["t_a"] = 2
	Sim.step(15)
	check(int(src.outbuf.get("t_a", 0)) == 0, "a solid behind a fluid still leaves")
	var belts := Sim.sys("belts")
	check(belts.port_connected(src, 0) and belts.port_connected(box, 0), "both ports are connected")
	World.remove(World.object_at(o + Vector2i(1, 0)), false)
	World.remove(World.object_at(o + Vector2i(4, 2)), false)
	check(not belts.port_connected(src, 0) and not belts.port_connected(box, 0), "and not once the belts are gone")
	put("t_belt", 1, 0, 2)
	check(not belts.port_connected(src, 0), "a belt running at the output does not count")
	# A fast belt carries more than one item a tick.
	clear()
	src = put("t_src", 0, 0)
	line(1, 0, 0, 5, "t_fast")
	box = put("t_box", 6, 0)
	fill(src, "t_a", 200)
	Sim.step(115)
	check(got(box) > 75 and got(box) < 93 and total() == made, "a belt of speed 4 moves 8 items a second (%d)" % got(box))


func _queue() -> void:
	clear()
	var src := put("t_src", 0, 0)
	line(1, 0, 0, 4)
	line(5, 0, 1, 3)
	var box := put("t_small", 5, 3, 1)
	fill(src, "t_a", 60)
	for i in 30:
		Sim.step(10)
		if not spaced():
			check(false, "items keep their distance")
			break
	check(got(box) == 2 and total() == 60, "a blocked line loses nothing (%d of 60)" % total())
	check(int(src.outbuf["t_a"]) == 60 - 2 - 7 * 2, "seven cells hold two items each")
	World.take(box, "t_a", 1)
	Sim.step(20)
	check(got(box) == 2 and total() == 59, "the queue moves up when there is room")
	# Removing a loaded belt puts its items in storage.
	var store := put("t_box", 20, 20)
	World.remove(World.object_at(o + Vector2i(3, 0)))
	check(got(store) == 2 and got(store, "t_c") == 1, "a removed belt returns itself and its load")


func _blueprints() -> void:
	clear()
	var src := put("t_src", 0, 0)
	put("t_belt", 1, 0)
	var plan := World.place("t_belt", o + Vector2i(2, 0), 0)
	var box := put("t_box", 3, 0)
	fill(src, "t_a", 10)
	Sim.step(50)
	check(got(box) == 0 and total() == 10 and not Sim.sys("belts").port_connected(box, 0), "a blueprint moves nothing")
	World.finish(plan)
	Sim.step(60)
	check(got(box) == 10, "it works once it is built")


func _splitter() -> void:
	clear()
	var src := put("t_src", 0, 0)
	put("t_belt", 1, 0)
	put("t_splitter", 2, 0)
	put("t_belt", 3, 0)
	put("t_belt", 2, -1, 3)
	put("t_belt", 2, 1, 1)
	var front := put("t_box", 4, 0)
	var left := put("t_box", 2, -2, 3)
	var right := put("t_box", 2, 2, 1)
	fill(src, "t_a", 30)
	Sim.step(200)
	check(got(front) == 10 and got(left) == 10 and got(right) == 10, "shares evenly (%d %d %d)" % [got(front), got(left), got(right)])
	World.remove(World.object_at(o + Vector2i(2, -1)), false)
	fill(src, "t_a", 20)
	Sim.step(200)
	check(got(front) == 20 and got(right) == 20 and got(left) == 10, "skips an output with no belt")
	World.remove(right, false)
	var full := put("t_small", 2, 2, 1)
	made = total()
	fill(src, "t_a", 40)
	Sim.step(400)
	check(got(full) == 2 and got(front) == 20 + 40 - 2 - 2 and total() == made, "skips a blocked output (%d)" % got(front))


func _merger() -> void:
	clear()
	var a := put("t_src", 0, 0)
	var b := put("t_src", 2, -2, 1)
	var c := put("t_src", 2, 2, 3)
	put("t_belt", 1, 0)
	put("t_belt", 2, -1, 1)
	put("t_belt", 2, 1, 3)
	put("t_merger", 2, 0)
	put("t_belt", 3, 0)
	var box := put("t_box", 4, 0)
	fill(a, "t_a", 100); fill(b, "t_b", 100); fill(c, "t_c", 100)
	Sim.step(330)
	var n := [got(box, "t_a"), got(box, "t_b"), got(box, "t_c")]
	check(n.max() - n.min() <= 1 and n.min() >= 18, "takes turns: %s" % [n])
	check(total() == made and spaced(), "nothing is lost where belts join")
	# The same by simply running one belt into the side of another.
	clear()
	a = put("t_src", 0, 0)
	b = put("t_src", 2, -2, 1)
	line(1, 0, 0, 3)
	put("t_belt", 2, -1, 1)
	box = put("t_box", 4, 0)
	fill(a, "t_a", 100); fill(b, "t_b", 100)
	Sim.step(330)
	check(absi(got(box) - got(box, "t_b")) <= 1 and got(box) > 25, "a side belt gets its share: %d %d" % [got(box), got(box, "t_b")])


func _smart() -> void:
	clear()
	var belts := Sim.sys("belts")
	var src := put("t_src", 0, 0)
	put("t_belt", 1, 0)
	var sp := put("t_smart_splitter", 2, 0)
	line(3, 0, 0, 1)
	put("t_belt", 2, -1, 3)
	put("t_belt", 2, 1, 1)
	var front := put("t_box", 4, 0)
	var left := put("t_small", 2, -2, 3)
	var right := put("t_box", 2, 2, 1)
	sp.data["front"] = "t_a"
	sp.data["left"] = "t_b"
	sp.data["right"] = "overflow"
	src.outbuf = {"t_a": 5}
	Sim.step(40)
	src.outbuf = {"t_b": 12}
	Sim.step(100)
	src.outbuf = {"t_c": 3}
	Sim.step(60)
	check(got(front) == 5 and front.count(front.inv) == 5, "filtered item goes to its output only")
	check(got(left, "t_b") == 2 and got(right, "t_b") == 8 and got(right, "t_c") == 3, "the rest and the surplus overflow (%s %s)" % [left.inv, right.inv])
	check(belts.actions(sp).size() == 3 and belts.actions(sp)[0]["id"] == "front", "three buttons")
	sp.data["front"] = "any"
	var seen := []
	for i in 7:
		belts.do_action(sp, "front")
		seen.append(sp.data["front"])
	check(seen.slice(0, 3) == ["none", "overflow", "t_a"] and seen.has("t_b") and seen.has("any"), "a button walks through the settings %s" % [seen])
	check(belts.describe(sp).contains("Right: overflow"), "describes itself")


func _underground() -> void:
	clear()
	var src := put("t_src", 0, 0)
	var a := put("t_under", 1, 0)
	line(2, -1, 1, 3)
	put("t_wall", 3, 0)
	var z := put("t_under", 5, 0)
	put("t_belt", 6, 0)
	var box := put("t_box", 7, 0)
	fill(src, "t_a", 40)
	Sim.step(55)
	check(got(box) == 0 and World.object_at(o + Vector2i(2, 0)).data["items"].is_empty(), "items pass below the crossing belt")
	Sim.step(230)
	check(got(box) == 40, "underground pair delivers (%d)" % got(box))
	fill(src, "t_a", 40)
	Sim.step(30)
	World.remove(z, false)
	Sim.step(50)
	check(total() == made and spaced(), "nothing is lost when the exit goes")
	put("t_under", 4, 0)
	put("t_belt", 5, 0)
	Sim.step(300)
	check(got(box) == 80 and total() == made, "a nearer exit takes over (%d)" % got(box))
	check(Sim.sys("belts").describe(a).begins_with("Entrance, 3"), "describes itself")
	World.remove(World.object_at(o + Vector2i(4, 0)), false)
	World.remove(World.object_at(o + Vector2i(5, 0)), false)
	put("t_under", 6 - 0, 1)
	made = total()
	fill(src, "t_a", 4)
	Sim.step(50)
	check(got(box) == 80 and total() == made, "no exit in line: everything waits")


func _bridge() -> void:
	clear()
	var a := put("t_src", 0, 0)
	var b := put("t_src", 2, -2, 1)
	put("t_belt", 1, 0)
	put("t_belt", 2, -1, 1)
	put("t_belt_bridge", 2, 0)
	put("t_belt", 3, 0)
	put("t_belt", 2, 1, 1)
	var end_a := put("t_box", 4, 0)
	var end_b := put("t_box", 2, 2, 1)
	fill(a, "t_a", 20); fill(b, "t_b", 20)
	Sim.step(130)
	check(got(end_a) == 20 and got(end_b, "t_b") == 20, "both lanes run straight through (%s %s)" % [end_a.inv, end_b.inv])


func _lift() -> void:
	clear()
	for x in range(2, 6):
		put("t_deck", x, 0, 0, 1)
	var src := put("t_src", 0, 0)
	put("t_belt", 1, 0)
	var up := put("t_belt_lift", 2, 0)
	line(3, 0, 0, 2, "t_belt", 1)
	var down := put("t_belt_lift", 5, 0)
	put("t_belt", 6, 0)
	var box := put("t_box", 7, 0)
	# A belt on the ground crosses below the raised one.
	line(4, -1, 1, 3)
	fill(src, "t_a", 20)
	Sim.step(190)
	check(got(box) == 20, "up, along and down again (%d)" % got(box))
	var belts := Sim.sys("belts")
	check(belts.describe(up).begins_with("Going up") and belts.describe(down).begins_with("Going down"), "each lift finds its direction")
	belts.do_action(up, "flip")
	fill(src, "t_a", 4)
	Sim.step(40)
	check(got(box) == 20 and total() == made, "turned round, it takes nothing from below")


func _ring() -> void:
	clear()
	line(0, 0, 0, 3)
	line(3, 0, 1, 3)
	line(3, 3, 2, 3)
	line(0, 3, 3, 3)
	Sim.step(1)
	for i in 3:
		World.object_at(o + Vector2i(i, 0)).data["items"].append_array([["t_a", 0.6, 0, 0.0], ["t_a", 0.2, 0, 0.0]])
	var before: float = World.object_at(o).data["items"][0][1]
	for i in 25:
		Sim.step(5)
		check(total() == 6 and spaced(), "a ring keeps its items")
	check(World.object_at(o).data["items"].size() != 2 or World.object_at(o).data["items"][0][1] != before, "and they go round")


func _follow(route: Array) -> bool:
	for i in range(1, route.size()):
		if route[i]["cell"] != route[i - 1]["cell"] + Iso.DIRS[route[i - 1]["facing"]]:
			return false
	return true


func _turns(route: Array) -> int:
	var n := 0
	for i in range(1, route.size()):
		if route[i]["facing"] != route[i - 1]["facing"]:
			n += 1
	return n


func _routes() -> void:
	clear()
	var belts := Sim.sys("belts")
	var r: Array = belts.plan_route("t_belt", o, o + Vector2i(6, 0), 0)
	check(r.size() == 7 and _turns(r) == 0 and r[6]["facing"] == 0, "straight route")
	r = belts.plan_route("t_belt", o, o + Vector2i(6, 5), 0)
	check(r.size() == 12 and _turns(r) == 1 and _follow(r), "one corner")
	for y in range(-3, 4):
		put("t_wall", 3, y)
	r = belts.plan_route("t_belt", o, o + Vector2i(6, 0), 0)
	check(_follow(r) and _turns(r) <= 4 and r.size() == 15 and r[-1]["cell"] == o + Vector2i(6, 0), "goes round a wall (%d pieces, %d corners)" % [r.size(), _turns(r)])
	for p in r:
		check(World.place(p["def_id"], p["cell"], p["facing"], p["level"], true) != null, "every piece can be placed")
	var ahead: Vector2i = Iso.DIRS[r[-1]["facing"]]
	r = belts.plan_route("t_belt", o + Vector2i(6, 0), o + Vector2i(6, 0) + ahead * 3, 0)
	check(r.size() == 3 and r[0]["cell"] == o + Vector2i(6, 0) + ahead, "a line can be extended from its last belt")
	r = belts.plan_route("t_belt", o + Vector2i(5, 8), o + Vector2i(6, 0), 0)
	var last: Dictionary = r[-1]
	check(last["cell"] + Iso.DIRS[last["facing"]] == o + Vector2i(6, 0), "and joined by another")
	clear()
	for x in range(-2, 3):
		for y in range(-2, 3):
			if maxi(absi(x), absi(y)) == 2:
				put("t_wall", x, y)
	check(belts.plan_route("t_belt", o, o + Vector2i(6, 0), 0).is_empty(), "walled in: no route")
	var t0 := Time.get_ticks_msec()
	check(belts.plan_route("t_belt", o + Vector2i(60, 60), o, 0).is_empty(), "walled in from outside: no route")
	var t1 := Time.get_ticks_msec()
	check(belts.plan_route("t_belt", o + Vector2i(60, 60), o + Vector2i(-40, -10), 0).size() == 171, "a long route")
	print("  long route: %d ms" % (Time.get_ticks_msec() - t1))
	print("  hopeless route: %d ms" % (t1 - t0))
	# From an output to an input.
	clear()
	var src := put("t_src", 0, 0, 1)
	var big := put("t_big", 6, 5, 0)
	r = belts.plan_route("t_belt", src.cell, o + Vector2i(7, 5), 0)
	check(not r.is_empty() and r[0]["cell"] == o + Vector2i(0, 1) and r[-1]["cell"] == o + Vector2i(5, 6) and r[-1]["facing"] == 0, "starts and ends at the ports")
	for p in r:
		World.place(p["def_id"], p["cell"], p["facing"], p["level"], true)
	check(belts.port_connected(src, 0) and belts.port_connected(big, 0), "and connects them")
	fill(src, "t_a", 5)
	Sim.step(200)
	check(got(big) == 5, "items follow the route")
	check(belts.plan_route("t_belt", big.cell, o + Vector2i(20, 0), 0).is_empty(), "no route out of a building without an output")
	r = belts.plan_route("t_pipe", o + Vector2i(0, 10), o + Vector2i(4, 12), 0)
	check(r.size() == 7 and r.all(func(p: Dictionary) -> bool: return p["facing"] == 0), "pipes too")
	r = belts.plan_route("t_track", o + Vector2i(0, 10), o + Vector2i(4, 12), 0)
	check(r.size() == 7 and _follow(r), "and track")
	r = belts.plan_route("t_belt", o + Vector2i(0, 10), o + Vector2i(0, 10), 0)
	check(r.size() == 1, "a single cell")
	check(belts.plan_route("t_belt", o, o + Vector2i(3, 0), 1).is_empty(), "nothing on the raised level without platforms")


func _save() -> void:
	clear()
	var src := put("t_src", 0, 0)
	line(1, 0, 0, 3)
	put("t_splitter", 4, 0)
	put("t_under", 5, 0)
	put("t_under", 8, 0)
	put("t_box", 9, 0)
	put("t_belt", 4, 1, 1)
	put("t_box", 4, 2, 1)
	fill(src, "t_a", 40)
	Sim.step(75)
	var held := total()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	check(World.load_dict(saved), "loads")
	check(total() == held and held == 40, "the same items after loading")
	Sim.step(200)
	var a := World.object_at(o + Vector2i(9, 0))
	var b := World.object_at(o + Vector2i(4, 2))
	check(got(a) == 20 and got(b) == 20, "and they all arrive (%d %d)" % [got(a), got(b)])


## 2000 loaded cells: prints what a tick costs, moving and jammed.
func _load_test() -> void:
	clear()
	var boxes: Array = []
	for y in 40:
		var src := World.place("t_src", o + Vector2i(-40, y - 40), 0, 0, true)
		for x in 50:
			World.place("t_belt", o + Vector2i(x - 39, y - 40), 0, 0, true)
		boxes.append(World.place("t_box", o + Vector2i(11, y - 40), 0, 0, true))
		src.outbuf["t_a"] = 100000
	Sim.step(560)
	var belts := Sim.sys("belts")
	var t0 := Time.get_ticks_usec()
	for i in 50:
		belts.tick(0.1)
	var moving := (Time.get_ticks_usec() - t0) / 50
	for b in boxes:
		b.inv["t_b"] = 1000
	Sim.step(20)
	t0 = Time.get_ticks_usec()
	for i in 50:
		belts.tick(0.1)
	var jammed := (Time.get_ticks_usec() - t0) / 50
	var b := World.object_at(o + Vector2i(0, -20))
	World.remove(b, false)
	t0 = Time.get_ticks_usec()
	World.place("t_belt", b.cell, 0, 0, true)
	belts._sync()
	var relink := Time.get_ticks_usec() - t0
	t0 = Time.get_ticks_usec()
	belts._sort_lanes()
	print("  2000 full belts: %d us a tick moving, %d jammed; one piece added %d us, sorting %d us" % [moving, jammed, relink, Time.get_ticks_usec() - t0])
	check(moving < 60000, "2000 belts stay affordable")
