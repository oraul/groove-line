extends RefCounted
## The generated map: repeatable, all biomes there and reachable, and a fair start.

const OK_ITEMS := [
	["iron_ore", "copper_ore", "limestone", "coal", "water"], ["coal", "sulfur"], ["crude_oil"],
	["water", "bauxite", "tin_ore"],
	["quartz", "iron_ore", "copper_ore", "limestone", "coal", "sulfur", "bauxite", "tin_ore"]]
var fails: int = 0


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func run(_main: Node) -> bool:
	var gen := Sim.sys("mapgen")
	if gen == null:
		printerr("  FAIL: mapgen is not loaded")
		return false
	var prints := {}
	for s in [1, 2, 3, 4, 5, 77, 12345, 987654321]:
		World.reset(s)
		var t := Time.get_ticks_usec()
		gen.generate(s)
		var ms := (Time.get_ticks_usec() - t) / 1000
		print("  seed %d: %d ms, %d decor, %d deposit cells" % [s, ms, World.decor.size(), World.deposits.size()])
		check(ms < 2000, "seed %d is generated in under 2 seconds" % s)
		prints[s] = _print_of()
		_check_map(s)
	check(prints[1] != prints[2], "different seeds give different maps")
	World.reset(1)
	gen.generate(1)
	check(_print_of() == prints[1], "the same seed gives the same map")
	_check_foundation_on_pit()
	return fails == 0


func _print_of() -> int:
	return hash([World.terrain, World.biome, World.seen, World.deposits, World.decor])


func _check_map(s: int) -> void:
	var start := World.start_cell
	var reach := _flood(start, func(c: Vector2i) -> bool: return World.walk(c) != World.Walk.BLOCKED)
	var area := [0, 0, 0, 0, 0]
	var open := [0, 0, 0, 0, 0]
	var walked := [0, 0, 0, 0, 0]
	var any_of := {}
	for y in World.H:
		for x in World.W:
			var c := Vector2i(x, y)
			var b := World.biome_at(c)
			area[b] += 1
			if not any_of.has(b): any_of[b] = []
			if (x + y * 7) % 400 == 0: any_of[b].append(c)
			var t := World.terrain_at(c)
			if t >= World.T.ROCK:
				if not World.decor.has(c) or not Art.has(World.decor[c]["sprite"]):
					check(false, "seed %d: blocked cell %s has a picture" % [s, c])
			else:
				open[b] += 1
				if reach.has(c): walked[b] += 1
	for b in 5:
		check(area[b] >= 3600, "seed %d: biome %d has %d cells" % [s, b, area[b]])
		check(walked[b] >= open[b] * 0.95, "seed %d: biome %d can be walked (%d of %d)" % [s, b, walked[b], open[b]])
		var best := 0
		for c in any_of[b].slice(0, 6):
			best = maxi(best, _flood(c, func(k: Vector2i) -> bool: return World.in_bounds(k) and World.biome_at(k) == b).size())
			if best >= area[b] * 0.95: break
		check(best >= area[b] * 0.95, "seed %d: biome %d is one region (%d of %d)" % [s, b, best, area[b]])
	check(World.biome_at(start) == 0, "starts on the red plains")
	for y in range(-6, 7):
		for x in range(-6, 7):
			var c := start + Vector2i(x, y)
			if Vector2(x, y).length() <= 6.0:
				check(World.terrain_at(c) == World.T.GROUND and not World.decor.has(c) and not World.deposits.has(c), "seed %d: clear at %s" % [s, c])
	var near := {}
	var items := [{}, {}, {}, {}, {}]
	var done := {}
	for c in World.deposits:
		var d: Dictionary = World.deposits[c]
		var b := World.biome_at(c)
		items[b][d["item"]] = true
		if World.terrain_at(c) > World.T.ROUGH or World.decor.has(c) or not reach.has(c) or not OK_ITEMS[b].has(d["item"]):
			check(false, "seed %d: deposit of %s at %s is on open, reachable land in its biome" % [s, d["item"], c])
		if done.has(c):
			continue
		var cluster := _flood(c, func(k: Vector2i) -> bool: return World.deposits.has(k))
		done.merge(cluster)
		if cluster.size() < 3 or cluster.size() > 9:
			check(false, "seed %d: cluster of %d at %s" % [s, cluster.size(), c])
		if d["found"]:
			near[d["item"]] = int(near.get(d["item"], 0)) + 1
			for k in cluster:
				var r := Vector2(k - start).length()
				var e: Dictionary = World.deposits[k]
				check(r >= 6.0 and r <= 14.0 and World.is_seen(k) and e["quality"] == 1 and e["quality_known"], "seed %d: starting deposit at %s" % [s, k])
	check(near.get("iron_ore", 0) >= 2 and near.has("copper_ore") and near.has("limestone") and near.has("water"), "seed %d: starting deposits %s" % [s, near])
	for b in 5:
		check(items[b].size() == OK_ITEMS[b].size(), "seed %d: biome %d holds all its items" % [s, b])


func _flood(from: Vector2i, inside: Callable) -> Dictionary:
	var got := {from: true}
	var queue: Array[Vector2i] = [from]
	var i := 0
	while i < queue.size():
		for d in Iso.DIRS:
			var to := queue[i] + d
			if not got.has(to) and inside.call(to):
				got[to] = true
				queue.append(to)
		i += 1
	return got


func _check_foundation_on_pit() -> void:
	Defs.add_building("t_floor", {"class": "foundation", "height": "floor"})
	World.seen.fill(1)
	for c in World.decor:
		if World.terrain_at(c) == World.T.PIT:
			var before: Dictionary = World.decor[c]
			var b := World.place("t_floor", c, 0, 0, true)
			check(b != null and not World.decor.has(c), "a foundation hides the pit under it")
			World.remove(b, false)
			check(World.decor.get(c, {}) == before, "the pit shows again when the foundation goes")
			return
	check(false, "there is a pit somewhere")
