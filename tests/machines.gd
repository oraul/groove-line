extends RefCounted
## Miners and recipe machines: rates, buffers, recipes, fluids, saving and descriptions.

var fails: int = 0
var m: Object
var o := Vector2i(60, 60)


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func equal(got: Variant, want: Variant, what: String) -> void:
	check(got == want, "%s: got %s, expected %s" % [what, got, want])


func _defs() -> void:
	for i in ["ore", "a", "b", "c", "d"]:
		Defs.add_item("t_" + i, {"name": "Test " + i, "color": Color.RED, "shape": "ore" if i == "ore" else "ingot"})
	Defs.add_item("t_fluid", {"name": "Test fluid", "color": Color.BLUE, "shape": "drop", "fluid": true})
	Defs.add_item("t_plate", {"name": "Iron plate", "color": Color.GRAY, "shape": "plate"})
	Defs.add_recipe("t_one", {"machine": "t_solo", "in": {"t_a": 3}, "out": {"t_plate": 2}, "time": 2.0})
	Defs.add_recipe("t_two", {"machine": "t_multi", "in": {"t_a": 1, "t_b": 2}, "out": {"t_c": 1}, "time": 1.0})
	Defs.add_recipe("t_four", {"machine": "t_multi", "in": {"t_a": 1, "t_b": 1, "t_c": 2, "t_d": 1}, "out": {"t_plate": 1}, "time": 3.0})
	Defs.add_recipe("t_wet", {"machine": "t_multi", "in": {"t_fluid": 5, "t_a": 1}, "out": {"t_d": 1}, "time": 1.0})
	Defs.add_recipe("t_locked", {"machine": "t_multi", "in": {"t_a": 1}, "out": {"t_b": 1}, "time": 1.0})
	for r in ["t_one", "t_two", "t_four", "t_wet"]:
		World.unlocked_recipes[r] = true
	World.unlocked_recipes.erase("t_locked")
	Defs.add_building("t_solo", {"class": "machine", "machine": "t_solo", "capacity": 10, "power": 4.0})
	Defs.add_building("t_fast", {"class": "machine", "machine": "t_solo", "capacity": 10, "params": {"speed": 2.0}})
	Defs.add_building("t_multi", {"class": "machine", "machine": "t_multi", "size": Vector2i(2, 2), "capacity": 10, "power": 4.0})
	Defs.add_building("t_miner", {"class": "miner", "size": Vector2i(2, 2), "needs_deposit": ["t_ore", "t_fluid"], "capacity": 6, "params": {"rate": 0.5}})
	Defs.add_building("t_store", {"class": "storage", "capacity": 100})


func _clear() -> void:
	for id in World.buildings.keys():
		World.remove(World.buildings[id], false)


func run(_main: Node) -> bool:
	m = Sim.sys("machines")
	World.seen.fill(1)
	World.terrain.fill(World.T.GROUND)
	World.deposits.clear()
	World.flags.erase("power_grid")
	_defs()
	_clear()
	_miners()
	_single()
	_recipes()
	_large_miner()
	_words()
	_saving()
	return fails == 0


func _miners() -> void:
	var ms: Array = []
	for q in 3:
		var c := o + Vector2i(q * 4, 0)
		World.deposits[c + Vector2i(1, 1)] = {"item": "t_ore", "quality": q, "found": true, "quality_known": true}
		ms.append(World.place("t_miner", c, 0, 0, true))
	Sim.step(80)
	for q in 3:
		equal(int(ms[q].outbuf.get("t_ore", 0)), [2, 4, 6][q], "miner output after 8 s, quality %d" % q)
	Sim.step(19)
	equal(int(ms[1].outbuf["t_ore"]), 4, "one tick before the fifth item")
	Sim.step(1)
	equal(int(ms[1].outbuf["t_ore"]), 5, "fifth item on time")
	Sim.step(300)
	for q in 3:
		equal(int(ms[q].outbuf["t_ore"]), 6, "miner stops at capacity")
	equal(m.describe(ms[0]), "Output is full.", "full miner")
	World.take(ms[2], "t_ore", 1)
	equal(m.describe(ms[2]), "Digging test ore from a rich deposit.", "miner words")
	equal(m.rate_text(ms[2]), "60 per minute", "miner rate")
	Sim.step(10)
	equal(int(ms[2].outbuf["t_ore"]), 6, "miner starts again once there is room")
	_clear()


func _single() -> void:
	var b := World.place("t_solo", o, 0, 0, true)
	equal(b.recipe, "t_one", "single recipe chosen on its own")
	equal(m.describe(b), "Waiting for test as.", "starved words")
	World.insert(b, "t_a", 2)
	Sim.step(30)
	equal(b.outbuf, {}, "nothing made from too few inputs")
	World.insert(b, "t_a", 4)
	Sim.step(1)
	equal(int(b.inbuf["t_a"]), 3, "inputs consumed at the start of a cycle")
	Sim.step(18)
	equal(b.outbuf, {}, "not done after 1.9 s")
	Sim.step(1)
	equal(int(b.outbuf.get("t_plate", 0)), 2, "done after 2 s")
	Sim.step(20)
	equal(int(b.outbuf["t_plate"]), 4, "second cycle follows without a gap")
	World.insert(b, "t_a", 10)
	Sim.step(20)
	equal(int(b.outbuf["t_plate"]), 6, "third cycle")
	var before := int(b.inbuf["t_a"])
	Sim.step(200)
	equal(int(b.outbuf["t_plate"]), 6, "stalls when the output is full")
	equal(int(b.inbuf["t_a"]), before, "a stalled machine keeps its inputs")
	equal(m.describe(b), "Output is full.", "blocked words")
	World.take(b, "t_plate", 2)
	Sim.step(20)
	equal(int(b.outbuf["t_plate"]), 6, "goes on when the output is taken")
	var f := World.place("t_fast", o + Vector2i(3, 0), 0, 0, true)
	World.insert(f, "t_a", 3)
	Sim.step(10)
	equal(int(f.outbuf.get("t_plate", 0)), 2, "speed 2 halves the time")
	_clear()


func _recipes() -> void:
	var store := World.place("t_store", o + Vector2i(8, 0), 0, 0, true)
	var b := World.place("t_multi", o, 0, 0, true)
	equal(b.recipe, "", "several recipes: none chosen")
	equal(m.describe(b), "No recipe chosen.", "no recipe words")
	equal(m.rate_text(b), "", "no rate without a recipe")
	check(not m.set_recipe(b, "t_locked"), "locked recipe refused")
	check(not m.set_recipe(b, "t_one"), "recipe of another machine refused")
	check(not m.set_recipe(b, "t_nothing"), "unknown recipe refused")
	equal(m.recipes_for(b), ["t_two", "t_four", "t_wet"], "recipes on offer")
	check(m.set_recipe(b, "t_two"), "two-input recipe")
	World.insert(b, "t_a", 2)
	World.insert(b, "t_b", 3)
	Sim.step(10)
	equal(int(b.outbuf.get("t_c", 0)), 1, "two inputs make one part")
	Sim.step(30)
	equal(int(b.outbuf["t_c"]), 1, "waits for the second input")
	equal(b.inbuf, {"t_a": 1, "t_b": 1}, "leftovers stay")
	World.insert(b, "t_b", 1)
	Sim.step(5)
	check(m.set_recipe(b, "t_four"), "switch in the middle of a cycle")
	equal([b.inbuf, b.outbuf], [{}, {}], "buffers emptied")
	equal(store.inv, {"t_a": 1, "t_b": 2, "t_c": 1}, "contents and unfinished inputs are back in storage")
	for i in ["t_a", "t_b", "t_c", "t_c"]:
		World.insert(b, i, 1)
	Sim.step(40)
	equal(b.outbuf, {}, "four inputs: three are not enough")
	World.insert(b, "t_d", 1)
	Sim.step(29)
	equal(b.outbuf, {}, "four inputs: not done early")
	Sim.step(1)
	equal(b.outbuf, {"t_plate": 1}, "four inputs: done in 3 s")
	m.do_action(b, "recipe:t_wet")
	equal(b.recipe, "t_wet", "recipe chosen through its action")
	World.insert(b, "t_fluid", 7)
	World.insert(b, "t_a", 1)
	Sim.step(10)
	equal(b.outbuf, {"t_d": 1}, "fluid recipe")
	equal(b.inbuf, {"t_fluid": 2}, "fluid left over")
	store.inv.clear()
	m.set_recipe(b, "t_two")
	equal(store.inv, {"t_d": 1}, "fluids are discarded")
	_clear()


## With per_cell a miner is as fast as the deposit under it is large; other ore under it does not count.
func _large_miner() -> void:
	World.deposits.clear()
	Defs.add_building("t_deep", {"class": "miner", "size": Vector2i(2, 2), "needs_deposit": ["t_ore", "t_fluid"], "capacity": 100, "params": {"rate": 1.0, "per_cell": true}})
	for x in 3:
		var c := o + Vector2i(x * 4, 0)
		for y in x + 1:
			World.deposits[c + Vector2i(y % 2, y / 2)] = {"item": "t_ore", "quality": 1, "found": true, "quality_known": true}
	World.deposits[o + Vector2i(8, 0)]["quality"] = 2
	World.deposits[o + Vector2i(9, 1)] = {"item": "t_fluid", "quality": 2, "found": true, "quality_known": true}
	var ms: Array = []
	for x in 3:
		ms.append(World.place("t_deep", o + Vector2i(x * 4, 0), 0, 0, true))
	Sim.step(41)
	for x in 3:
		equal(int(ms[x].outbuf.get("t_ore", 0)), [4, 8, 16][x], "a large miner on %d cells" % (x + 1))
	check(m.describe(ms[2]).contains("3 of its 4 cells are on it"), "it says how many cells count: %s" % m.describe(ms[2]))
	World.deposits.clear()
	_clear()


func _words() -> void:
	var b := World.place("t_solo", o, 0, 0, true)
	var flips := [0]
	var count := func(x: Building) -> void:
		if x == b: flips[0] += 1
	World.building_changed.connect(count)
	World.insert(b, "t_a", 6)
	Sim.step(12)
	equal(m.describe(b), "Making iron plates. 60% done.", "progress words")
	equal(m.rate_text(b), "60 per minute", "machine rate")
	equal(m.actions(b)[0]["label"], "Make iron plates", "recipe action")
	b.powered = false
	equal(m.describe(b), "Making iron plates. 60% done.\nLow power: running slowly.", "low power words")
	b.powered = true
	Sim.step(100)
	equal(flips[0], 2, "building_changed only when work starts and stops")
	World.building_changed.disconnect(count)
	_clear()


func _saving() -> void:
	World.deposits[o] = {"item": "t_ore", "quality": 1, "found": true, "quality_known": true}
	var b := World.place("t_solo", o + Vector2i(5, 0), 0, 0, true)
	var d := World.place("t_miner", o, 0, 0, true)
	World.insert(b, "t_a", 6)
	Sim.step(15)
	var ids := [b.id, d.id]
	var saved: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	Sim.step(50)
	check(World.load_dict(saved), "save loads")
	b = World.buildings[ids[0]]
	d = World.buildings[ids[1]]
	equal(m.describe(b), "Making iron plates. 75% done.", "progress survives a load")
	Sim.step(4)
	equal(b.outbuf, {}, "loaded cycle is not done early")
	Sim.step(1)
	equal(b.outbuf, {"t_plate": 2}, "loaded cycle finishes on time")
	equal(d.outbuf, {"t_ore": 1}, "loaded miner finishes its item on time")
	Sim.step(20)
	equal(b.outbuf, {"t_plate": 4}, "and goes on")
	_clear()
