extends RefCounted
## How cables join. Each piece lies on one cell and has room for two joins: to a piece of cable beside it or to
## something it touches. So a cable is always one line with two ends, and it only splits at a junction box.
##
##   cable to cable   settled when a piece is placed and kept in data.sides (a bit for each map direction), so two lines
##                    side by side stay two lines. A piece joins the one that faces it and the one it faces; the first
##                    piece of a new line also joins the open end of another one beside it.
##   cable to thing   worked out anew each time: an end with room takes what it touches, a junction box, a generator, a
##                    battery or something that uses power. data.tie are the sides it looks at first (bits as well), then the way it faces.
##   box              joins every cable end, box, generator, battery and user that touches it.
## Generators and batteries join all cables that end at them. What only uses power passes nothing on.

const NONE := Vector2i(-1, -1)
## Cells looked at for a way before giving up.
const SEARCH := 30000

## Every piece of cable: id -> [direction] of what it is joined to, plans included.
var shape: Dictionary = {}
var _fresh: Array[Building] = []
var _planned: Dictionary = {}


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
	_planned = {}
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
	_planned = {}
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
	_planned = {}
	shape.clear()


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


## Works out the networks: {nets: Array, of: {building id: net}}, each net {gens, batteries, consumers, poles, cables:
## Array, gen, use, need: float}. With `plans` blueprints count as if they stood.
func networks(plans: bool = false) -> Dictionary:
	_heal()
	var nodes: Array[Building] = []
	var users: Array[Building] = []
	var parent := {}
	for id in World.buildings:
		var b: Building = World.buildings[id]
		if is_cable(b):
			var dirs: Array = []
			for d in 4:
				if (_sides(b) >> d) & 1:
					dirs.append(d)
			for e in _things(b):
				dirs.append(e[0])
			shape[b.id] = dirs
		if not b.built and not plans or not matters(b):
			continue
		if is_consumer(b):
			users.append(b)
		elif is_on(b):
			nodes.append(b)
			parent[b.id] = b.id
	var fed := {}   # user id -> [ids of what feeds it]
	for b in nodes:
		var beside: Array = []
		if is_cable(b):
			for d in 4:
				if (_sides(b) >> d) & 1:
					beside.append(cable_at(b.cell + Iso.DIRS[d]))
			for e in _things(b):
				beside.append(e[1])
		elif is_box(b):
			beside = _round(b)
		for n: Building in beside:
			if n == null:
				continue
			if parent.has(n.id):
				_unite(parent, b.id, n.id)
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
	for b in users:
		var best := {}
		for id in fed.get(b.id, []):
			# Reached by several networks, it uses one with a generator.
			var net: Dictionary = of[id]
			if best.is_empty() or _worth(net) > _worth(best):
				best = net
		if not best.is_empty():
			of[b.id] = best
			best["consumers"].append(b)
	return {"nets": nets, "of": of, "users": users}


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


# ---------------------------------------------------------------- the way for a new cable

## What uses power and is on no network with a generator, plans included, those nearest to such a network first.
func unserved() -> Array:
	var g := planned()
	var roots: Array = []
	for net in g["nets"]:
		if not net["gens"].is_empty():
			roots.append_array(net["gens"] + net["poles"] + net["cables"])
	var list: Array = []
	for b: Building in g["users"]:
		if not g["of"].has(b.id) or g["of"][b.id]["gens"].is_empty():
			var near := 1e9
			for r: Building in roots:
				near = minf(near, absf(r.centre().x - b.centre().x) + absf(r.centre().y - b.centre().y))
			list.append([near, b])
	list.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0] or (x[0] == y[0] and x[1].id < y[1].id))
	return list.map(func(e: Array) -> Building: return e[1])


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
func way_to(b: Building, cable: String, only: Array = []) -> Dictionary:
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
	if on.is_empty():
		return {}
	# A cable that runs past needs a box and nothing else.
	for c in b.cells():
		for d in Iso.DIRS:
			var k := cable_at(c + d)
			if k != null and on.has(k.id) and World.object_at(k.cell) == null:
				return {"from": NONE, "box": k.cell, "path": [], "to": b.cell}
	for ore in [false, true]:
		var way := _search(b, cable, on, ore)
		if not way.is_empty():
			return way
	return {}


func _search(b: Building, cable: String, on: Dictionary, ore: bool) -> Dictionary:
	var came := {}
	var queue: Array[Vector2i] = []
	for c in b.cells():
		for d in Iso.DIRS:
			var n: Vector2i = c + d
			if not came.has(n) and _may_lie(n, cable, ore):
				came[n] = NONE
				queue.append(n)
	var i := 0
	while i < queue.size() and i < SEARCH:
		var c := queue[i]
		i += 1
		var from := _start_beside(c, on)
		if not from.is_empty():
			var path: Array = []
			var at := c
			while at != NONE:
				path.append(at)
				at = came[at]
			return {"from": from[0], "box": from[1], "path": path, "to": b.cell}
		# Straight on first, for few corners.
		var ahead: Vector2i = c - came[c] if came[c] != NONE else Vector2i.ZERO
		for d in ([ahead] if ahead != Vector2i.ZERO else []) + Iso.DIRS:
			var n: Vector2i = c + d
			if not came.has(n) and _may_lie(n, cable, ore):
				came[n] = c
				queue.append(n)
	return {}


static func _may_lie(c: Vector2i, cable: String, ore: bool) -> bool:
	return (ore or not World.deposits.get(c, {}).get("found", false)) and World.can_place(cable, c)["ok"]


## What a cable that ends on `c` can be joined to: [cell, cell for a box or NONE], or [].
func _start_beside(c: Vector2i, on: Dictionary) -> Array:
	var split: Array = []
	for d in Iso.DIRS:
		var t := thing_at(c + d)
		if t != null and on.has(t.id):
			return [t.cell, NONE]
		var k := cable_at(c + d)
		if k != null and on.has(k.id):
			if is_open(k):
				return [k.cell, NONE]
			if World.object_at(k.cell) == null:
				split = [k.cell, k.cell]
	return split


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
