extends RefCounted
## The guide never says to wait when waiting cannot help: goods behind a closed store, landing parts that are used up, water
## that does not reach the crew, no store that the crew may use, plans nobody gets to.

const Common := preload("res://tests/scenarios/coach_common.gd")
const Depot := preload("res://tests/play/depot.gd")

var fails: int = 0
var coach: Node
var progress: Object
var crew: Object


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func run(_main: Node) -> bool:
	coach = Sim.sys("coach")
	progress = Sim.sys("progress")
	crew = Sim.sys("crew")
	Sim.running = false
	for part in [_closed_site, _closed_hub, _closed_but_belted, _pallets, _miners, _miners_dry, _still_works, _belt_astray, _drained, _full_still,
			_closed_to_goods, _out_of_reach, _held_back]:
		part.call()
	return fails == 0


# ---------------------------------------------------------------- setting up

func fresh(last: String, store: bool = true) -> void:
	Sim.main.new_game(1)
	if store:
		Depot.put()
	if last != "":
		Common.reach(last)
	Common.read_all(coach)
	coach._forget()


func put(def_id: String, recipe: String = "", near: Vector2i = Vector2i(-1, -1)) -> Building:
	coach._facts.refresh()
	var cell: Vector2i = coach._facts.free_spot(def_id, near if near.x >= 0 else coach._facts.home())
	var b := World.place(def_id, cell, 0, 0, true)
	check(b != null, "test setup: a %s fits near the hub" % def_id)
	if b != null and recipe != "":
		Sim.sys("machines").set_recipe(b, recipe)
	return b


func dig(item: String, def_id: String = "dig_site") -> Building:
	coach._facts.refresh()
	var b := World.place(def_id, coach._facts.deposit_spot(def_id, item), 0, 0, true)
	check(b != null, "test setup: a %s on %s" % [def_id, item])
	return b


func empty_stores() -> void:
	for b in World._storages() + World.of_class("canteen"):
		b.inv.clear()


## A crate that the crew may neither fill nor empty.
func closed_crate(inv: Dictionary) -> Building:
	var b := put("crate")
	b.inv = inv
	b.data["take_only"] = true
	b.data["no_take"] = true
	check(not World.hauled(b) and not World.brings_to(b), "test setup: the crate is closed to the crew")
	return b


func said(s: Dictionary) -> String:
	return "%s: %s | %s | %s" % [s["id"], s["title"], s["text"], s["hint"]]


## All that the card says, for looking for words.
func words(s: Dictionary) -> String:
	return s["title"] + " " + s["text"] + " " + s["hint"]


# ---------------------------------------------------------------- goods in a closed store

func _closed_site() -> void:
	fresh("0.6")
	var crate := closed_crate({"iron_plate": 60})
	for b in World._storages():
		if b != crate:
			b.inv.erase("iron_plate")
	var site := World.place("miner", coach._facts.deposit_spot("miner", "iron_ore"))
	check(site != null, "test setup: a miner is planned")
	var s: Dictionary = coach.current()
	check(s["urgent"] and s["building"] == crate.id and s["act"], "a site that needs what is locked away points at the store: " + said(s))
	check(s["text"].begins_with("The iron plates are in a crate the crew may not empty."), "and names the goods: " + said(s))
	check(coach._facts.have("iron_plate") == 0 and not coach._facts.is_supplied("iron_plate") and not coach._facts.can_pay({"iron_plate": 1}), "they do not count as at hand")
	crate.data.erase("no_take")
	Sim.time += coach.HOLD + 1.0
	s = coach.current()
	check(s["building"] != crate.id and coach._facts.have("iron_plate") == 60, "once the crew may take them all is well: " + said(s))


func _closed_hub() -> void:
	fresh("0.4")
	check(progress.collect("0.5"), "test setup: Shelter is collected")
	put("smelter", "iron_ingot")
	empty_stores()
	Common.hub().inv = {"ration": 40, "drinking_water": 40}
	var crate := closed_crate({"iron_ingot": 40, "copper_ingot": 20})
	Sim.time += coach.HOLD + 1.0
	var s: Dictionary = coach.current()
	check(s["urgent"] and s["building"] == crate.id and s["title"].contains("hub"), "the hub waits for goods in a closed store: " + said(s))
	# Tapped away for a while: the ordinary step says the same and not to wait.
	Sim.time += 200.0
	coach.current()
	Sim.time += 25.0
	s = coach.current()
	check(s["building"] == crate.id and s["act"], "the ordinary step agrees: " + said(s))
	# Water is never locked away.
	Common.hub().inv.clear()
	crate.inv["drinking_water"] = 30
	crate.inv["ration"] = 60
	coach._facts.refresh()
	check(coach._facts.have("drinking_water") == 30, "what the crew drinks counts wherever it is")


## A machine on a belt from a closed store has all it needs.
func _closed_but_belted() -> void:
	fresh("0.6")
	var crate := closed_crate({"iron_ingot": 40})
	World.unlock_building("constructor")
	World.unlock_recipe("iron_plate")
	var b := put("constructor", "iron_plate")
	for x in World._storages():
		if x != crate:
			x.inv.erase("iron_ingot")
	coach._facts.refresh()
	check(coach._planner._feed(b, {}).get("building", 0) == crate.id, "fed by hand it needs the store opened")
	for r in Sim.sys("belts").plan_route("belt", crate.cell, b.cell, 0):
		World.place(r["def_id"], r["cell"], r["facing"], r["level"], true)
	Sim.step(2)
	coach._facts.refresh()
	check(coach._planner._feed(b, {}).is_empty(), "on a belt it does not: %s" % [coach._planner._feed(b, {})])


# ---------------------------------------------------------------- the landing parts are spent

func _pallets() -> void:
	fresh("0.1", false)
	for i in 39:
		put("pallet")
	Common.hub().inv["iron_plate"] = 1
	Common.reach("0.2")
	coach._guide.did["scan"] = true
	dig("iron_ore")
	Sim.time += 5.0
	var s: Dictionary = coach.current()
	check(s["act"] and s["text"].contains("Use Remove on the marked storage pallet"), "39 pallets: one of them has to go: " + said(s))
	var marked := World.object_at(s["target_cell"]) if s["target_cell"].x >= 0 else null
	check(marked != null and marked.def_id == "pallet", "and it is pointed at")
	check(not words(s).contains("wait") and not words(s).contains("has to be made first"), "no word about waiting: " + said(s))
	# Doing as it says leads on to the smelter.
	for i in 6:
		s = coach.current()
		if not s["text"].contains("Use Remove on"):
			break
		World.mark_remove(World.object_at(s["target_cell"]))
	s = coach.current()
	check(not s["act"] and s["text"].contains("takes down"), "enough is marked: " + said(s))
	for b in World.of_class("storage").duplicate():
		if b.remove_marked:
			World.remove(b)
	s = coach.current()
	check(["miner", "smelter"].has(s["def_id"]), "with the parts back the guide goes on: " + said(s))


func _miners() -> void:
	fresh("0.2", false)
	coach._guide.did["scan"] = true
	put("pallet")
	Common.hub().inv["iron_plate"] = 40
	coach._facts.refresh()
	for i in 12:
		var at: Vector2i = coach._facts.deposit_spot("miner", "iron_ore")
		if World.place("miner", at) == null:
			check(false, "test setup: a miner is planned")
	Common.hub().inv.erase("iron_plate")
	var n := 0
	for b in World.of_class("miner", false):
		if n < 10:
			World.finish(b)
			n += 1
	coach._facts.refresh()
	var s: Dictionary = coach.current()
	check(s["act"] and s["text"].contains("Use Remove on the marked miner"), "ten miners and no plate left: " + said(s))
	Sim.time += 100.0
	s = coach.current()
	check(s["act"] and s["text"].contains("Use Remove on the marked miner"), "and a minute later: " + said(s))


## The pump and the still are planned, the plates are gone, and there is nothing to drink.
func _miners_dry() -> void:
	fresh("0.4", false)
	for i in 5:
		put("pallet")
	dig("iron_ore")
	dig("copper_ore")
	coach._facts.refresh()
	var pump := World.place("water_pump", coach._facts.deposit_spot("water_pump", "water"))
	check(pump != null, "test setup: a pump is planned")
	empty_stores()
	Common.hub().inv["ration"] = 40
	Sim.time += 100.0
	for a in crew.astronauts:
		a.state = "thirsty"
	var s: Dictionary = coach.current()
	check(s["id"] == "no_water" and s["title"] == "There is nothing to drink", "nothing to drink: " + said(s))
	check(s["act"] and s["text"].contains("Use Remove on the marked storage pallet"), "and it says how to get the parts: " + said(s))
	for a in crew.astronauts:
		a.state = "fine"


# ---------------------------------------------------------------- water that does not reach the crew

## A colony with a pump and a still that has some water left and works.
func _wet(bottles: int) -> Building:
	fresh("0.6")
	put("canteen")
	put("habitat")
	var still := put("still", "drinking_water")
	still.inbuf["water"] = 20
	empty_stores()
	Common.hub().inv["ration"] = 60
	Common.hub().inv["drinking_water"] = bottles
	still.data["working"] = true
	still.data["share"] = 1.0
	Sim.time += 5.0
	return still


func _still_works() -> void:
	_wet(3)
	check(not ["low_water", "no_water"].has(coach.current()["id"]), "with most of a day left and a still at work there is no alarm: " + said(coach.current()))
	_wet(1)
	var s: Dictionary = coach.current()
	check(s["id"] == "low_water", "with less than half a day it warns though the still works: " + said(s))
	check(not s["text"].contains("another pump"), "the still makes enough, so another would not help: " + said(s))
	var still := _wet(0)
	still.data["share"] = 0.02
	for a in crew.astronauts:
		a.state = "thirsty"
	s = coach.current()
	check(s["id"] == "no_water" and s["text"].contains("another pump and still"), "a still that makes far too little needs help: " + said(s))


func _belt_astray() -> void:
	var still := _wet(0)
	for p in still.ports():
		if p["io"] == "out" and p["kind"] == "belt":
			World.place("belt", p["to"], p["dir"], 0, true)
			check(World.place("crusher", p["to"] + Iso.DIRS[p["dir"]], 0, 0, true) != null, "test setup: a crusher at the end")
	Sim.step(2)
	still.data["working"] = true
	for a in crew.astronauts:
		a.state = "thirsty"
	var s: Dictionary = coach.current()
	check(s["id"] == "no_water" and s["text"].contains("to the crusher"), "bottles that run into the crusher: " + said(s))
	check(s["building"] == still.id, "it points at the still")


func _drained() -> void:
	_wet(0)
	Defs.add_recipe("t_bath", {"name": "Bath", "machine": "workbench", "in": {"drinking_water": 2}, "out": {"iron_rod": 1}, "time": 1.0})
	World.unlock_recipe("t_bath")
	var bench := put("workbench", "t_bath")
	bench.data["working"] = true
	for a in crew.astronauts:
		a.state = "thirsty"
	var s: Dictionary = coach.current()
	check(s["id"] == "no_water" and s["building"] == bench.id and s["text"].contains("uses up the drinking water"), "a machine drinks it all: " + said(s))
	Defs.recipes.erase("t_bath")


func _full_still() -> void:
	var still := _wet(0)
	still.data["working"] = false
	still.outbuf["drinking_water"] = 8
	for a in crew.astronauts:
		a.state = "thirsty"
	var s: Dictionary = coach.current()
	check(s["id"] == "no_water" and not s["text"].contains("on its way"), "nobody is on the way, so it does not say so: " + said(s))
	crew.astronauts[0].job = {"kind": "haul", "steps": [{"do": "take", "b": still, "items": {"drinking_water": 4}}]}
	s = coach.current()
	check(s["text"].contains("on its way to fetch the drinking water"), "somebody is: " + said(s))
	crew.astronauts[0].job = {}
	# Nobody can bring it anywhere: every store is full and the canteen is gone.
	World.remove(World.of_class("canteen")[0], false)
	for b in World.of_class("storage"):
		World.remove(b, false)
	Common.hub().inv["iron_ingot"] = 6
	Sim.time += coach.HOLD + 1.0
	s = coach.current()
	check(s["id"] == "no_water" and s["sheet"] == "build" and Defs.buildings.get(s["def_id"], {}).get("class", "") == "storage", "no store has room for the water: " + said(s))


# ---------------------------------------------------------------- no store the crew may use

func _closed_to_goods() -> void:
	fresh("0.6")
	put("habitat")
	put("canteen")
	World.stock_add("drinking_water", 60)
	World.stock_add("ration", 60)
	for b in World.of_class("storage"):
		b.data["take_only"] = true
	var crate := closed_crate({})
	crate.data.erase("no_take")
	var smelter := put("smelter", "iron_ingot", crate.cell)
	smelter.outbuf["iron_ingot"] = 8
	crew.work._homeless["iron_ingot"] = World.tick
	Sim.time += coach.HOLD + 1.0
	var s: Dictionary = coach.current()
	check(s["id"] == "storage_full" and not s["text"].contains("full"), "the stores are not full but closed: " + said(s))
	var there := World.object_at(s["target_cell"])
	check(there != null and there.cls() == "storage" and s["building"] == there.id and s["text"].contains("may not use it"), "one of them is pointed at: " + said(s))


# ---------------------------------------------------------------- plans

func _out_of_reach() -> void:
	fresh("0.6")
	World.stock_add("iron_plate", 40)
	coach._facts.refresh()
	var site := World.place("smelter", coach._facts.free_spot("smelter", coach._facts.home()))
	coach._facts.refresh()
	Sim.time += 70.0
	for a in crew.astronauts:
		a.avoid[site.id] = World.tick + 100
	var s: Dictionary = coach.current()
	check(s["title"] == "Nobody can get to the smelter" and s["act"], "a plan out of reach is not waited for: " + said(s))


func _held_back() -> void:
	fresh("0.4")
	progress.collect("0.5")
	empty_stores()
	World.stock_add("iron_ingot", 6)
	Sim.step(20)
	check(not progress.held_back(), "with no sites nothing is held back")
	Defs.add_building("t_vault", {"name": "Vault", "class": "deco", "size": Vector2i(1, 1), "cost": {"iron_ingot": 50}})
	coach._facts.refresh()
	World.place("t_vault", coach._facts.free_spot("t_vault", coach._facts.home()))
	crew.work._rank()
	check(World.stock_free("iron_ingot") > 0 and progress.held_back(), "a site takes the ingots first")
	var sheet: Control = load("res://src/ui/goals_sheet.gd").new(Sim.main.hud)
	Sim.main.hud.add_child(sheet)
	sheet.refresh()
	check(sheet.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "Building sites come first." and l.visible), "and Goals says so")
	sheet.queue_free()
