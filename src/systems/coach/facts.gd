extends RefCounted
## What the coach knows about the colony. Buildings are indexed as they come and go, so a refresh only
## touches storage, blueprints and machines, never the whole map.

const Words := preload("res://src/systems/coach/words.gd")
const NONE := Vector2i(-1, -1)
## Long lines of these are only counted once built, never walked through.
const PLAIN := ["belt", "pipe", "cable", "track", "foundation", "platform", "walkway", "deco"]
const SEARCH := 40
const CLEAR := 2
## What the crew carries by hand is looked for this close: a little less than they walk for it (crew/reach.gd).
const NEAR := 11.5
## So much of something in a store is worth standing beside.
const ENOUGH := 10
## Seconds without a delivery before a plan that somebody could not get to counts as out of reach.
const CUT_OFF := 30.0

## class -> {id: Building}, built ones of every class outside PLAIN.
var by_class: Dictionary = {}
## class -> how many are built, PLAIN ones included.
var counts: Dictionary = {}
## id -> Building, blueprints.
var sites: Dictionary = {}
## id -> [Sim.time, units still wanted]: since when a blueprint has not received anything.
var site_since: Dictionary = {}
## Item -> how many are in storage where the crew may take them.
var stock: Dictionary = {}
## Item -> how many lie in stores that the player keeps the crew out of.
var shut: Dictionary = {}
## Item -> what lies in stores the crew may take from for a machine it feeds by hand.
var free: Dictionary = {}
## Item -> how many astronauts have in their hands.
var carried: Dictionary = {}

var _known: Dictionary = {}
var _stale: bool = true
## "definition|cell" -> a free spot found earlier.
var _spots: Dictionary = {}


func connect_world() -> void:
	World.building_added.connect(_index)
	World.building_changed.connect(_index)
	World.building_removed.connect(_forget)
	World.world_reset.connect(_restart)
	World.world_loaded.connect(_restart)


func _restart() -> void:
	_stale = true
	forget_spots()


## Something new was found on the map: look again for places.
func forget_spots() -> void:
	_spots.clear()


func _index(b: Building) -> void:
	if _stale or _known.get(b.id) == b.built:
		return
	_forget(b)
	_known[b.id] = b.built
	if not b.built:
		sites[b.id] = b
		site_since[b.id] = [Sim.time, b.count(b.wants)]
		return
	var c := b.cls()
	counts[c] = int(counts.get(c, 0)) + 1
	if not PLAIN.has(c):
		if not by_class.has(c):
			by_class[c] = {}
		by_class[c][b.id] = b


func _forget(b: Building) -> void:
	if _stale or not _known.has(b.id):
		return
	var c := b.cls()
	if _known[b.id]:
		counts[c] = int(counts.get(c, 0)) - 1
		if by_class.has(c):
			by_class[c].erase(b.id)
	_known.erase(b.id)
	sites.erase(b.id)
	site_since.erase(b.id)


func refresh() -> void:
	if _stale:
		_stale = false
		for d in [by_class, counts, sites, site_since, _known]:
			d.clear()
		for id in World.buildings:
			_index(World.buildings[id])
	stock.clear()
	free.clear()
	shut.clear()
	for c in World.STORAGE_CLASSES:
		for b in built(c):
			for k in b.inv:
				# A building site, the hub and the tower have their parts from any store; machines fed by hand do not.
				stock[k] = int(stock.get(k, 0)) + int(b.inv[k])
				var book := free if gives(b, k) else shut
				book[k] = int(book.get(k, 0)) + int(b.inv[k])
	carried.clear()
	for a in crew_list():
		var load: Variant = a.get("carry")
		if a.alive and load is Dictionary:
			for k in load:
				carried[k] = int(carried.get(k, 0)) + int(load[k])
	for id in sites:
		var left: int = sites[id].count(sites[id].wants)
		if site_since[id][1] != left:
			site_since[id] = [Sim.time, left]


# ---------------------------------------------------------------- stock and buildings

func have(item: String) -> int:
	return int(stock.get(item, 0))


## Whether the crew may take an item out of a store. Water, food and what the store was not meant for they always may.
static func gives(b: Building, item: String) -> bool:
	return b.cls() != "storage" or World.hauled(b, item)


## Whether the crew may bring an item to a store.
static func takes(b: Building, item: String) -> bool:
	return World.brings_to(b, item)


## Whether a machine fed by hand lacks an item that lies in stores for belts only, and no more of it comes to hand.
func is_shut(item: String, need: int = 1) -> bool:
	if not shut.has(item) or int(free.get(item, 0)) + int(carried.get(item, 0)) >= need:
		return false
	return not (makers(item) + diggers(item)).any(func(b: Building) -> bool:
		var busy: bool = b.data.get("working", false) or int(b.outbuf.get(item, 0)) > 0 or float(b.data.get("share", 0.0)) > 0.1
		return busy and not (has_port(b, "out", "belt") and open_port(b, "out", "belt") < 0))


## The store closed to the crew that has most of an item, or null.
func shut_store(item: String) -> Building:
	var best: Building = null
	for b in built("storage"):
		if int(b.inv.get(item, 0)) > 0 and not gives(b, item) and (best == null or int(b.inv[item]) > int(best.inv[item])):
			best = b
	return best


## Something whose removal gives back some of an item, or null: a plan that waits for the same item, else a building, the
## emptiest first. Only of what there are several alike. `keep`: the kind of piece the item is needed for.
func spare_piece(item: String, keep: String) -> Building:
	var list: Array = (sites.values() + built("storage") + built("miner") + built("machine")).filter(func(b: Building) -> bool:
		return int(b.def.get("cost", {}).get(item, 0)) > 0 and b.def_id != keep and not b.remove_marked)
	# The only one that digs or makes something stays.
	var kind := func(b: Building) -> String: return "%s %s %s" % [b.def_id, b.recipe, deposit_under(b) if b.cls() == "miner" else ""]
	var kinds := {}
	for b in list:
		kinds[kind.call(b)] = int(kinds.get(kind.call(b), 0)) + 1
	var best: Building = null
	for b in list:
		if kinds[kind.call(b)] < 2:
			continue
		if not b.built:
			if int(b.wants.get(item, 0)) > 0:
				return b
		elif best == null or b.count(b.inv) < best.count(best.inv):
			best = b
	return best


## How many of an item come back from what the crew is about to take down.
func coming_back(item: String) -> int:
	var n := 0
	for c in ["storage", "miner", "machine"]:
		for b in built(c):
			if b.remove_marked:
				n += int(b.def.get("cost", {}).get(item, 0)) + int(b.inv.get(item, 0))
	return n


func can_pay(cost: Dictionary) -> bool:
	for k in cost:
		if have(k) < int(cost[k]):
			return false
	return true


## Whether a building can be placed now without waiting for ever: storage has its parts, or the hub collects the same
## ones and all that is short is being made. Building sites are served before the hub, so nobody has to save up then.
func can_order(cost: Dictionary) -> bool:
	var progress := Sim.sys("progress")
	if can_pay(cost) or progress == null or progress.collecting == "":
		return can_pay(cost)
	var hub_asks: Dictionary = progress.missing(progress.collecting)
	return all_made(cost) and cost.keys().any(func(k: String) -> bool: return have(k) < int(cost[k]) and hub_asks.has(k))


## Whether each part is in storage or being made.
func all_made(cost: Dictionary) -> bool:
	return cost.keys().all(func(k: String) -> bool: return have(k) >= int(cost[k]) or not makers(k).is_empty() or not diggers(k).is_empty())


func built(cls: String) -> Array:
	var all: Array = by_class.get(cls, {}).values()
	# A crusher holds nothing: it is never a store to lead goods to.
	return all.filter(func(b: Building) -> bool: return not World.crushes(b)) if cls == "storage" else all


func has_built(def_id: String) -> bool:
	return built_of(def_id) != null


func built_of(def_id: String) -> Building:
	for b in built(Defs.buildings.get(def_id, {}).get("class", "")):
		if b.def_id == def_id:
			return b
	return null


## Whether a plan has got nothing for a while because nobody finds a way to it.
func cut_off(b: Building) -> bool:
	return Sim.time - float(site_since.get(b.id, [Sim.time])[0]) >= CUT_OFF and crew_list().any(func(a: Object) -> bool:
		return a.alive and a.get("avoid") is Dictionary and int(a.avoid.get(b.id, 0)) > World.tick)


## The first blueprint that passes a test, or null.
func site_where(test: Callable) -> Building:
	for id in sites:
		if test.call(sites[id]):
			return sites[id]
	return null


func hub() -> Building:
	var list := built("hub")
	return null if list.is_empty() else list[0]


## The nearest storage a new belt with `item` can run into, or null.
func belt_store(item: String, near: Vector2) -> Building:
	var best: Building = null
	for b in built("storage"):
		if World.room_in(b, item) > 0 and open_port(b, "in", "belt") >= 0 \
				and (best == null or b.centre().distance_squared_to(near) < best.centre().distance_squared_to(near)):
			best = b
	return best


## Unlocked storage that takes an item, the smallest first. With `belt` only what a belt can run into.
static func stores_for(item: String, belt: bool = false) -> Array:
	var out := unlocked("storage", func(d: Dictionary) -> bool:
		var only: Array = d["params"].get("accept", [])
		return not d["params"].get("crush", false) and (only.is_empty() or only.has(item)) and (not belt or d["ports"].any(func(p: Dictionary) -> bool: return p["io"] == "in" and p["kind"] == "belt")))
	out.sort_custom(func(x: String, y: String) -> bool: return int(Defs.buildings[x]["capacity"]) < int(Defs.buildings[y]["capacity"]))
	return out


func home() -> Vector2i:
	var h := hub()
	return Vector2i(h.centre()) if h != null else World.start_cell


# ---------------------------------------------------------------- who makes what

static func is_fluid(item: String) -> bool:
	return Defs.items.get(item, {}).get("fluid", false)


## Built machines set to a recipe that gives this item.
func makers(item: String) -> Array:
	return built("machine").filter(func(b: Building) -> bool:
		return Defs.recipes.get(b.recipe, {}).get("out", {}).has(item))


func diggers(item: String) -> Array:
	# A new one learns what it digs only when it first runs.
	return built("miner").filter(func(b: Building) -> bool:
		return (b.data["item"] if b.data.get("item", "") != "" else deposit_under(b)) == item)


## In storage, on its way or being made.
func is_supplied(item: String) -> bool:
	if have(item) > 0 or int(carried.get(item, 0)) > 0:
		return true
	return not is_shut(item) and (not makers(item).is_empty() or not diggers(item).is_empty())


## What an extractor blueprint will dig.
static func deposit_under(b: Building) -> String:
	for c in b.cells():
		var d: Dictionary = World.deposits.get(c, {})
		if d.get("found", false) and b.def.get("needs_deposit", []).has(d["item"]):
			return d["item"]
	return ""


## Unlocked building ids of one class that pass a test.
static func unlocked(cls: String, test: Callable = Callable()) -> Array:
	var out: Array = []
	for id in World.unlocked_buildings:
		var def: Dictionary = Defs.buildings.get(id, {})
		if def.get("class", "") == cls and (not test.is_valid() or test.call(def)):
			out.append(id)
	return out


static func machines_for(group: String) -> Array:
	return unlocked("machine", func(d: Dictionary) -> bool: return d.get("machine", "") == group)


static func extractors_for(item: String) -> Array:
	return unlocked("miner", func(d: Dictionary) -> bool: return d.get("needs_deposit", []).has(item))


static func is_raw(item: String) -> bool:
	for id in Defs.buildings:
		if Defs.buildings[id].get("needs_deposit", []).has(item):
			return true
	return false


## The easiest unlocked recipe for an item: one a standing machine can run, then one whose machine can be
## paid for, then one that is not done by hand. "" when there is none.
func recipe_for(item: String) -> String:
	var best := ""
	var best_score := -1
	for id in World.unlocked_recipes:
		var r: Dictionary = Defs.recipes.get(id, {})
		if not r.get("out", {}).has(item):
			continue
		var score := 0
		for def_id in machines_for(r["machine"]):
			var def: Dictionary = Defs.buildings[def_id]
			var fit := 1
			if float(def.get("power", 0.0)) > 0.0:
				fit += 1
			if can_order(def["cost"]):
				fit += 4
			if has_built(def_id):
				fit += 3
			score = maxi(score, fit)
		if score > best_score:
			best = id
			best_score = score
	return best


## Whether an input port of a kind ("belt" or "pipe") is still open. Returns its index or -1.
static func open_port(b: Building, io: String, kind: String) -> int:
	var list: Array = b.def.get("ports", [])
	var system := Sim.sys("pipes" if kind == "pipe" else "belts")
	for i in list.size():
		if list[i]["io"] == io and list[i]["kind"] == kind:
			if system == null or not system.has_method("port_connected") or not system.port_connected(b, i):
				return i
	return -1


static func has_port(b: Building, io: String, kind: String) -> bool:
	return b.def.get("ports", []).any(func(p: Dictionary) -> bool: return p["io"] == io and p["kind"] == kind)


# ---------------------------------------------------------------- places on the map

## Cells around a centre, ring by ring.
static func _ring(r: int) -> Array:
	if r == 0:
		return [Vector2i.ZERO]
	var out: Array = []
	for i in range(-r, r):
		out.append_array([Vector2i(i, -r), Vector2i(r, i), Vector2i(-i, r), Vector2i(-r, -i)])
	return out


## Nearest uncovered deposit cell near the hub where an extractor fits, or NONE. A little further is fine when
## that keeps it clear of other miners and tall buildings, as their pictures would cover each other.
func deposit_spot(def_id: String, item: String) -> Vector2i:
	var fits := func(c: Vector2i) -> bool:
		return World.deposits.get(c, {}).get("item", "") == item and World.can_place(def_id, c)["ok"]
	var near := _find(def_id + "|" + item, home(), fits, 0, SEARCH)
	if near == NONE:
		return near
	var size: Vector2i = Defs.buildings[def_id]["size"]
	var far := maxi(absi(near.x - home().x), absi(near.y - home().y))
	var clear := _find(def_id + "|clear|" + item, home(), func(c: Vector2i) -> bool:
		if not fits.call(c):
			return false
		for y in range(-CLEAR, size.y + CLEAR):
			for x in range(-CLEAR, size.x + CLEAR):
				# Next to it or right behind it on the screen, whichever way the view is turned.
				var gap := Vector2i(maxi(-x, x - size.x + 1), maxi(-y, y - size.y + 1)).max(Vector2i.ZERO)
				if gap.x + gap.y > 1 and gap.x != gap.y:
					continue
				var b := World.object_at(c + Vector2i(x, y))
				if b != null and (b.def["height"] == "tall" or b.cls() == "miner"):
					return false
		return true, 0, mini(SEARCH, far + 6))
	return clear if clear != NONE else near


## A deposit that a scan has found but that still lies in the shadow, or NONE.
func shaded_deposit(item: String) -> Vector2i:
	return _find("shade|" + item, home(), func(c: Vector2i) -> bool:
		var d: Dictionary = World.deposits.get(c, {})
		return d.get("item", "") == item and d.get("found", false) and not World.is_seen(c), 0, SEARCH)


## A good free place for a building: near `near`, with some room around it and off the ore.
## `groups`: lists of places; one of each has to be within reach.
func free_spot(def_id: String, near: Vector2i, gap: int = 3, groups: Array = [], what: String = "") -> Vector2i:
	var size: Vector2i = Defs.buildings[def_id]["size"]
	return _find("%s|%s|%s|%d" % [def_id, near, what, groups.size()], near, func(c: Vector2i) -> bool:
		var mid := Iso.centre(c, size, 0)
		if not groups.all(func(g: Array) -> bool: return g.any(func(at: Vector2) -> bool: return _close(at, mid))):
			return false
		if not World.can_place(def_id, c)["ok"]:
			return false
		for y in range(-1, size.y + 1):
			for x in range(-1, size.x + 1):
				var at := c + Vector2i(x, y)
				if World.object_at(at) != null or World.deposits.has(at):
					return false
		return true, gap, 14)


# ---------------------------------------------------------------- what the crew carries by hand

## The rule how far goods are carried to and from machines, see crew/reach.gd. Null while there is none.
static func reach() -> RefCounted:
	var crew := Sim.sys("crew")
	return crew.work.reach if crew != null and crew.get("work") != null and crew.work.get("reach") != null else null


## Whether what a recipe takes and gives is only carried so far. "" stands for a generator.
static func short_way(recipe_id: String) -> bool:
	var r := reach()
	return r != null and r.belts_known() and not r.keeps_alive(recipe_id)


static func _close(a: Vector2, b: Vector2) -> bool:
	return a.distance_to(b) <= NEAR


## Where the crew can fetch an item: stores that hold some, and what digs or makes it and has no belt.
func givers(item: String) -> Array:
	return holders(item) + (diggers(item) + makers(item)).filter(func(b: Building) -> bool: return open_port(b, "out", "belt") >= 0)


## Stores with some of an item that the crew may take, the fullest first.
func holders(item: String) -> Array:
	var out: Array = []
	for c in World.STORAGE_CLASSES:
		out.append_array(built(c).filter(func(b: Building) -> bool: return int(b.inv.get(item, 0)) > 0 and gives(b, item)))
	out.sort_custom(func(x: Building, y: Building) -> bool: return int(x.inv[item]) > int(y.inv[item]))
	return out


func can_fetch(item: String, to: Building) -> bool:
	return holders(item).any(func(b: Building) -> bool: return _close(b.centre(), to.centre()))


## Stores within reach of a building that have room for `item` and that the crew may fill.
func stores_by(b: Building, item: String) -> Array:
	return built("storage").filter(func(s: Building) -> bool: return _close(s.centre(), b.centre()) and World.room_in(s, item) > 0 and takes(s, item))


## The nearest store with room for an item that only lacks the player's leave for the crew to use it, or null.
func closed_with_room(item: String, near: Vector2, within: float = INF) -> Building:
	var best: Building = null
	for b in built("storage"):
		var d: float = b.centre().distance_to(near)
		if World.room_in(b, item) > 0 and not takes(b, item) and d <= within and (best == null or d < best.centre().distance_to(near)):
			best = b
	return best


## Where a machine that lacks something would have all it takes in reach of the crew, or NONE.
func better_spot(b: Building) -> Vector2i:
	var groups: Array = []
	var inputs: Array = Defs.recipes[b.recipe]["in"].keys() if Defs.recipes.has(b.recipe) else b.def["params"].get("fuel", {}).keys().slice(0, 1)
	for i in inputs:
		if not is_fluid(i):
			# A few pieces would be gone before long, unless that is all there ever is.
			var all := holders(i)
			var good := all.filter(func(g: Building) -> bool: return int(g.inv[i]) >= ENOUGH)
			groups.append((all if good.is_empty() else good).map(func(g: Building) -> Vector2: return g.centre()))
	if groups.is_empty() or groups.any(func(g: Array) -> bool: return g.is_empty()):
		return NONE
	for g in groups:
		for at in g.slice(0, 3):
			var spot := free_spot(b.def_id, Vector2i(at), 3, groups, "move " + b.recipe)
			if spot != NONE:
				return spot
	return NONE


## A good free place for something the crew feeds by hand: within reach of all it needs, and if it can be of a store
## for what it makes. When there is no such place, one beside `near`.
func fed_spot(def_id: String, near: Vector2i, recipe_id: String, inputs: Array) -> Vector2i:
	if not short_way(recipe_id):
		return free_spot(def_id, near)
	var groups: Array = []
	var where := func(b: Building) -> Vector2: return b.centre()
	for i in inputs:
		var list := [] if is_fluid(i) else givers(i)
		if not list.is_empty():
			groups.append(list.map(where))
	var ends: Array = []
	for item in Defs.recipes.get(recipe_id, {}).get("out", {}):
		if not is_fluid(item):
			ends.append(built("storage").filter(func(s: Building) -> bool: return World.room_in(s, item) > 0 and takes(s, item)).map(where))
	if groups.is_empty():
		return free_spot(def_id, near)
	for wanted in [groups + ends, groups]:
		for mid in [near] + groups[0].slice(0, 3).map(func(at: Vector2) -> Vector2i: return Vector2i(at)):
			var spot := free_spot(def_id, mid, 3, wanted, recipe_id)
			if spot != NONE:
				return spot
	return free_spot(def_id, near)


func _find(key: String, mid: Vector2i, test: Callable, from: int, to: int) -> Vector2i:
	# The place offered stays the same for as long as it is good. A search that failed rests a while.
	var old: Array = _spots.get(key, [])
	if not old.is_empty():
		if old[0] == NONE and Time.get_ticks_msec() - int(old[1]) < 1500 and World.unlocked_buildings.size() == old[2]:
			return NONE
		if old[0] != NONE and test.call(old[0]):
			return old[0]
	var found := NONE
	for r in range(from, to + 1):
		var best := 1 << 30
		for d in _ring(r):
			var c: Vector2i = mid + d
			if d.length_squared() < best and World.in_bounds(c) and test.call(c):
				best = d.length_squared()
				found = c
		if found != NONE:
			break
	_spots[key] = [found, Time.get_ticks_msec(), World.unlocked_buildings.size()]
	return found


# ---------------------------------------------------------------- crew

static func crew_list() -> Array:
	var crew := Sim.sys("crew")
	var list: Variant = crew.get("astronauts") if crew != null else null
	return list if list is Array else []


static func living() -> int:
	var n := 0
	for a in crew_list():
		if a.alive:
			n += 1
	return n


## "12 rations", "3 meals and 5 rations", "no food"
func food_text() -> String:
	var parts: Array = []
	for item in ["meal", "ration"]:
		var n := have(item)
		for b in built("canteen"):
			n += int(b.inv.get(item, 0))
		if n > 0:
			parts.append(Words.amount(item, n))
	return "No food" if parts.is_empty() else Words.Words.list(parts)


## Food or water in storage and canteens, counted in astronaut-days.
func days_of(water: bool) -> float:
	var items: Array = ["drinking_water"] if water else ["ration", "meal"]
	var amount := 0.0
	for item in items:
		var n := have(item)
		for b in built("canteen"):
			n += int(b.inv.get(item, 0))
		amount += n * (0.6 if item == "ration" else 1.0)
	# One helping lasts from the moment they go to eat or drink until they do again.
	return amount * 0.65 * (1.0 if water else 3.0)
