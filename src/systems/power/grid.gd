extends RefCounted
## How cables join. Each piece lies on one cell and has room for two joins: to a piece of cable beside it or to
## something it touches. So a cable is always one line with two ends, and it only splits at a junction box.
##
##   cable to cable   settled when a piece is placed and kept in data.sides (a bit for each map direction), so two lines
##                    side by side stay two lines. A piece joins the one that faces it and the one it faces; the first
##                    piece of a new line also joins the open end of another one beside it.
##   cable to thing   worked out anew each time: an end with room takes what it touches, a junction box, a generator, a
##                    battery or something that uses power. data.tie are the sides it looks at first (bits as well), then the way it faces.
##   box              joins every cable end, box, generator, battery and user that touches it. One that is planned in the
##                    place of a cable that has power keeps that line going until it stands: data.keeps is what the cable was
##                    joined to and which it was. If the plan is dropped the cable is put back.
## Generators and batteries join all cables that end at them. What only uses power passes nothing on.

const Swap := preload("res://src/systems/logistics/swap.gd")
const NONE := Vector2i(-1, -1)
## Cells looked at for a way before giving up.
const SEARCH := 30000
## Beyond so many pairs of machine and cable not every piece counts when machines are sorted by how far off they are.
const PAIRS := 6000

## Every piece of cable: id -> [direction] of what it is joined to, plans included.
var shape: Dictionary = {}
var _fresh: Array[Building] = []
var _planned: Dictionary = {}
var _waiting: Array = []
var _sorted: bool = false
## All buildings that matters() says yes to. Looked up again after a save was read in.
var _all: Dictionary = {}
var _indexed: bool = false
## Cable id -> [sides, tie, facing, directions, what is there]: worked out again when one of the first three or what stands beside it changes.
var _links_of: Dictionary = {}


static func is_cable(b: Building) -> bool:
	return b.cls() == "cable"


static func is_box(b: Building) -> bool:
	return b.cls() == "pole" or b.cls() == "switch"


static func is_source(b: Building) -> bool:
	return b.cls() == "generator" or b.cls() == "battery"


static func is_consumer(b: Building) -> bool:
	return float(b.def.get("power", 0.0)) > 0.0 and not is_box(b) and not is_source(b)


static func is_on(b: Building) -> bool:
	return b.cls() != "switch" or bool(b.data.get("on", true))


## Whether a cable can end at a building.
static func takes_cable(b: Building) -> bool:
	return is_box(b) or is_source(b) or is_consumer(b)


## Whether the grid has anything to do with a building.
static func matters(b: Building) -> bool:
	return is_cable(b) or takes_cable(b)


static func cable_at(c: Vector2i) -> Building:
	var b := World.buried_at(c)
	return b if b != null and is_cable(b) else null


## What a cable could end at on a cell. Cables reach what stands on a platform from the ground below its edge.
static func thing_at(c: Vector2i) -> Building:
	for level in 2:
		var b := World.object_at(c, level)
		if b != null and takes_cable(b):
			return b
	return null


# ---------------------------------------------------------------- one piece of cable

static func _sides(b: Building) -> int:
	return int(b.data.get("sides", 0))


static func _links(b: Building) -> int:
	var n := 0
	for d in 4:
		n += (_sides(b) >> d) & 1
	return n


static func _join(a: Building, b: Building, d: int) -> void:
	a.data["sides"] = _sides(a) | (1 << d)
	b.data["sides"] = _sides(b) | (1 << ((d + 2) & 3))


## Whether a new cable can start beside a building, or at the open end of a cable.
static func has_room(b: Building) -> bool:
	for c in b.cells():
		for d in Iso.DIRS:
			var n: Vector2i = c + d
			var on := World.object_at(n)
			if on != b and World.buried_at(n) == null and (on == null or World.goes_over(on.def)):
				return true
	return false


## The things an end is joined to: [[direction, Building]].
static func _things(b: Building) -> Array:
	var out: Array = []
	var room := 2 - _links(b)
	if room <= 0:
		return out
	var f := b.facing
	var seen: Array = []
	var ties := int(b.data.get("tie", 0))
	for d: int in range(4).filter(func(d: int) -> bool: return (ties >> d) & 1) + [f, (f + 2) & 3, (f + 1) & 3, (f + 3) & 3]:
		if out.size() >= room or seen.has(d) or (_sides(b) >> d) & 1:
			continue
		seen.append(d)
		var t := thing_at(b.cell + Iso.DIRS[d])
		if t != null and not out.any(func(e: Array) -> bool: return e[1] == t):
			out.append([d, t])
	return out


## Whether a cable can be laid on from this piece: it is an end that leads nowhere yet.
static func is_open(b: Building) -> bool:
	return _links(b) + _things(b).size() < 2


## All pieces of the line a piece belongs to.
func line_of(b: Building) -> Array:
	var out: Array = [b]
	var i := 0
	while i < out.size():
		var p: Building = out[i]
		i += 1
		for d in 4:
			var n := cable_at(p.cell + Iso.DIRS[d]) if (_sides(p) >> d) & 1 else null
			if n != null and not out.has(n):
				out.append(n)
	return out


## A new piece joins the line it was laid with.
func added(b: Building) -> void:
	_changed_beside(b)
	if _indexed:
		_all[b.id] = b
	if not is_cable(b):
		return
	_fresh.append(b)
	var before: Building = null
	var way := 0
	for d in 4:
		var n := cable_at(b.cell + Iso.DIRS[d])
		if n != null and n.facing == ((d + 2) & 3) and _links(n) < 2 and (before == null or n.id > before.id):
			before = n
			way = d
	if before != null:
		_join(b, before, way)
	var ahead := cable_at(b.cell + Iso.DIRS[b.facing])
	if ahead != null and ahead != before and is_open(ahead):
		_join(b, ahead, b.facing)


## The pieces beside one that is gone have an open end there now. Something put in its place is joined first.
func removed(b: Building) -> void:
	_changed_beside(b)
	_all.erase(b.id)
	_links_of.erase(b.id)
	shape.erase(b.id)
	if not is_cable(b):
		return
	for d in 4:
		var n := cable_at(b.cell + Iso.DIRS[d])
		var back := (d + 2) & 3
		if n != null and (_sides(n) >> back) & 1:
			n.data["sides"] = _sides(n) & ~(1 << back)
			n.data["tie"] = int(n.data.get("tie", 0)) | (1 << back)


## New lines that begin or stop beside the open end of another one go on from there.
func _heal() -> void:
	for b in _fresh:
		if World.buildings.get(b.id) != b:
			continue
		for d in 4:
			var n := cable_at(b.cell + Iso.DIRS[d])
			if n != null and not (_sides(b) >> d) & 1 and is_open(b) and is_open(n):
				_join(b, n, d)
	_fresh.clear()


func reset() -> void:
	_fresh.clear()
	shape.clear()
	_all.clear()
	stale()


## Cables beside a building that came or went look again at what they are joined to.
func _changed_beside(b: Building) -> void:
	_planned = {}
	_sorted = false
	for c in b.cells():
		for d in Iso.DIRS:
			var k := cable_at(c + d)
			if k != null:
				_links_of.erase(k.id)


## All buildings the grid has to do with: id -> Building.
func all() -> Dictionary:
	if not _indexed:
		_indexed = true
		_all.clear()
		for id in World.buildings:
			if matters(World.buildings[id]):
				_all[id] = World.buildings[id]
	return _all


## What a piece of cable is joined to, cables and things alike; null for a side that has gone missing.
func _beside(b: Building) -> Array:
	var sides := _sides(b)
	var tie := int(b.data.get("tie", 0))
	var known: Array = _links_of.get(b.id, [])
	if not known.is_empty() and known[0] == sides and known[1] == tie and known[2] == b.facing:
		return known[4]
	var dirs: Array = []
	var there: Array = []
	for d in 4:
		if (sides >> d) & 1:
			dirs.append(d)
			var n := cable_at(b.cell + Iso.DIRS[d])
			if n != null:
				there.append(n)
	for e in _things(b):
		dirs.append(e[0])
		there.append(e[1])
	shape[b.id] = dirs
	_links_of[b.id] = [sides, tie, b.facing, dirs, there]
	return there


# ---------------------------------------------------------------- networks

static func _find(parent: Dictionary, id: int) -> int:
	while parent[id] != id:
		parent[id] = parent[parent[id]]
		id = parent[id]
	return id


static func _unite(parent: Dictionary, a: int, b: int) -> void:
	parent[_find(parent, b)] = _find(parent, a)


## What touches a box: every building on a cell beside it that a cable could end at.
static func _round(b: Building) -> Array:
	var out: Array = []
	for c in b.cells():
		for d in Iso.DIRS:
			var t := thing_at(c + d)
			if t != null and t != b and not out.has(t):
				out.append(t)
	return out


## The sides a planned box keeps going, -1 for all of them.
static func _kept(b: Building) -> int:
	return int(b.data["keeps"]["sides"]) if not b.built and b.data.has("keeps") else -1


## Whether a planned box in the place of a cable passes power to a building beside it: only where the cable did.
static func _passes(box: Building, to: Building) -> bool:
	var sides := _kept(box)
	return sides < 0 or range(4).any(func(d: int) -> bool: return (sides >> d) & 1 and to.cells().has(box.cell + Iso.DIRS[d]))


## Works out the networks: {nets: Array, of: {building id: net}, users: Array, cut: {id: true}}, each net {gens, batteries,
## consumers, poles, cables: Array, gen, use, need: float}. `cut` are the users that have a cable, but a switch box that is
## off lies between them and the rest. With `plans` blueprints count as if they stood.
func networks(plans: bool = false) -> Dictionary:
	_heal()
	var nodes: Array[Building] = []
	var users: Array[Building] = []
	var parent := {}
	var off := {}      # ids of what a closed switch touches
	var part := false  # whether some planned box only keeps an old line going
	for b: Building in all().values():
		var cable := is_cable(b)
		if cable:
			_beside(b)
		var stands := b.built or plans
		if not stands and _kept(b) >= 0:
			stands = true
			part = true
		if not stands:
			continue
		if cable or is_box(b) or is_source(b):
			if cable or is_on(b):
				nodes.append(b)
				parent[b.id] = b.id
			else:
				for t in _round(b):
					off[t.id] = true
		else:
			users.append(b)
	var fed := {}   # user id -> [ids of what feeds it]
	for b in nodes:
		var beside: Array
		if is_cable(b):
			beside = _beside(b)
		elif is_box(b):
			beside = _round(b)
		else:
			continue
		for n: Building in beside:
			if part and (not _passes(b, n) or not _passes(n, b)):
				continue
			if parent.has(n.id):
				_unite(parent, b.id, n.id)
			elif is_box(n) and not is_on(n) and (n.built or plans):
				off[b.id] = true
			elif is_consumer(n) and (n.built or plans):
				if not fed.has(n.id):
					fed[n.id] = []
				fed[n.id].append(b.id)
	var nets: Array = []
	var of := {}
	var at := {}
	for b in nodes:
		var root := _find(parent, b.id)
		if not at.has(root):
			at[root] = {"gens": [], "batteries": [], "consumers": [], "poles": [], "cables": [], "gen": 0.0, "use": 0.0, "need": 0.0}
			nets.append(at[root])
		of[b.id] = at[root]
		at[root][{"cable": "cables", "generator": "gens", "battery": "batteries"}.get(b.cls(), "poles")].append(b)
		if off.has(b.id):
			at[root]["off"] = true
	var cut := {}
	for b in users:
		var best := {}
		var closed := off.has(b.id)
		for id in fed.get(b.id, []):
			# Reached by several networks, it uses one with a generator.
			var net: Dictionary = of[id]
			closed = closed or net.has("off")
			if best.is_empty() or _worth(net) > _worth(best):
				best = net
		if not best.is_empty():
			of[b.id] = best
			best["consumers"].append(b)
		if closed and (best.is_empty() or best["gens"].is_empty()):
			cut[b.id] = true
	return {"nets": nets, "of": of, "users": users, "cut": cut}


static func _worth(net: Dictionary) -> int:
	return 2 if not net["gens"].is_empty() else 1 if not net["batteries"].is_empty() else 0


## The networks as they will be once everything planned stands.
func planned() -> Dictionary:
	if _planned.is_empty():
		_planned = networks(true)
	return _planned


## Something changed that may join or part networks.
func stale() -> void:
	_planned = {}
	_sorted = false
	_links_of.clear()


## A save was read in.
func reread() -> void:
	_indexed = false
	stale()


# ---------------------------------------------------------------- the way for a new cable

## What uses power and is on no network with a generator, plans included, those nearest to such a network first. What a
## closed switch cuts off is left out: the player wants it so.
func unserved() -> Array:
	if _sorted:
		return _waiting.duplicate()
	var g := planned()
	var roots: Array = []
	for net in g["nets"]:
		if not net["gens"].is_empty():
			roots.append_array(net["gens"] + net["poles"] + net["cables"])
	var dark: Array = g["users"].filter(func(b: Building) -> bool:
		return not g["cut"].has(b.id) and (not g["of"].has(b.id) or g["of"][b.id]["gens"].is_empty()))
	var points := PackedVector2Array()
	for i in range(0, roots.size(), 1 + roots.size() * dark.size() / PAIRS):
		points.append(roots[i].centre())
	var list: Array = []
	for b: Building in dark:
		var near := 1e9
		var mid := b.centre()
		for r in points:
			near = minf(near, absf(r.x - mid.x) + absf(r.y - mid.y))
		list.append([near, b])
	list.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0] or (x[0] == y[0] and x[1].id < y[1].id))
	_waiting = list.map(func(e: Array) -> Building: return e[1])
	_sorted = true
	return _waiting.duplicate()


## Generators that are not on the network with the most users, plans included, though there is such a network.
func apart() -> Array:
	var nets: Array = planned()["nets"].filter(func(n: Dictionary) -> bool: return not n["gens"].is_empty())
	var main := {}
	for net in nets:
		if main.is_empty() or net["consumers"].size() > main["consumers"].size():
			main = net
	var out: Array = []
	for net in nets:
		if not is_same(net, main):
			out.append_array(net["gens"])
	return out


## How to join a building to a network with a generator it is not on yet, by the shortest way in the ground. {} when it is
## joined already or there is no way. `only`: networks (as in planned()) to choose from, without it all with a generator.
##   from   where the cable starts: a cell of a generator, a box or an open end of a cable. NONE when a box alone will do
##   box    a piece of cable there has to become a junction box first, NONE otherwise. Then `from` is the same cell
##   path   the cells of the cable, from there to the building
##   to     a cell of the building
func way_to(b: Building, _cable: String, only: Array = []) -> Dictionary:
	var s := seek(b, only)
	if s == null:
		return {}
	s.go(SEARCH)
	return s.way


## The same as a search that can be done a little at a time, see seeker.gd. null when there is nothing to join.
func seek(b: Building, only: Array = [], most: int = SEARCH) -> RefCounted:
	var on := to_join(b, only)
	if on.is_empty():
		return null
	# Not preloaded: it looks at this script in turn.
	var s: RefCounted = load("res://src/systems/power/seeker.gd").new()
	s.start(b, on, most)
	return s


## Ids of all a new cable from a building may lead to.
func to_join(b: Building, only: Array = []) -> Dictionary:
	var g := planned()
	var mine: Dictionary = g["of"].get(b.id, {})
	if only.is_empty():
		if is_consumer(b) and not mine.get("gens", []).is_empty():
			return {}
		only = g["nets"].filter(func(n: Dictionary) -> bool: return not n["gens"].is_empty() and not is_same(n, mine))
	var on := {}
	for net in only:
		for k in ["gens", "batteries", "poles", "cables"]:
			for n: Building in net[k]:
				on[n.id] = true
	return on


## Entries for World.place out of a path of cells, as from belts.plan_route.
static func entries(path: Array, cable: String, from: Vector2i, to: Vector2i) -> Array:
	var out: Array = []
	for i in path.size():
		var way := -1
		if i + 1 < path.size():
			way = Iso.dir_index(path[i + 1] - path[i])
		else:
			way = beside(path[i], to)
		out.append({"def_id": cable, "cell": path[i], "facing": maxi(way, 0), "level": 0})
	if not out.is_empty():
		out[0]["tie"] = beside(path[0], from)
	return out


## The direction from a cell to the thing or cable on `at`, which may cover several cells, or -1 when it is not beside it.
static func beside(c: Vector2i, at: Vector2i) -> int:
	var t := thing_at(at)
	for d in 4:
		var n: Vector2i = c + Iso.DIRS[d]
		if n == at or (t != null and thing_at(n) == t):
			return d
	return -1


## Lays a line of cable: entries from belts.plan_route or entries(). Returns the pieces that found room.
static func lay(line: Array, instant: bool = false) -> Array:
	var out: Array = []
	for p in line:
		var b := World.place(p["def_id"], p["cell"], int(p["facing"]), 0, instant)
		if b == null:
			break
		if int(p.get("tie", -1)) >= 0:
			var side := int(p["tie"])
			b.data["tie"] = 1 << side
			var end := cable_at(b.cell + Iso.DIRS[side])
			if end != null and not (_sides(b) >> side) & 1 and _links(b) < 2 and is_open(end):
				_join(b, end, side)
		out.append(b)
	return out


# ---------------------------------------------------------------- boxes in the place of cables

## Puts a box into a piece of cable. Storage pays and it stands at once, or, when parts are missing, the crew builds it and
## the line goes on meanwhile. Returns the box, or null when it cannot be there. `free`: it costs nothing.
static func put_box(c: Vector2i, box: String, free: bool = false) -> Building:
	var old := cable_at(c)
	if old == null:
		var there := World.object_at(c)
		return there if there != null and is_box(there) else null
	if free:
		World.remove(old, false)
		return World.place(box, c, 0, 0, true)
	if not Swap.check(box, old)["ok"]:
		return null
	if not old.built or Swap.short_of([[box, old]]) == "":
		var made: Array = Swap.apply([[box, old]])
		return null if made.is_empty() else made[0]
	var sides := _sides(old)
	for e in _things(old):
		sides |= 1 << int(e[0])
	var keeps := {"sides": sides, "cable": old.def_id}
	World.remove(old, false)
	var b := World.place(box, c)
	if b != null:
		b.data["keeps"] = keeps
	return b


## The cable is back where a planned box was given up.
func put_back(c: Vector2i, keeps: Dictionary) -> void:
	if not Defs.buildings.has(keeps["cable"]) or not World.can_place(keeps["cable"], c)["ok"]:
		return
	var b := World.place(keeps["cable"], c, 0, 0, true)
	_fresh.erase(b)
	# It joins what it was joined to, whatever has come near since.
	for d in 4:
		var n := cable_at(c + Iso.DIRS[d]) if (_sides(b) >> d) & 1 else null
		if n != null:
			n.data["sides"] = _sides(n) & ~(1 << ((d + 2) & 3))
	b.data["sides"] = 0
	b.data["tie"] = int(keeps["sides"])
	for d in 4:
		var n := cable_at(c + Iso.DIRS[d])
		if n != null and (int(keeps["sides"]) >> d) & 1 and _links(n) < 2:
			_join(b, n, d)
	stale()
