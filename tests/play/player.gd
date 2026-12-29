extends RefCounted
## A scripted player: it only does what a finger can do (place blueprints on allowed spots, start milestones,
## choose recipes, scan, send astronauts) and lets time run. Used by tests/playthrough.gd and by the
## play_base scenario. Works on any map seed.

const Move := preload("res://src/systems/logistics/move.gd")
const Swap := preload("res://src/systems/logistics/swap.gd")
const SIDE := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

var main: Node
var hub: Building
var crew: Object
var belts: Object
var machines: Object
var progress: Object
var explore: Object
var failed: bool = false
var quiet: bool = false
## Lines of the report: what was reached when.
var log: Array = []
## Called now and then while waiting; returns true to stop the whole script (used by the scenario).
var each_wait: Callable
var collapses: int = 0
var deaths: int = 0
## Name -> when they got an instrument of their own.
var owners: Dictionary = {}
var _stage_from: float = 0.0
var _down: Dictionary = {}
var _searched: Dictionary = {}
var pump: Building = null
## Whether machines are moved to where their parts are and goods get stores, looked at every ten seconds.
var tidy: bool = false
## Ids of machines whose goods the next one counts on: these stay where they are.
var _links: Dictionary = {}
## Ids of stores that a belt was laid to, built or not.
var _fed: Dictionary = {}
## Machine id -> since when it has been waiting for parts; item -> when more of it was last seen to.
var _waiting: Dictionary = {}
var _seen_to: Dictionary = {}
var _cabling: bool = false


func _init(m: Node) -> void:
	main = m
	look_up()


## Finds the systems and the hub again, also after loading a save.
func look_up() -> void:
	crew = Sim.sys("crew")
	# This player takes whoever comes.
	crew.auto_choose = true
	belts = Sim.sys("belts")
	machines = Sim.sys("machines")
	progress = Sim.sys("progress")
	explore = Sim.sys("explore")
	hub = World.of_class("hub")[0]
	pump = null
	for b in World.of_class("miner", false):
		if b.def_id == "water_pump":
			pump = b


# ---------------------------------------------------------------- time

func clock() -> String:
	return "%d:%02d" % [int(Sim.time) / 60, int(Sim.time) % 60]


## Lets time run until the condition holds. Fails after `seconds` with a report of what is stuck.
func until(what: String, seconds: float, cond: Callable) -> bool:
	if failed:
		return false
	var end := Sim.time + seconds
	while not cond.call():
		if Sim.time >= end:
			failed = true
			printerr("  STUCK at %s after %d s: %s" % [clock(), int(seconds), what])
			report()
			return false
		Sim.step(10)
		_watch()
		if tidy and int(Sim.time) % 10 == 0:
			keep_close()
			keep_room()
			keep_power()
			keep_cables()
			keep_fed()
	return true


func pass_time(seconds: float) -> void:
	for i in int(seconds):
		Sim.step(10)
		_watch()


func _watch() -> void:
	for a in crew.astronauts:
		if a.state == "collapsed" and not _down.has(a.name):
			_down[a.name] = true
			collapses += 1
			printerr("  %s: %s collapsed (food %.2f, water %.2f) at %s, %d cells to the hub" % [clock(), a.name, a.food, a.water, a.cell(),
				crew.find_path(a.cell(), hub.door()["to"]).size()])
			_map()
		elif a.state != "collapsed":
			_down.erase(a.name)
		if a.stuck and a.alive:
			_let_out(a)
		if not a.owns.is_empty() and not owners.has(a.name):
			owners[a.name] = Sim.time
			if not quiet:
				print("  %7s  + %s owns %s" % [clock(), a.name, a.owns["item"]])
	deaths = crew.graves.size()


## Takes away a store that walls somebody in: the game says so on the map.
func _let_out(a: Object) -> void:
	var inside := {a.cell(): true}
	var edge: Array = [a.cell()]
	while not edge.is_empty() and inside.size() < 200:
		var c: Vector2i = edge.pop_back()
		for d in SIDE:
			var b := World.object_at(c + d)
			if b == null and not inside.has(c + d):
				inside[c + d] = true
				edge.append(c + d)
			elif b != null and b.def_id in ["crate", "pallet"] and SIDE.any(func(e: Vector2i) -> bool:
					return not inside.has(c + d + e) and World.object_at(c + d + e) == null and not crew.find_path(c + d + e, hub.door()["to"]).is_empty()):
				World.remove(b, true)
				return


func stage(what: String) -> void:
	if failed:
		return
	var line := "%7s  +%5d s  %s" % [clock(), int(Sim.time - _stage_from), what]
	_stage_from = Sim.time
	log.append(line)
	if not quiet:
		print("  ", line, "   | crew %d | %s" % [crew.living(), stock_line()])


func stock_line() -> String:
	var all := {}
	for b in World._storages():
		for k in b.inv:
			all[k] = int(all.get(k, 0)) + int(b.inv[k])
	var parts: Array = []
	var names := all.keys()
	names.sort()
	for k in names:
		parts.append("%s %d" % [k, all[k]])
	return ", ".join(parts)


## Everything that is not getting on, for the failure message.
func report() -> void:
	printerr("  stock: ", stock_line())
	printerr("  made and used a minute: ", Sim.sys("stats").rates())
	for b in World.of_class("miner"):
		if b.data.get("item", "") == "coal":
			printerr("  %s at %s digs %.2f coal a second" % [b.def_id, b.cell, machines.miner_rate(b)])
	for b in World.of_class("generator"):
		printerr("  %s at %s holds %s" % [b.def_id, b.cell, b.inbuf])
	for a in crew.astronauts:
		printerr("  %s: %s, food %.2f, water %.2f, %s at %s" % [a.name, a.state, a.food, a.water, a.job_text, a.cell()])
	_map()
	var n := 0
	for id in World.buildings:
		var b: Building = World.buildings[id]
		if b.cls() == "storage":
			printerr("  %s at %s holds %s" % [b.def_id, b.cell, b.inv])
		if not b.built:
			n += 1
			if n < 15:
				printerr("  blueprint %s at %s: %s" % [b.def_id, b.cell, crew.site_status(b)])
		elif b.cls() in ["machine", "miner"] and machines.state_of(b) != machines.State.WORKING:
			printerr("  %s at %s (%s): %s" % [b.def_id, b.cell, b.recipe, machines.describe(b).replace("\n", " ")])
		elif not b.wants.is_empty():
			printerr("  %s at %s wants %s" % [b.def_id, b.cell, b.wants])


## The base as text: belts as arrows (the first letter of what rides on them in a second map), others by letter.
func _map() -> void:
	var lo := hub.cell
	var hi := hub.cell
	for id in World.buildings:
		var c: Vector2i = World.buildings[id].cell
		if (c - hub.cell).length() < 34.0:
			lo = lo.min(c)
			hi = hi.max(c + Vector2i(2, 2))
	for y in range(lo.y, hi.y + 1):
		var line := "%4d " % y
		var load := "  "
		for x in range(lo.x, hi.x + 1):
			var b := World.object_at(Vector2i(x, y))
			var ch := "."
			var it := "."
			if b != null:
				ch = ">v<^"[b.facing] if b.cls() == "belt" else String(b.def_id).left(1).to_upper() if b.def_id != "pipe" else "+"
				if not b.data.get("items", []).is_empty():
					it = String(b.data["items"][0][0]).get_slice("_", 0).left(1) + ""
			line += ch
			load += it
		printerr(line, load)
	printerr("  first column x = ", lo.x)


# ---------------------------------------------------------------- placing

## Whether a building fits with a free cell all round, off any known deposit.
func roomy(def_id: String, at: Vector2i, facing: int, gap: int = 1) -> bool:
	if not World.can_place(def_id, at, facing)["ok"]:
		return false
	var f := Iso.footprint(Defs.buildings[def_id]["size"], facing)
	for y in range(at.y - gap, at.y + f.y + gap):
		for x in range(at.x - gap, at.x + f.x + gap):
			var c := Vector2i(x, y)
			if gap == 0 and _at_a_door(c):
				return false
			if World.object_at(c) != null or not World.is_seen(c) or World.terrain_at(c) != World.T.GROUND:
				return false
			if World.deposits.get(c, {}).get("found", false):
				return false
	return true


## Whether a cell lies right beside the one in front of a door. Filling these up would shut people in.
func _at_a_door(c: Vector2i) -> bool:
	for y in range(-2, 3):
		for x in range(-2, 3):
			var b := World.object_at(c + Vector2i(x, y))
			if b != null and b.cls() in ["habitat", "canteen", "medbay", "hub"]:
				var to: Vector2i = b.door()["to"]
				if maxi(absi(to.x - c.x), absi(to.y - c.y)) <= 1:
					return true
	return false


## Free spots around a cell, nearest first: [[distance, cell, facing]].
func spots(def_id: String, near: Vector2, reach: int = 14, gap: int = 1) -> Array:
	var out: Array = []
	var turns := 4 if Defs.buildings[def_id].get("rotatable", true) else 1
	var mid := Vector2i(near.round())
	for y in range(mid.y - reach, mid.y + reach + 1):
		for x in range(mid.x - reach, mid.x + reach + 1):
			for f in turns:
				var c := Vector2i(x, y)
				if roomy(def_id, c, f, gap):
					out.append([Iso.centre(c, Defs.buildings[def_id]["size"], f).distance_to(near) + f * 0.01, c, f])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out


func place(def_id: String, at: Vector2i, facing: int = 0, recipe: String = "") -> Building:
	if failed:
		return null
	if not World.is_unlocked(def_id):
		return fail("%s is not unlocked yet" % def_id)
	var b := World.place(def_id, at, facing, int(Defs.buildings[def_id]["params"].get("level", 0)))
	if b == null:
		return fail("cannot place %s at %s: %s" % [def_id, at, World.can_place(def_id, at, facing)["reason"]])
	if recipe != "" and not machines.set_recipe(b, recipe):
		return fail("%s cannot make %s" % [def_id, recipe])
	return b


func fail(why: String) -> Building:
	if not failed:
		failed = true
		printerr("  FAILED at %s: %s" % [clock(), why])
		report()
	return null


## Places a building on the nearest roomy spot.
func build(def_id: String, near: Vector2, recipe: String = "", gap: int = 1) -> Building:
	if failed:
		return null
	var list := spots(def_id, near, 14, gap)
	if list.is_empty():
		return fail("no room for %s near %s" % [def_id, near])
	return place(def_id, list[0][1], list[0][2], recipe)


## Lines for what may have to come by belt when no spot is near enough to everything.
const LINES := {
	"coal": ["coal", []], "iron_ingot": ["iron_ore", [["smelter", "iron_ingot"]]], "copper_ingot": ["copper_ore", [["smelter", "copper_ingot"]]],
	"iron_plate": ["iron_ore", [["smelter", "iron_ingot"], ["constructor", "iron_plate"]]],
	"iron_rod": ["iron_ore", [["smelter", "iron_ingot"], ["constructor", "iron_rod"]]],
	"copper_plate": ["copper_ore", [["smelter", "copper_ingot"], ["constructor", "copper_plate"]]],
	"concrete": ["limestone", [["constructor", "concrete"]]]}


## Places a machine that the crew feeds by hand on the roomy spot nearest to `near` from which they can carry: a
## store or a maker of every input within reach. What is out of reach comes by belt to a crate
## beside it, from a store that is full of it or else from the ground, or is made
## next to it, and without a store in reach for what it makes, a crate goes there too.
func build_fed(def_id: String, near: Vector2, recipe: String, gap: int = 1, must: String = "") -> Building:
	if failed:
		return null
	var needs := {}
	for item in Defs.recipes[recipe]["in"] if recipe != "" else Defs.buildings[def_id]["params"]["fuel"]:
		if crew.work.solid(item):
			needs[item] = _givers(item)
	var best := _fed_spot(def_id, near, needs, gap)
	if best.is_empty() or best[3] >= 1000.0:
		var wide := _fed_spot(def_id, near, needs, gap, 28)
		if not wide.is_empty() and (best.is_empty() or wide[3] < best[3]):
			best = wide
	if must != "":
		for tight in [gap, 0]:
			var only := _fed_spot(def_id, near, {must: needs[must]}, tight)
			if (best.is_empty() or best[2].has(must)) and not only.is_empty() and only[2].is_empty():
				var others: Array = needs.keys().filter(func(item: String) -> bool:
					var at := Iso.centre(only[0], Defs.buildings[def_id]["size"], only[1])
					return not needs[item].any(func(g: Building) -> bool: return g.centre().distance_to(at) <= crew.work.Reach.CELLS - 0.5))
				best = [only[0], only[1], others, 0.0]
		if not best.is_empty() and not best[2].has(must):
			best[3] = 0.0
	# Squeezed in between others rather than out of reach.
	if best.is_empty() or best[3] >= 100.0:
		var tight_one := _fed_spot(def_id, near, needs, 0, 28)
		if not tight_one.is_empty() and tight_one[2].is_empty():
			best = tight_one
	# Next to where there is some of what no line of raw materials can bring, however tight it is there.
	for tight in [gap, 0]:
		for item in needs:
			if LINES.has(item) or _simple(item):
				continue
			for g in needs[item]:
				if best.is_empty() or best[3] >= 1000.0:
					var other := _fed_spot(def_id, g.centre(), needs, tight)
					if not other.is_empty() and (best.is_empty() or other[3] < best[3]):
						best = other
	if best.is_empty():
		return fail("no room for %s near %s" % [def_id, near])
	var b := place(def_id, best[0], best[1], recipe)
	if b == null:
		return null
	for item in best[2]:
		if _shift(item, b) or _lead(item, b) or _bring(item, b.centre()) or _shape(item, b) or (not LINES.has(item) and _lead(item, b, true)):
			continue
		if not LINES.has(item):
			return fail("nobody can carry %s to %s at %s, there is some at %s" % [item, def_id, b.cell,
				needs.keys().map(func(i: String) -> Array: return [i, needs[i].map(func(g: Building) -> Vector2i: return g.cell)])])
		line_of(LINES[item][0], LINES[item][1], build("crate", b.centre() + (hub.centre() - b.centre()).limit_length(3.0)))
	if recipe != "":
		for item in Defs.recipes[recipe]["out"]:
			if crew.work.solid(item) and crew.work._drop_off(item, b.centre(), null, 1, 9.0) == null:
				build("crate", b.centre() + (hub.centre() - b.centre()).limit_length(4.0))
				break
	return b


## Whether there is a spot from which the crew reaches all that a recipe takes.
func can_feed(def_id: String, near: Vector2, recipe: String) -> bool:
	if failed:
		return false
	var needs := {}
	for item in Defs.recipes[recipe]["in"]:
		needs[item] = _givers(item)
	var spot := _fed_spot(def_id, near, needs, 0)
	return not spot.is_empty() and spot[2].is_empty()


## A machine as near to `near` as its parts can be carried, and a crate of its own for what it makes on the way from
## there to `to` (or `near`). Waits until there are `n` pieces, so that the next machine can count on them.
func relay(def_id: String, near: Vector2, recipe: String, n: int, to: Vector2 = Vector2.INF) -> Building:
	var b := build_fed(def_id, near, recipe)
	if b == null:
		return null
	var item: String = Defs.recipes[recipe]["out"].keys()[0]
	bring_out(b, item, to if to.is_finite() else near)
	finish_building(def_id, 900.0)
	power_up()
	until("%d %s" % [n, item], 900.0, func() -> bool: return World.stock(item) >= n)
	return b


## A crate for what a machine makes, as far towards `goal` as the crew carries it. No other store in reach takes it.
func bring_out(b: Building, item: String, goal: Vector2) -> void:
	if failed:
		return
	var best: Array = []
	var far := INF
	for s in spots("crate", b.centre(), 12, 0):
		var way := Vector2(s[1]).distance_to(goal)
		if s[2] == 0 and Vector2(s[1]).distance_to(b.centre()) <= crew.work.Reach.CELLS - 0.5 and way < far:
			far = way
			best = s
	if best.is_empty():
		fail("no room for a crate near %s" % b.cell)
		return
	_links[b.id] = true
	var crate := place("crate", best[1])
	_links[crate.id] = true
	World.set_filter(crate, [item])
	for s in World.of_class("storage", false):
		var only: Array = World.filter_of(s)
		# A store at the end of a belt has to go on taking what comes; the crew leaves it alone anyway.
		if s != crate and not ((_fed.has(s.id) or World.on_belt(s)) and only.is_empty()) and s.centre().distance_to(b.centre()) <= crew.work.Reach.CELLS and (only.is_empty() or only.has(item)):
			# What is made around it still has to go somewhere.
			var others: Array = []
			for m in World.of_class("machine"):
				if crew.work.hand_emptied(m) and m.centre().distance_to(s.centre()) <= crew.work.Reach.CELLS:
					others.append_array(Defs.recipes.get(m.recipe, {}).get("out", {}).keys())
			var held: Array = s.inv.keys()
			held.sort_custom(func(x: String, y: String) -> bool: return int(s.inv[x]) > int(s.inv[y]))
			var uniq := {}
			for k in others + held:
				# A filter that names bells or tone bars would fill the store with them.
				if k != item and crew.work.solid(k) and not Art.is_instrument(k) and k != "tone_bar":
					uniq[k] = true
			others = uniq.keys()
			World.set_filter(s, others.slice(0, World.filter_size(s)) if not others.is_empty() else ["iron_ore"])


## Moves machines that the crew feeds by hand and that lie out of reach of their parts to where they are close.
func keep_close() -> void:
	for b in World.of_class("machine"):
		if _links.has(b.id) or not crew.work.reach.too_far(b) or not Move.can_lift(b)["ok"] or range(b.ports().size()).any(func(i: int) -> bool:
				return b.ports()[i]["kind"] == "belt" and belts.port_connected(b, i)):
			continue
		var needs := {}
		for item in Defs.recipes[b.recipe]["in"]:
			if crew.work.solid(item):
				needs[item] = _givers(item)
		# Beside its crates already, which are empty just now: another spot there is no better, and it would wait anew.
		if needs.values().all(func(list: Array) -> bool:
				return list.any(func(g: Building) -> bool: return g.centre().distance_to(b.centre()) <= crew.work.Reach.CELLS)):
			continue
		for tight in [1, 0]:
			var s := _fed_spot(b.def_id, b.centre(), needs, tight)
			if not s.is_empty() and s[2].is_empty():
				Move.apply(b, s[0], s[1], 0)
				break


## Parts for machines that have waited for them for a minute: from a store further off, by belt, or from a new line.
func keep_fed() -> void:
	for b in World.of_class("machine"):
		if machines.state_of(b) != machines.State.STARVED or not crew.work.hand_fed(b):
			_waiting.erase(b.id)
			continue
		if not _waiting.has(b.id):
			_waiting[b.id] = Sim.time
		if Sim.time - _waiting[b.id] < 60.0:
			continue
		var takes: Dictionary = Defs.recipes[b.recipe]["in"]
		for item: String in takes:
			if not crew.work.solid(item) or int(b.inbuf.get(item, 0)) >= int(takes[item]) or Sim.time - _seen_to.get(item, -1e9) < 240.0:
				continue
			if World.of_class("storage").any(func(s: Building) -> bool:
					return int(s.inv.get(item, 0)) >= 4 and s.centre().distance_to(b.centre()) <= crew.work.Reach.CELLS):
				continue
			_seen_to[item] = Sim.time
			_waiting[b.id] = Sim.time
			if not (_shift(item, b, true) or _bring(item, b.centre())) and LINES.has(item) and have("iron_ingot", 40) and have("iron_rod", 10) and crew.work.sites.size() < 6:
				if not extra_line(LINES[item][0], LINES[item][1], b.centre()):
					extra_line(LINES[item][0], LINES[item][1])
			return


## One more generator when the grid runs short.
func keep_power() -> void:
	var s: Dictionary = Sim.sys("power").summary()
	if s["gen"] < s["use"] and World.of_class("generator", false).all(func(b: Building) -> bool: return b.built):
		coal_power()


## A crate of its own for goods that no store near their machine has room for, while there is little of them.
func keep_room() -> void:
	for b in World.of_class("machine"):
		if machines.state_of(b) != machines.State.BLOCKED or not crew.work.hand_emptied(b):
			continue
		for item in b.outbuf:
			if int(b.outbuf[item]) < 1 or not crew.work.solid(item) or have(item, 10 if Art.is_instrument(item) else 20) or item == "tone_bar":
				continue
			# A whole crate for bells would only turn the iron into more bells: instruments share one.
			var takes: Array = [item]
			if Art.is_instrument(item):
				for other in ["bell", "chime_set", "cymbal"]:
					if other != item:
						takes.append(other)
			if crew.work._drop_off(item, b.centre(), null, 1, crew.work.Reach.CELLS) != null or crew.work.sites.values().any(func(s: Building) -> bool:
					return World.filter_of(s).has(item) and s.centre().distance_to(b.centre()) <= crew.work.Reach.CELLS):
				continue
			for s in spots("crate", b.centre(), 11, 0):
				if Vector2(s[1]).distance_to(b.centre()) <= crew.work.Reach.CELLS - 0.5 and clear_of_exits(s[1]):
					World.set_filter(place("crate", s[1], s[2]), takes)
					break


## Whether no machine or miner puts its goods out on a cell.
func clear_of_exits(cell: Vector2i) -> bool:
	for d in SIDE:
		var b := World.object_at(cell + d)
		if b != null and b.cls() in ["machine", "miner"] and b.ports().any(func(p: Dictionary) -> bool: return p["to"] == cell):
			return false
	return true


## The plain miners on an ore, the oldest first.
func miners_of(item: String) -> Array:
	var out: Array = World.of_class("miner").filter(func(b: Building) -> bool: return b.def_id == "miner" and b.data.get("item", "") == item)
	out.sort_custom(func(x: Building, y: Building) -> bool: return x.id < y.id)
	return out


## Puts a stronger miner where one stands.
func stronger(b: Building) -> void:
	var at := b.cell
	var facing := b.facing
	World.remove(b, true)
	place("miner_2", at, facing)


## goods towards `goal`. Null when there is none.
func switch_over(old: String, new: String, goal: Vector2) -> Building:
	if failed:
		return null
	var able: Array = World.of_class("machine").filter(func(b: Building) -> bool: return b.recipe == old)
	able.sort_custom(func(x: Building, y: Building) -> bool: return x.centre().distance_to(goal) < y.centre().distance_to(goal))
	for b: Building in able:
		# From further away the goods would end out of reach of what they are joined with.
		if b.centre().distance_to(goal) < crew.work.Reach.CELLS * 2.5 and Defs.recipes[new]["in"].keys().all(func(item: String) -> bool:
				return _givers(item).any(func(g: Building) -> bool: return g != b and g.centre().distance_to(b.centre()) < crew.work.Reach.CELLS)):
			machines.set_recipe(b, new)
			bring_out(b, new, goal)
			until("the first of " + new, 900.0, func() -> bool: return World.stock(new) > 0)
			return b
	return null


## A crate within reach of both a machine and one that makes an item, for that item. With `any` also when it had one.
func _lead(item: String, to: Building, any: bool = false) -> bool:
	for m in World.of_class("machine"):
		if not Defs.recipes.get(m.recipe, {}).get("out", {}).has(item) or not crew.work.hand_emptied(m) or (_links.has(m.id) and not any):
			continue
		if m.centre().distance_to(to.centre()) < crew.work.Reach.CELLS * 2.0 - 2.0:
			bring_out(m, item, to.centre())
			return true
	return false


## Stores with some of an item that can be moved without breaking a line.
func _loose(item: String, any: bool = false) -> Array:
	return World.of_class("storage").filter(func(s: Building) -> bool:
		return s.def_id in ["pallet", "crate", "container"] and int(s.inv.get(item, 0)) >= 5 and (any or not _links.has(s.id)) \
				and not _fed.has(s.id) and not World.on_belt(s) and Move.can_lift(s)["ok"])


## Moves a store with plenty of an item, and all that is in it, to within reach of a machine, in steps. With `any` also one that
## its maker counts on: that gets a new one.
func _shift(item: String, to: Building, any: bool = false) -> bool:
	var from := _loose(item, any)
	from.sort_custom(func(x: Building, y: Building) -> bool: return int(x.inv[item]) > int(y.inv[item]))
	# The fullest that finds a place there: a large one does not always.
	for s in from.slice(0, 3 if any else 1):
		for spot in spots(s.def_id, to.centre(), 11, 0):
			var goal := Iso.centre(spot[1], s.def["size"], spot[2])
			if goal.distance_to(to.centre()) > crew.work.Reach.CELLS - 0.5 or not clear_of_exits(spot[1]):
				continue
			var near := _closer(s, goal)
			if near != null and Move.check(near, spot[1], spot[2], 0)["ok"]:
				_links[Move.apply(near, spot[1], spot[2], 0).id] = true
				return true
			break
	return false


## Moves a store that is not empty towards a place, no further at a time than the game allows, until the place is in
## reach. Null when there is no spot on the way.
func _closer(s: Building, goal: Vector2) -> Building:
	while s.centre().distance_to(goal) > crew.work.Reach.CELLS:
		var best: Array = []
		for spot in spots(s.def_id, s.centre(), 12, 0):
			var at := Iso.centre(spot[1], s.def["size"], spot[2])
			if at.distance_to(goal) < s.centre().distance_to(goal) - 1.0 and (best.is_empty() or at.distance_to(goal) < best[0]) \
					and clear_of_exits(spot[1]) and Move.check(s, spot[1], spot[2], 0)["ok"]:
				best = [at.distance_to(goal), spot[1], spot[2]]
		if best.is_empty():
			return null
		s = Move.apply(s, best[1], best[2], 0)
	return s


## A belt from the nearest store that holds little else than `item` to a new crate at a place.
func _bring(item: String, at: Vector2) -> bool:
	var from: Array = World.of_class("storage").filter(func(s: Building) -> bool:
		return s.def_id != "pallet" and int(s.inv.get(item, 0)) >= 20 and int(s.inv[item]) >= s.count(s.inv) * 0.9)
	from.sort_custom(func(x: Building, y: Building) -> bool: return x.centre().distance_to(at) < y.centre().distance_to(at))
	return from.slice(0, 3).any(func(s: Building) -> bool: return belt_crate(s, at) != null)


## A belt from a building to a new crate near a place. Null when no belt gets there.
func belt_crate(from: Building, near: Vector2) -> Building:
	for spot in spots("crate", near, 7).slice(0, 12):
		var crate := place("crate", spot[1], spot[2])
		if not connect_up("belt", from, crate, true).is_empty():
			return crate
		World.remove(crate, true)
		if failed:
			return null
	return null


## Made from one thing alone in a small machine.
static func _simple(item: String) -> bool:
	var r: Dictionary = Defs.recipes.get(item, {})
	return r.get("machine", "") in ["constructor", "bell_foundry"] and r["in"].size() == 1


## A machine of its own for `item`, where the crew can feed it from a store and carry on to `b`.
func _shape(item: String, b: Building) -> bool:
	var r: Dictionary = Defs.recipes.get(item, {})
	var def_id: String = r.get("machine", "")
	if not _simple(item):
		return false
	var from: String = r["in"].keys()[0]
	var spot := _fed_spot(def_id, b.centre(), {from: _givers(from)}, 1)
	if spot.is_empty() or not spot[2].is_empty() or Vector2(spot[0]).distance_to(b.centre()) > crew.work.Reach.CELLS - 1.5:
		return false
	return place(def_id, spot[0], spot[1], item) != null


## No belt passes where the goods would come out.
func _open_exit(def_id: String, cell: Vector2i, facing: int) -> bool:
	var ghost := Building.new()
	ghost.def = Defs.buildings[def_id]
	ghost.cell = cell
	ghost.facing = facing
	return ghost.ports().all(func(p: Dictionary) -> bool: return p["io"] != "out" or World.object_at(p["to"]) == null)


## [cell, facing, items out of reach] of the nearest spot with the fewest things out of reach.
func _fed_spot(def_id: String, near: Vector2, needs: Dictionary, gap: int, reach: int = 18) -> Array:
	var best: Array = []
	var best_score := 1e9
	# A store that can be moved is the least trouble.
	var movable: Array = needs.keys().filter(func(item: String) -> bool: return not _loose(item).is_empty())
	for s in spots(def_id, near, reach, gap):
		if gap == 0 and not _open_exit(def_id, s[1], s[2]):
			continue
		var at := Iso.centre(s[1], Defs.buildings[def_id]["size"], s[2])
		var missing: Array = needs.keys().filter(func(item: String) -> bool:
			return not needs[item].any(func(b: Building) -> bool: return b.centre().distance_to(at) <= crew.work.Reach.CELLS - 0.5))
		# What no line can bring counts far more.
		var score: float = s[0]
		for item in missing:
			score += 50.0 if movable.has(item) else 100.0 if LINES.has(item) or _simple(item) else 1000.0
		if score < best_score:
			best_score = score
			best = [s[1], s[2], missing, score]
	return best


## Stores with some of an item, and machines that make it and are emptied by hand. Only those
## with plenty, if there are any.
func _givers(item: String) -> Array:
	var stores: Array = World.of_class("storage")
	# Where it keeps coming, not where some was left over.
	var own := World.of_class("storage", false).filter(func(b: Building) -> bool: return _links.has(b.id) and World.filter_of(b) == [item])
	if not own.is_empty():
		return own
	var full := stores.filter(func(b: Building) -> bool: return int(b.inv.get(item, 0)) >= 20)
	if not full.is_empty():
		return full
	return stores.filter(func(b: Building) -> bool: return int(b.inv.get(item, 0)) >= 1) \
			+ World.buildings.values().filter(func(b: Building) -> bool:
				return Defs.recipes.get(b.recipe, {}).get("out", {}).has(item) and crew.work.hand_emptied(b))


## Cables for whatever is new.
func power_up() -> void:
	if failed:
		return
	cable_up()
	finish_building("more cables", 900.0)


## Lays belts or pipes between two buildings. Returns the pieces, empty when there is no way.
## With clean = true also when it would run past the exit of another machine, which would put its goods on it.
func connect_up(def_id: String, from: Building, to: Building, clean: bool = false) -> Array:
	var plan: Array = belts.plan_route(def_id, from.cell, to.cell, 0)
	if clean and not _clean(plan, from):
		return []
	var out: Array = []
	for p in plan:
		var b := World.place(p["def_id"], p["cell"], int(p["facing"]), int(p["level"]))
		if b == null:
			fail("route piece did not fit at %s" % p["cell"])
			return []
		out.append(b)
	if not out.is_empty():
		_fed[to.id] = true
	return out


func _clean(plan: Array, from: Building) -> bool:
	var at := {}
	for p in plan:
		at[p["cell"]] = true
	for id in World.buildings:
		var b: Building = World.buildings[id]
		if b != from and b.cls() in ["machine", "miner"]:
			for p in b.ports():
				if p["io"] == "out" and p["kind"] == "belt" and at.has(p["to"]):
					return false
	return true


## Places a building near `near` in a spot and turn from which it can be joined to `from` (and to `to` when
## given) with short routes, and lays them. With lay = false the way is only kept in mind.
func join(def_id: String, recipe: String, from: Building, near: Vector2, to: Building = null, line: String = "belt", lay: bool = true) -> Building:
	if failed:
		return null
	var s := _joint(def_id, from, near, to, line)
	if s.is_empty():
		return fail("nowhere to put %s so that a %s reaches it" % [def_id, line])
	var b := place(def_id, s[1], s[2], recipe)
	if b == null or (lay and connect_up(line, from, b).is_empty()):
		return fail("no route to %s" % def_id)
	return b


func _joint(def_id: String, from: Building, near: Vector2, to: Building, line: String, gap: int = 1) -> Array:
	var best: Array = []
	var best_len := 1 << 30
	var tried := 0
	for s in spots(def_id, near, 10, gap):
		var b := World.place(def_id, s[1], s[2])
		var n := _length(line, from, b)
		if n > 0 and to != null:
			var m := _length(line, b, to)
			n = n + m if m > 0 else 0
		World.remove(b, false)
		if n > 0 and n * 2 + int(s[0]) < best_len:
			best_len = n * 2 + int(s[0])
			best = s
		tried += 1
		if tried > 40 and not best.is_empty() or tried > 100:
			break
	return best


## A store of its own for a new belt, on the way from `near` to the hub.
func sink(near: Vector2) -> Building:
	return build("crate", near + (hub.centre() - near).limit_length(9.0))


## A line: miner on `item`, then the given [building, recipe] pairs, then `to` (or a sink), all joined by belts.
## Tries one deposit cell after the other until everything fits.
func line_of(item: String, stops: Array, to: Building = null, miner: String = "miner") -> Array:
	if failed:
		return []
	var tried := {}
	for round in 4:
		for open_first in [true, false]:
			for spot in _miner_spots(item, miner, open_first).filter(func(s: Array) -> bool: return not tried.has(s)).slice(0, 5):
				tried[spot] = true
				var made := _try_line(spot, stops, to, miner)
				if not made.is_empty():
					return made
		if failed or not prospect(item, 400.0, true):
			return []
	fail("no room for a line from %s" % item)
	return []


## One more line if there is a deposit in sight and room for the belts: to a crate near `near` or, without it, on the
## way to the hub. Returns whether it was laid.
func extra_line(item: String, stops: Array, near: Vector2 = Vector2.INF) -> bool:
	if not near.is_finite():
		return _miner_spots(item, "miner", false).slice(0, 10).any(func(s: Array) -> bool:
			return not failed and not _try_line(s, stops, null, "miner").is_empty())
	for end in spots("crate", near, 9).filter(func(s: Array) -> bool: return s[2] == 0).slice(0, 8):
		var crate := place("crate", end[1])
		for s in _miner_spots(item, "miner", false).slice(0, 10):
			if not failed and not _try_line(s, stops, crate, "miner").is_empty():
				return true
		World.remove(crate, true)
	return false


## A coal miner with a generator of its own beside it.
func coal_power() -> Building:
	if failed:
		return null
	# From the next spot where a belt finds no way out of the first, and from another deposit when one is fenced in.
	for round in 3:
		for strict in [true, false]:
			for spot in _miner_spots("coal", "miner", strict).slice(0, 8):
				var coal := World.place("miner", spot[0], spot[1])
				var s := _joint("coal_generator", coal, coal.centre() + (hub.centre() - coal.centre()).limit_length(4.0), null, "belt")
				var g: Building = null if s.is_empty() else place("coal_generator", s[1], s[2])
				if g != null and not connect_up("belt", coal, g, true).is_empty():
					return g
				if g != null:
					World.remove(g, true)
				World.remove(coal, true)
		if not prospect("coal", 400.0, true):
			return null
	return fail("no coal that a generator can be joined to")


func _try_line(spot: Array, stops: Array, to: Building, miner: String) -> Array:
	var before: Array = World.buildings.keys()
	var prev := World.place(miner, spot[0], spot[1])
	var made: Array = [prev]
	var end := to if to != null else sink(prev.centre())
	var ok := end != null
	for i in stops.size():
		if not ok:
			break
		var near: Vector2 = prev.centre() + (end.centre() - prev.centre()).limit_length(3.5)
		var s := _joint(stops[i][0], prev, near, end if i == stops.size() - 1 else null, "belt")
		ok = not s.is_empty()
		if ok:
			var b := place(stops[i][0], s[1], s[2], stops[i][1])
			ok = b != null and not connect_up("belt", prev, b, true).is_empty()
			prev = b
			made.append(b)
	if ok and not connect_up("belt", prev, end, true).is_empty():
		return made
	for id in World.buildings.keys():
		if not before.has(id):
			World.remove(World.buildings[id], true)
	return []


func _length(line: String, from: Building, to: Building) -> int:
	return belts.plan_route(line, from.cell, to.cell, 0).size()


## Free cells of a found and uncovered deposit, nearest to the hub first.
func deposit_cells(item: String) -> Array:
	var out: Array = []
	for c in World.deposits:
		var d: Dictionary = World.deposits[c]
		if d["item"] == item and d["found"] and World.is_seen(c) and World.object_at(c) == null:
			out.append(c)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - hub.cell).length_squared() < (b - hub.cell).length_squared())
	return out


## [[cell, facing]] where a miner can stand with its output on open ground, best first.
func _miner_spots(item: String, def_id: String, strict: bool) -> Array:
	var out: Array = []
	for c: Vector2i in deposit_cells(item):
		for f in 4:
			if not World.can_place(def_id, c, f)["ok"]:
				continue
			var ghost := Building.new()
			ghost.def = Defs.buildings[def_id]
			ghost.cell = c
			ghost.facing = f
			var to: Vector2i = ghost.ports()[0]["to"]
			if World.object_at(to) == null and World.terrain_at(to) == World.T.GROUND and World.is_seen(to) \
					and not (strict and World.deposits.has(to)):
				out.append([c, f])
	return out


## Puts a miner on the nearest free deposit cell.
func mine(item: String, def_id: String = "miner") -> Building:
	if failed:
		return null
	for round in 4:
		for strict in [true, false]:
			var list := _miner_spots(item, def_id, strict)
			if not list.is_empty():
				return place(def_id, list[0][0], list[0][1])
		if not prospect(item, 400.0, true):
			return null
	return fail("no free %s deposit" % item)


# ---------------------------------------------------------------- orders

func built(list: Array) -> bool:
	return list.all(func(b: Building) -> bool: return b != null and b.built)


func all_built() -> bool:
	return crew.work.sites.is_empty()


func finish_building(what: String, seconds: float = 300.0) -> bool:
	return until("building " + what, seconds, all_built)


func have(item: String, n: int) -> bool:
	return World.stock(item) >= n


## Starts a milestone and waits until the crew has brought all of it to the hub.
func buy(id: String, seconds: float = 600.0) -> bool:
	if failed or not start(id):
		return false
	if not until("milestone %s" % id, seconds, func() -> bool: return World.milestones_done.has(id)):
		printerr("  the hub still needs %s" % progress.missing(id))
		return false
	stage("%s %s" % [id, Defs.milestones[id]["name"]])
	return true


func start(id: String) -> bool:
	if World.milestones_done.has(id) or progress.collect(id):
		return true
	fail("milestone %s cannot be started: %s" % [id, progress.can_collect(id)["reason"]])
	return false


func near_hub(dx: float, dy: float) -> Vector2:
	return hub.centre() + Vector2(dx, dy)


## Walks astronauts out and scans until a deposit of `item` is found, then goes there so it can be built on.
## With more = true another one than those known.
func prospect(item: String, seconds: float = 400.0, more: bool = false) -> bool:
	if failed or (not more and not deposit_cells(item).is_empty()):
		return not failed
	if not explore.scannable().has(item):
		fail("%s cannot be scanned for yet" % item)
		return false
	var who: Object = _idle_one()
	explore.scan(who, item)
	# In rings of six directions, each time going on from where the last search for this item ended.
	var ring: int = _searched.get(item, 0)
	var known := {}
	if more:
		for c in deposit_cells(item):
			known[c] = true
	var is_new := func(c: Vector2i) -> bool: return not known.has(c) and World.object_at(c) == null
	while not _found_dark(item).any(is_new):
		ring += 1
		if ring > 24:
			fail("no %s found anywhere near" % item)
			return false
		if who.water < 0.5 and _idle_one().water > who.water:
			crew.send_to(who, World.start_cell)
			who = _idle_one()
		var to := Vector2i((Vector2(World.start_cell) + Vector2.from_angle(ring * TAU / 6.0) * (18.0 + 14.0 * int((ring - 1) / 6))).round())
		crew.send_to(who, to)
		if not until("walking out to look for " + item, 120.0, func() -> bool: return who.job.is_empty() or who.job["steps"].size() < 2):
			return false
		explore.scan(who, item)
		_searched[item] = ring
	var cell: Vector2i = _found_dark(item).filter(is_new)[0]
	crew.send_to(who, cell)
	return until("uncovering " + item, seconds, func() -> bool: return World.is_seen(cell))


func _found_dark(item: String) -> Array:
	var out: Array = []
	for c in World.deposits:
		if World.deposits[c]["item"] == item and World.deposits[c]["found"]:
			out.append(c)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - hub.cell).length_squared() < (b - hub.cell).length_squared())
	return out


func _idle_one() -> Object:
	var best: Object = null
	for a in crew.astronauts:
		if a.able() and a.job.is_empty() and (best == null or a.water > best.water):
			best = a
	if best != null:
		return best
	for a in crew.astronauts:
		if a.able():
			return a
	return null


## A machine that was moved or built since has no cable: it gets one as soon as the parts are there, as the coach asks.
func keep_cables() -> void:
	var power: Object = Sim.sys("power")
	if _cabling or not World.flags.get("power_grid", false):
		return
	for b: Building in power.unserved():
		var way: Dictionary = power.way_to(b)
		if way.is_empty():
			continue
		if way["box"].x >= 0:
			var swap := [["power_pole", World.buried_at(way["box"])]]
			if Swap.short_of(swap) == "":
				Swap.apply(swap)
		elif have("copper_ingot", way["path"].size()):
			power.lay(belts.plan_route("cable", way["from"], b.cell, 0))
		return


## Cables until everything that uses power is joined to a generator and all generators are on one network. Each starts
## at the nearest generator, box or cable, with a junction box where a cable has to split.
func cable_up() -> void:
	_cabling = true
	_lay_cables()
	_cabling = false


func _lay_cables() -> void:
	var power: Object = Sim.sys("power")
	for i in 400:
		if failed:
			return
		var left: Array = power.apart() + power.unserved()
		if left.is_empty():
			return
		var b: Building = left[0]
		var way: Dictionary = power.way_to(b)
		if way.is_empty():
			fail("no way for a cable to %s at %s" % [b.def_id, b.cell])
			return
		if way["box"].x >= 0:
			var swap := [["power_pole", World.buried_at(way["box"])]]
			if not until("parts for a junction box", 600.0, func() -> bool: return Swap.short_of(swap) == ""):
				return
			if Swap.apply(swap).is_empty():
				fail("no junction box at %s" % way["box"])
				return
			# The box alone may do.
			continue
		var line: Array = belts.plan_route("cable", way["from"], b.cell, 0)
		if line.is_empty() or power.lay(line).size() < line.size():
			fail("the cable from %s to %s does not fit" % [way["from"], b.cell])
			return
	fail("the cables never end")
