extends RefCounted
## Finds a path of 1x1 pieces between two cells, over cells where the piece may be placed, with few corners.

const STEP := 10
const TURN := 14
## Extra cost for a pipe that would brush against a pipe it was not asked to join.
const NEAR_PIPE := 30
## Extra cost for a belt past the door of a building it does not serve: that building would put its goods on it.
const NEAR_PORT := 60
## Extra cost for a cable over ore that somebody may want to dig.
const OVER_ORE := 60
## Cells looked at before giving up, so a hopeless request cannot stall a phone.
const MAX_VISITS := 5000
## How far outside the box around both ends a route may wander.
const MARGIN := 24

const Grid := preload("res://src/systems/power/grid.gd")

var belts: Object = null
var _def_id: String
var _class: String
var _level: int
var _free: Dictionary = {}
var _touching: Dictionary = {}
var _heap: Array = []


func plan(def_id: String, from: Vector2i, to: Vector2i, level: int, from_dir: int = -1, to_dir: int = -1) -> Array:
	var def: Dictionary = Defs.buildings.get(def_id, {})
	if def.is_empty() or not World.in_bounds(from) or not World.in_bounds(to):
		return []
	_def_id = def_id
	_class = def.get("class", "")
	_level = level
	_free.clear()
	_touching.clear()
	_heap.clear()
	# Each start is [cell, direction it is fed in or -1]; each goal is cell -> [directions it must leave in],
	# where an empty list means any.
	var starts := _starts(from)
	var goals := _goals(to)
	if from_dir >= 0 and not starts.is_empty():
		starts = [[from, from_dir]] if _can(from) else []
	if to_dir >= 0 and not goals.is_empty():
		goals = {to: [to_dir] if _class != "pipe" and _class != "cable" else []} if _can(to) else {}
	if starts.is_empty() or goals.is_empty():
		return []
	var aim: Array = goals.keys()
	var lo := from.min(to) - Vector2i(MARGIN, MARGIN)
	var hi := from.max(to) + Vector2i(MARGIN, MARGIN)
	var best := {}    # state -> cost so far
	var parent := {}  # state -> state before it
	var done := {}
	for s: Array in starts:
		var state := _state(s[0], s[1])
		best[state] = 0
		_push(_guess(s[0], s[1], aim), 0, state)
	var visits := 0
	while not _heap.is_empty():
		var state: int = _pop()
		if state < 0:
			# The finishing move of the state it encodes.
			var line := _unwind(-state - 1, parent, goals)
			if _class == "cable":
				line[0]["tie"] = Grid.beside(line[0]["cell"], from)
			return line
		if done.has(state):
			continue
		done[state] = true
		visits += 1
		if visits > MAX_VISITS:
			return []
		var cell := _cell_of(state)
		var dir: int = state % 5 - 1
		var cost: int = best[state]
		if goals.has(cell):
			var leave := _leave(goals[cell], dir)
			if leave != -2:
				_push(cost + (TURN if leave != dir and dir >= 0 and leave >= 0 else 0), cost, -state - 1)
		for d in 4:
			if dir >= 0 and d == ((dir + 2) & 3):
				continue
			var n := cell + Iso.DIRS[d]
			if n.x < lo.x or n.y < lo.y or n.x > hi.x or n.y > hi.y or not _can(n):
				continue
			var ns := _state(n, d)
			if done.has(ns):
				continue
			var c := cost + STEP + (TURN if dir >= 0 and d != dir else 0)
			if _class == "pipe" and _brushes(n) and not goals.has(n):
				c += NEAR_PIPE
			elif _class == "belt" and _brushes(n) and not goals.has(n):
				c += NEAR_PORT
			elif _class == "cable" and World.deposits.get(n, {}).get("found", false):
				c += OVER_ORE
			if c < int(best.get(ns, 1 << 30)):
				best[ns] = c
				parent[ns] = state
				_push(c + _guess(n, d, aim), c, ns)
	return []


## Direction the last piece faces when the path came in heading `dir`, or -2 when it cannot end there.
func _leave(allowed: Array, dir: int) -> int:
	if allowed.is_empty():
		return dir
	if dir < 0 or allowed.has(dir):
		return dir if dir >= 0 else allowed[0]
	for d: int in allowed:
		if d != ((dir + 2) & 3):
			return d
	return -2


func _unwind(state: int, parent: Dictionary, goals: Dictionary) -> Array:
	var cell := _cell_of(state)
	var facing := _leave(goals[cell], state % 5 - 1)
	var out: Array = []
	while true:
		out.append({"def_id": _def_id, "cell": cell, "facing": 0 if _class == "pipe" else maxi(facing, 0), "level": _level})
		if not parent.has(state):
			break
		facing = state % 5 - 1
		state = parent[state]
		cell = _cell_of(state)
	out.reverse()
	return out


func _state(c: Vector2i, dir: int) -> int:
	return (c.y * World.W + c.x) * 5 + dir + 1


func _cell_of(state: int) -> Vector2i:
	var i := state / 5
	return Vector2i(i % World.W, i / World.W)


func _can(c: Vector2i) -> bool:
	var v: Variant = _free.get(c)
	if v == null:
		v = World.can_place(_def_id, c, 0, _level)["ok"]
		_free[c] = v
	return v


## True when a cell touches a pipe already on the map, or for a belt when it lies in front of somebody's belt port.
func _brushes(c: Vector2i) -> bool:
	var v: Variant = _touching.get(c)
	if v == null:
		v = false
		for d in Iso.DIRS:
			var o := World.object_at(c + d, _level)
			if o == null:
				continue
			if _class == "pipe":
				v = o.cls() == "pipe" or o.cls() == "valve"
			elif not o.def["ports"].is_empty():
				v = o.ports().any(func(p: Dictionary) -> bool: return p["kind"] == "belt" and p["to"] == c)
			if v:
				break
		_touching[c] = v
	return v


## Never more than the true cost: straight distance plus the corner that cannot be avoided.
func _guess(c: Vector2i, dir: int, aim: Array) -> int:
	var low := 1 << 30
	for g: Vector2i in aim:
		var v := g - c
		var h := (absi(v.x) + absi(v.y)) * STEP
		if v.x != 0 and v.y != 0:
			h += TURN
		elif dir >= 0 and v != Vector2i.ZERO and Vector2i(signi(v.x), signi(v.y)) != Iso.DIRS[dir]:
			h += TURN
		low = mini(low, h)
	return low


## Cells where a cable can lie to be joined to what is on `c`: beside a building or the open end of a cable, or `c`
## itself. Each with the directions it is joined in. A cable that has both its ends is no place to start from; a line may
## end beside it, where whoever lays it puts a junction box.
func _cable_ends(c: Vector2i, full: bool = false) -> Dictionary:
	var out := {}
	var b := Grid.thing_at(c)
	if b == null:
		b = Grid.cable_at(c)
		if b == null:
			return {c: []} if _can(c) else {}
		if not full and not Grid.is_open(b):
			return {}
	for own in b.cells():
		for d in 4:
			var n: Vector2i = own + Iso.DIRS[d]
			if _can(n):
				if not out.has(n):
					out[n] = []
				out[n].append((d + 2) & 3)
	return out


func _starts(c: Vector2i) -> Array:
	if _class == "cable":
		return _cable_ends(c).keys().map(func(n: Vector2i) -> Array: return [n, -1])
	var b := World.object_at(c, _level)
	if b == null:
		return [[c, -1]] if _can(c) else []
	var out: Array = []
	if _class != "pipe" and _class != "track":
		for o: Array in belts.outlets(b):
			var n: Vector2i = b.cell + Iso.DIRS[o[0]]
			if o[1] == _level and _can(n):
				out.append([n, o[0]])
	elif _joins(b):
		for n in _around(b):
			out.append([n, -1])
	for p in b.ports():
		if p["kind"] == _kind() and (p["io"] == "out" or _class == "pipe") and _can(p["to"]):
			out.append([p["to"], p["dir"]])
	# Pipes run either way, so an input will do, but an output is what the player meant if there is one.
	if _class == "pipe":
		var outs: Array = []
		for p in b.ports():
			if p["kind"] == "pipe" and p["io"] == "out" and _can(p["to"]):
				outs.append([p["to"], p["dir"]])
		if not outs.is_empty():
			return outs
		if out.is_empty() and not _joins(b):
			for n in _around_network(b, "out"):
				out.append([n, -1])
	return out


func _goals(c: Vector2i) -> Dictionary:
	if _class == "cable":
		return _cable_ends(c, true)
	var b := World.object_at(c, _level)
	if b == null:
		return {c: []} if _can(c) else {}
	var out := {}
	if _class != "pipe" and _class != "track":
		for d in 4:
			var n: Vector2i = b.cell - Iso.DIRS[d]
			if belts.takes_from(b, _level, d) and _can(n):
				out[n] = [d]
	elif _joins(b):
		for n in _around(b):
			out[n] = []
	for wanted: String in ["in", "out"]:
		for p in b.ports():
			if p["kind"] != _kind() or p["io"] != wanted or not _can(p["to"]):
				continue
			if not out.has(p["to"]):
				out[p["to"]] = []
			if _class != "pipe":
				out[p["to"]].append((int(p["dir"]) + 2) & 3)
		if _class != "pipe" or not out.is_empty():
			break
	if _class == "pipe" and out.is_empty() and not _joins(b):
		for n in _around_network(b, "in"):
			out[n] = []
	return out


func _kind() -> String:
	return "pipe" if _class == "pipe" else "belt" if _class != "track" else "track"


## Pieces the route may start from or end at on any side.
func _joins(b: Building) -> bool:
	if _class == "pipe":
		return ["pipe", "valve"].has(b.cls()) or (b.cls() == "tank" and b.def["ports"].is_empty())
	return ["track", "station"].has(b.cls())


## Free cells beside the pipes of a building whose own ports are taken: a new line may branch off anywhere.
func _around_network(b: Building, io: String) -> Array:
	var pipes := Sim.sys("pipes")
	var out: Array = []
	if pipes == null:
		return out
	var known := {}
	for pipe: Building in pipes.network_at(b, io):
		if pipe.level != _level:
			continue
		for d in Iso.DIRS:
			var n := pipe.cell + d
			if not known.has(n) and _can(n):
				known[n] = true
				out.append(n)
	return out


func _around(b: Building) -> Array:
	var out: Array = []
	for c in b.cells():
		for d in Iso.DIRS:
			var n := c + d
			if not out.has(n) and _can(n):
				out.append(n)
	return out


# A small binary heap of [key, state]. Of two equal totals the one further along comes first, so open
# ground is crossed without looking at every way that would be just as short.
func _push(total: int, so_far: int, state: int) -> void:
	_heap.append([(total << 16) - so_far, state])
	var i := _heap.size() - 1
	while i > 0:
		var up := (i - 1) >> 1
		if _heap[up][0] <= _heap[i][0]:
			break
		var t: Array = _heap[up]
		_heap[up] = _heap[i]
		_heap[i] = t
		i = up


func _pop() -> int:
	var top: Array = _heap[0]
	var last: Array = _heap.pop_back()
	var n := _heap.size()
	if n > 0:
		var i := 0
		while true:
			var k := i * 2 + 1
			if k >= n:
				break
			if k + 1 < n and _heap[k + 1][0] < _heap[k][0]:
				k += 1
			if _heap[k][0] >= last[0]:
				break
			_heap[i] = _heap[k]
			i = k
		_heap[i] = last
	return top[1]
