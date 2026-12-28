extends RefCounted
## Lines that start or end at a building whose port is taken, and pieces that take the place of others: through
## the same calls a finger makes. Also what a machine says about its state, and the way of cables.

const Depot := preload("res://tests/play/depot.gd")
const Common := preload("res://tests/scenarios/coach_common.gd")

var fails: int = 0
var hud: Control


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func run(main: Node) -> bool:
	hud = main.hud
	Sim.running = false
	for s in [1, 3]:
		_second_pipe(main, s)
	main.new_game(1)
	_swaps()
	_first_outline()
	hud.end_tool()
	main.new_game(1)
	_states()
	_cables()
	return fails == 0


func _put(def_id: String, c: Vector2i, facing: int = 0) -> Building:
	var b := World.place(def_id, c, facing, 0, true)
	check(b != null, "test setup: %s at %s: %s" % [def_id, c, World.can_place(def_id, c, facing)["reason"]])
	return b


func _route(def_id: String, a: Vector2i, b: Vector2i) -> int:
	hud.start_tool(def_id)
	hud.tool_tap(a)
	hud.tool_tap(b)
	return hud.tool.preview.size() if hud.tool.can_confirm() else 0


## The pump feeds the still already; the crop dome wants water too, and the player taps the pump again.
func _second_pipe(main: Node, map_seed: int) -> void:
	main.new_game(map_seed)
	Common.reach("1.4")
	Depot.put()
	World.stock_add("copper_ingot", 100)
	var facts: Object = Sim.sys("coach")._facts
	facts.refresh()
	var pump := _put("water_pump", facts.deposit_spot("water_pump", "water"))
	var still := _put("still", facts.free_spot("still", Vector2i(pump.centre())))
	check(_route("pipe", pump.cell, still.cell) > 0, "seed %d: a first pipe from the pump" % map_seed)
	for p in hud.tool.preview.duplicate():
		_put(p["def_id"], p["cell"])
	hud.end_tool()
	var dome := _put("crop_dome", facts.free_spot("crop_dome", facts.home()))
	check(_route("pipe", pump.cell, dome.cell) > 0, "seed %d: pump, then dome: %s" % [map_seed, hud.tool.status()[0]])
	hud.end_tool()
	check(_route("pipe", dome.cell, pump.cell) > 0, "seed %d: dome, then pump: %s" % [map_seed, hud.tool.status()[0]])
	for p in hud.tool.preview.duplicate():
		_put(p["def_id"], p["cell"])
	hud.end_tool()
	check(Sim.sys("pipes").sources_of(dome).has(pump), "seed %d: the pump's water reaches the dome" % map_seed)
	check(_route("pipe", pump.cell, dome.cell) == 0 and hud.tool.status()[0] == "These two are already joined.", "a needless pipe is refused: " + hud.tool.status()[0])
	hud.end_tool()
	_coach_line(pump, map_seed)


## What the coach asks for can be carried out, though every port is taken.
func _coach_line(pump: Building, map_seed: int) -> void:
	var coach := Sim.sys("coach")
	var facts: Object = coach._facts
	var kitchen := _put("kitchen", facts.free_spot("kitchen", Vector2i(pump.centre())))
	coach._facts.refresh()
	var s: Dictionary = coach._planner.link("pipe", pump, kitchen, "t", "t")
	check(s["ends"].size() == 2, "seed %d: the coach asks for the pipe: %s" % [map_seed, s["text"]])
	if s["ends"].size() == 2:
		check(_route("pipe", s["ends"][0], s["ends"][1]) > 0, "seed %d: and the pipe can be laid: %s" % [map_seed, hud.tool.status()[0]])
		check(World.object_at(s["ends"][0]).cls() == "pipe", "it points at a pipe, as the pump's own side is taken")
	hud.end_tool()


# ---------------------------------------------------------------- one piece in the place of another

func _swaps() -> void:
	for id in ["belt", "belt_2", "splitter", "merger", "miner", "miner_2", "smelter", "container"]:
		World.unlock_building(id)
	World.unlock_recipe("iron_ingot")
	var facts: Object = Sim.sys("coach")._facts
	facts.refresh()
	var at: Vector2i = facts.free_spot("warehouse", facts.home(), 4)
	# Six belts in a row to a container, with ore on them.
	var line: Array = []
	for i in 6:
		line.append(_put("belt", at + Vector2i(i - 3, 0)))
	var box := _put("container", at + Vector2i(3, 0))
	line[0].data["items"] = [["iron_ore", 0.5, 0, 0.0]]
	Sim.step(3)
	World.stock_add("iron_plate", 100)
	World.stock_add("iron_rod", 100)
	var ingots := World.stock("iron_ingot")
	var plates := World.stock("iron_plate")

	hud.start_tool("splitter")
	hud.tool_tap(line[3].cell)
	check(hud.tool.can_confirm() and hud.tool.swaps.size() == 1, "a splitter goes into a belt: " + hud.tool.status()[0])
	hud.tool_tap(line[3].cell)
	var s := World.object_at(line[3].cell)
	check(s != null and s.def_id == "splitter" and s.built and s.facing == 0, "a second tap puts it in, facing as the belt did")
	check(World.stock("iron_plate") == plates - 3 and World.stock("iron_ingot") == ingots + 1, "storage pays the difference")
	hud.end_tool()

	check(_route("belt_2", line[0].cell, line[2].cell) == 3, "a better belt goes over a line of belts: " + hud.tool.status()[0])
	hud.tool_tap(line[2].cell)
	check(World.object_at(line[1].cell).def_id == "belt_2", "a second tap on the end confirms")
	hud.end_tool()
	var before: int = box.count(box.inv)
	Sim.step(150)
	check(box.count(box.inv) == before + 1, "the ore carries on through the new pieces")
	check(_route("belt", line[0].cell, line[2].cell) == 0, "a worse belt does not replace a better one: " + hud.tool.status()[0])
	hud.end_tool()

	# A splitter in a bend is fed from behind.
	var bend := at + Vector2i(-3, 3)
	_put("belt", bend)
	var corner := _put("belt", bend + Vector2i(1, 0), 1)
	hud.start_tool("splitter")
	hud.tool_tap(corner.cell)
	hud.tool_confirm()
	check(World.object_at(corner.cell).facing == 0, "a splitter in a bend looks the way the goods arrive")
	hud.end_tool()

	# A better miner keeps what it dug.
	var spot: Vector2i = facts.deposit_spot("miner", "iron_ore")
	var old := _put("miner", spot, 2)
	Sim.step(40)
	var dug := int(old.outbuf.get("iron_ore", 0))
	World.stock_add("steel_plate", 6)
	hud.start_tool("miner_2")
	hud.tool_tap(spot)
	check(not hud.tool.can_confirm() and hud.tool.status()[0].contains("steel beams"), "it says what is missing: " + hud.tool.status()[0])
	World.stock_add("steel_beam", 3)
	hud.tool.refresh()
	hud.tool_confirm()
	var m := World.object_at(spot)
	check(m.def_id == "miner_2" and m.facing == 2 and dug > 0 and int(m.outbuf.get("iron_ore", 0)) == dug, "a better miner keeps its side and its ore")
	Sim.step(30)
	check(int(m.outbuf.get("iron_ore", 0)) > dug, "and digs on")
	hud.end_tool()

	# A taken side is named.
	var melt := _put("smelter", at + Vector2i(-3, 6))
	_put("belt", at + Vector2i(-2, 6))
	hud.start_tool("belt")
	hud.tool.from = melt.cell
	hud.tool.to = box.cell
	hud.tool.refresh()
	check(not hud.tool.ok and hud.tool.reason.contains("already connected"), "a taken side is named: " + hud.tool.reason)
	hud.end_tool()


func _first_outline() -> void:
	hud.view.set_focus(Vector2(World.start_cell))
	hud.start_tool("smelter")
	check(hud.tool.ok, "a new outline starts where it fits: " + hud.tool.reason)
	hud.end_tool()


# ---------------------------------------------------------------- what a machine says

func _states() -> void:
	for id in ["belt", "smelter", "container"]:
		World.unlock_building(id)
	World.unlock_recipe("iron_ingot")
	Sim.sys("crew").astronauts.clear()
	var machines := Sim.sys("machines")
	var facts: Object = Sim.sys("coach")._facts
	facts.refresh()
	var at: Vector2i = facts.free_spot("warehouse", facts.home(), 4)
	var s := _put("smelter", at)
	s.recipe = ""
	check(machines.status(s)["text"] == "No recipe chosen" and machines.work_text(s) == "", "no recipe: %s" % machines.status(s))
	machines.set_recipe(s, "iron_ingot")
	Sim.step(300)
	check(machines.status(s)["text"] == "Waiting for iron ore" and machines.status(s)["kind"] == "wait", "waiting: %s" % machines.status(s))
	check(machines.work_text(s).begins_with("0 a minute, could be 30."), "it makes nothing: " + machines.work_text(s))
	# Working for half of the last minute.
	for i in 300:
		s.inbuf = {"iron_ore": 4}
		s.outbuf = {}
		Sim.step(1)
	check(machines.status(s)["text"] == "Working", "working: %s" % machines.status(s))
	var share: float = s.data["share"]
	check(share > 0.4 and share < 0.6 and machines.work_text(s).contains("a minute, could be 30. Working "), "half of the minute: " + machines.work_text(s))
	# A belt to a full store: the card leads there.
	for i in 3:
		_put("belt", at + Vector2i(1 + i, 0))
	var box := _put("container", at + Vector2i(4, 0))
	box.inv = {"iron_ore": int(box.def["capacity"])}
	for i in 600:
		s.inbuf = {"iron_ore": 4}
		Sim.step(1)
	var st: Dictionary = machines.status(s)
	check(st["text"] == "Stopped: output is full" and st["kind"] == "bad" and st["cause"] == box, "stopped, and why: %s" % st)
	hud.select_building(s)
	check(hud.card._tag.text == "Stopped: output is full", "the card says so: " + hud.card._tag.text)
	hud.card._go_to(st["cause"])
	check(hud.card.building == box, "its button opens the full store")
	hud.clear_selection()


## Following way_to() with the tool in hand: every machine gets a cable, with boxes where one splits.
func _cables() -> void:
	var power := Sim.sys("power")
	for id in ["cable", "power_pole"]:
		World.unlock_building(id)
	Depot.put()
	World.stock_add("copper_ingot", 300)
	World.stock_add("iron_rod", 50)
	World.stock_add("copper_plate", 50)
	var gen_id: String = Defs.buildings.keys().filter(func(id: String) -> bool:
		return Defs.buildings[id]["class"] == "generator" and Defs.buildings[id]["params"].get("fuel", {}).is_empty())[0]
	World.flags["power_grid"] = true
	var facts: Object = Sim.sys("coach")._facts
	var gen := _put(gen_id, facts.free_spot(gen_id, facts.home() + Vector2i(12, 0)))
	_put(gen_id, facts.free_spot(gen_id, facts.home() + Vector2i(8, 8)))
	var far: Array = []
	for at in [Vector2i(-10, 0), Vector2i(-6, 8), Vector2i(0, -9), Vector2i(-12, -4)]:
		far.append(_put("constructor", facts.free_spot("constructor", facts.home() + at)))
	Sim.step(20)
	check(power.unserved().size() >= 4, "none has a cable yet")
	var n := 0
	while n < 40:
		var left: Array = power.apart() + power.unserved()
		if left.is_empty():
			break
		n += 1
		var b: Building = left[0]
		var way: Dictionary = power.way_to(b)
		if way.is_empty():
			check(false, "there is a way to %s at %s" % [b.def_id, b.cell])
			break
		if way["box"].x >= 0:
			hud.start_tool("power_pole")
			hud.tool_tap(way["box"])
			check(hud.tool.can_confirm(), "a box goes there: " + hud.tool.status()[0])
			hud.tool_confirm()
		else:
			check(_route("cable", way["from"], b.cell) > 0, "a cable goes there: " + hud.tool.status()[0])
			hud.tool_confirm()
		hud.end_tool()
		for id in World.buildings.keys():
			World.finish(World.buildings[id])
	Sim.step(20)
	check(far.all(func(b: Building) -> bool: return power._net_of.get(b.id, {}).get("gens", []).size() == 2 and power._net_of[b.id]["gens"].has(gen)),
		"every machine is on one network with both generators, after %d steps" % n)
	check(n > 5, "with boxes on the way, %d steps" % n)
