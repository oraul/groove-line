extends RefCounted
## A scripted player: it only does what a finger can do (place blueprints on allowed spots, buy milestones,
## choose recipes, scan, send astronauts) and lets time run. Used by tests/playthrough.gd and by the
## play_base scenario. Works on any map seed.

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
## The store in the middle of the place where the crew works by hand, once there is one.
var yard: Building = null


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
			printerr("  %s: %s collapsed (food %.2f, water %.2f)" % [clock(), a.name, a.food, a.water])
		elif a.state != "collapsed":
			_down.erase(a.name)
		if not a.owns.is_empty() and not owners.has(a.name):
			owners[a.name] = Sim.time
			if not quiet:
				print("  %7s  + %s owns %s" % [clock(), a.name, a.owns["item"]])
	deaths = crew.graves.size()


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
			if World.object_at(c) != null or not World.is_seen(c) or World.terrain_at(c) != World.T.GROUND:
				return false
			if World.deposits.get(c, {}).get("found", false):
				return false
	return true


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


## A container on open ground not far from the hub, with room around it for many machines within reach of it.
func lay_out_yard() -> void:
	var best := Vector2.ZERO
	var most := -1e9
	# Not far from what will be mined for it.
	var ores: Array = ["iron_ore", "coal", "copper_ore"].map(func(item: String) -> Array: return deposit_cells(item))
	for ring: float in [14.0, 18.0, 22.0, 26.0]:
		for i in 24:
			var at := hub.centre() + Vector2.from_angle(i * TAU / 24.0) * ring
			var room := 0
			for y in range(-8, 9):
				for x in range(-8, 9):
					var c := Vector2i(at) + Vector2i(x, y)
					room += int(World.is_seen(c) and World.object_at(c) == null and World.terrain_at(c) == World.T.GROUND and not World.deposits.has(c))
			var score := room - ring * 3.0
			for cells: Array in ores:
				var way := 40.0
				for c: Vector2i in cells:
					way = minf(way, at.distance_to(c))
				score -= way * 3.0
			if score > most:
				most = score
				best = at
	yard = build("container", best)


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
func build_fed(def_id: String, near: Vector2, recipe: String, gap: int = 1) -> Building:
	if failed:
		return null
	var needs := {}
	for item in Defs.recipes[recipe]["in"] if recipe != "" else Defs.buildings[def_id]["params"]["fuel"]:
		if crew.work.solid(item):
			needs[item] = _givers(item)
	var best := _fed_spot(def_id, near, needs, gap)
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
		if _bring(item, yard.centre() if yard != null else b.centre()) or _shape(item, b):
			continue
		if not LINES.has(item):
			return fail("nobody can carry %s to %s at %s" % [item, def_id, b.cell])
		line_of(LINES[item][0], LINES[item][1], build("crate", yard.centre() if yard != null else b.centre() + (hub.centre() - b.centre()).limit_length(3.0)))
	if recipe != "":
		for item in Defs.recipes[recipe]["out"]:
			if crew.work.solid(item) and crew.work._drop_off(item, b.centre(), null, 1, 9.0) == null:
				build("crate", b.centre() + (hub.centre() - b.centre()).limit_length(4.0))
				break
	return b


## A belt from the nearest store that holds little else than `item` to a new crate at a place.
func _bring(item: String, at: Vector2) -> bool:
	var from: Array = World.of_class("storage").filter(func(s: Building) -> bool:
		return s.def_id != "pallet" and int(s.inv.get(item, 0)) >= 20 and int(s.inv[item]) >= s.count(s.inv) * 0.9)
	from.sort_custom(func(x: Building, y: Building) -> bool: return x.centre().distance_to(at) < y.centre().distance_to(at))
	return from.slice(0, 3).any(func(s: Building) -> bool: return belt_crate(s, at) != null)


## Makes sure that a raw part comes to the yard by belt.
func supply_yard(item: String) -> void:
	if not _givers(item).any(func(b: Building) -> bool: return b.centre().distance_to(yard.centre()) < 6.0) and not _bring(item, yard.centre()) \
			and not _shape(item, yard):
		line_of(LINES[item][0], LINES[item][1], build("crate", yard.centre()))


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
func _fed_spot(def_id: String, near: Vector2, needs: Dictionary, gap: int) -> Array:
	var best: Array = []
	var best_score := 1e9
	for s in spots(def_id, near, 18, gap):
		if gap == 0 and not _open_exit(def_id, s[1], s[2]):
			continue
		var at := Iso.centre(s[1], Defs.buildings[def_id]["size"], s[2])
		var missing: Array = needs.keys().filter(func(item: String) -> bool:
			return not needs[item].any(func(b: Building) -> bool: return b.centre().distance_to(at) <= crew.work.Reach.CELLS - 0.5))
		# What no line can bring counts far more.
		var score: float = s[0]
		for item in missing:
			score += 100.0 if LINES.has(item) or _simple(item) else 1000.0
		if score < best_score:
			best_score = score
			best = [s[1], s[2], missing, score]
	return best


## Stores with some of an item, and machines that make it and are emptied by hand. Before there is a yard only
## those with plenty, if there are any.
func _givers(item: String) -> Array:
	var stores: Array = World.of_class("storage")
	var full := stores.filter(func(b: Building) -> bool: return int(b.inv.get(item, 0)) >= 20)
	if yard == null and not full.is_empty():
		return full
	# A few pieces of something that a line can bring are only left over from something else.
	var least := (20 if LINES.has(item) else 5) if yard != null else 1
	return stores.filter(func(b: Building) -> bool: return int(b.inv.get(item, 0)) >= least) \
			+ World.buildings.values().filter(func(b: Building) -> bool:
				return Defs.recipes.get(b.recipe, {}).get("out", {}).has(item) and crew.work.hand_emptied(b))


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


func buy(id: String, seconds: float = 600.0) -> bool:
	if not until("milestone %s (%s)" % [id, progress.can_buy(id)["reason"]], seconds, func() -> bool: return progress.can_buy(id)["ok"]):
		return false
	progress.buy(id)
	stage("%s %s" % [id, Defs.milestones[id]["name"]])
	return true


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


## Poles from a generator until every consumer is in reach: each new pole goes where it covers most of what is
## left while still in reach of the last ones.
func cover_with_poles(source: Building, pole: String = "power_pole") -> void:
	var power: Object = Sim.sys("power")
	var reach := int(Defs.buildings[pole]["params"]["range"])
	var link := int(Defs.buildings[pole]["params"]["link"])
	var left: Array = World.buildings.values().filter(func(b: Building) -> bool: return power._is_consumer(b) or (b.cls() == "generator" and b != source))
	var poles: Array = World.of_class("pole", false)
	left = left.filter(func(b: Building) -> bool: return not poles.any(func(p: Building) -> bool: return power.gap(p, b) <= reach))
	while not left.is_empty() and not failed:
		var goal: Building = null
		var from: Building = null
		var d := 1 << 30
		for b in left:
			for p in (poles if not poles.is_empty() else [source]):
				var g: int = power.gap(p, b)
				if g < d:
					d = g; goal = b; from = p
		# The spot in reach of the last pole that is best placed for the goal.
		var step := link if not poles.is_empty() else 3
		var best := Vector2i(-1, -1)
		var best_score := 1e9
		for y in range(-step, step + 1):
			for x in range(-step, step + 1):
				var c := from.cell + Vector2i(x, y)
				if not World.can_place(pole, c)["ok"] or World.deposits.get(c, {}).get("found", false):
					continue
				var tight := 0
				for s in SIDE:
					if World.object_at(c + s) != null:
						tight += 1
				var gain := 0
				for b in left:
					if maxi(absi(b.cell.x - c.x), absi(b.cell.y - c.y)) <= reach:
						gain += 1
				var score: float = goal.centre().distance_to(Vector2(c)) * 1.0 - gain * 1.5 + tight * 2.0
				if score < best_score:
					best_score = score
					best = c
		if best.x < 0:
			fail("no spot for a pole near %s" % from.cell)
			return
		var p := place(pole, best)
		poles.append(p)
		if poles.size() > 80:
			fail("too many poles")
			return
		left = left.filter(func(b: Building) -> bool: return power.gap(p, b) > reach)
