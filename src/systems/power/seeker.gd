extends RefCounted
## Looks for the shortest way in the ground from a building to a network, a few cells at a time: start() sets it up,
## go(n) looks at n more cells and says whether it is done. Then `way` is as Grid.way_to() tells, or {} and `why` says
## what is wrong. It goes round ore where that is no great detour, and prefers few corners.
##
## A plan.gd in `plan` adds what is to be laid before: its cables and boxes count as if they were there.

const Grid := preload("res://src/systems/power/grid.gd")
const NONE := Vector2i(-1, -1)
const STEP := 10
const TURN := 4
const OVER_ORE := 60
## Points of the network the search heads for, at least this far apart.
const AIMS := 6
const APART := 5
## A network with this many free cells round it is not walled in.
const OPEN_GROUND := 120
enum { FREE = 1, THING = 2, OPEN = 4, SPLIT = 8, ORE = 16 }

var way: Dictionary = {}
var done: bool = false
## "" while there is hope or a way, "nothing": no network to join, "here": no free cell beside the building or the way out
## is closed, "there": the network is closed in, "between": no way, or none within `most` cells.
var why: String = ""
## Cells looked at so far.
var visits: int = 0
## Where the search has been, for whoever wants to know whether a change there matters.
var seen := Rect2i()

var _b: Building
var _on: Dictionary = {}
var _plan: RefCounted = null
var _net: int = 0
var _split: bool = true
var _most: int = 0
var _aims: Array[Rect2i] = []
var _kind: Dictionary = {}
var _came: Dictionary = {}
var _cost: Dictionary = {}
var _closed: Dictionary = {}
var _heap: Dictionary = {}
var _f: int = 0
var _waiting: int = 0


## `on`: ids of what may be joined. `split`: whether a cable may be split with a box. `most`: cells before giving up.
## `net` is the number of the network in the plan.
func start(b: Building, on: Dictionary, most: int, split: bool = true, plan: RefCounted = null, net: int = 0) -> void:
	_b = b
	_on = on
	_plan = plan
	_net = net
	_split = split
	_most = most
	# A cable that runs past needs a box and nothing else.
	if split:
		for c in b.cells():
			for d in Iso.DIRS:
				if _look(c + d) & SPLIT:
					way = {"from": NONE, "box": c + d, "path": [], "to": b.cell}
					_end()
					return
	_find_aims()
	if _aims.is_empty():
		_fail("nothing")
		return
	for c in b.cells():
		for d in Iso.DIRS:
			var n: Vector2i = c + d
			if not _came.has(n) and _look(n) & FREE:
				_came[n] = NONE
				_cost[n] = 0
				_push(n, _guess(n))
	if _waiting == 0:
		_fail("here")
	elif _closed_in():
		_fail("there")


func _fail(reason: String) -> void:
	why = reason
	_end()
	seen = Rect2i(_b.cell, Iso.footprint(_b.size(), _b.facing))
	for c: Vector2i in _came:
		seen = seen.expand(c)
	if reason == "there":
		for r in _aims:
			seen = seen.merge(r)


## Looks at up to `n` more cells. Returns whether the search is over.
func go(n: int) -> bool:
	while n > 0 and not done:
		if _waiting == 0:
			_fail("here" if visits < OPEN_GROUND else "between")
			break
		var c := _pop()
		if _closed.has(c):
			continue
		_closed[c] = true
		n -= 1
		visits += 1
		var goal := 0
		var at := NONE
		for d in Iso.DIRS:
			var k := _look(c + d) & (THING | OPEN | SPLIT)
			# Of several things beside it, what needs no box is the better one.
			if k != 0 and (goal == 0 or (k & -k) < goal):
				goal = k & -k
				at = c + d
		if goal != 0:
			_arrive(c, at, goal == SPLIT)
			break
		if visits >= _most:
			_fail("between")
			break
		var cost: int = _cost[c]
		var from: Vector2i = _came[c]
		for d in Iso.DIRS:
			var to: Vector2i = c + d
			var k := _look(to)
			if not k & FREE or _closed.has(to):
				continue
			var g := cost + STEP + (OVER_ORE if k & ORE else 0) + (TURN if from != NONE and c - from != d else 0)
			if g < int(_cost.get(to, 1 << 30)):
				_cost[to] = g
				_came[to] = c
				_push(to, g + _guess(to))
	return done


func _arrive(c: Vector2i, at: Vector2i, box: bool) -> void:
	var path: Array = []
	while c != NONE:
		path.append(c)
		c = _came[c]
	var t := Grid.thing_at(at)
	way = {"from": t.cell if t != null and _on.has(t.id) else at, "box": at if box else NONE, "path": path, "to": _b.cell}
	_end()


## The plan holds this search in turn, so it has to let go of it.
func _end() -> void:
	done = true
	_plan = null


## What a cell means to a cable: room for it, or something it can be joined to.
func _look(c: Vector2i) -> int:
	var known: int = _kind.get(c, -1)
	if known >= 0:
		return known
	var k := 0
	var here: int = 0 if _plan == null else _plan.at(c, _net)
	if here != 0:
		k = THING if here == 1 else SPLIT if here == 2 and _split and _box_fits(c) else 0
	else:
		var t := Grid.thing_at(c)
		if t != null and _on.has(t.id):
			k = THING
		var cable := Grid.cable_at(c)
		if cable != null:
			if _on.has(cable.id):
				if Grid.is_open(cable):
					k |= OPEN
				elif _split and not cable.remove_marked and _box_fits(c):
					k |= SPLIT
		elif may_lie(c, _plan):
			k |= FREE
			if World.deposits.get(c, {}).get("found", false):
				k |= ORE
	_kind[c] = k
	return k


## Whether a box can take the place of a cable there: under the open sky, and beside nothing it must not join.
func _box_fits(c: Vector2i) -> bool:
	var above := World.object_at(c)
	return (above == null or (_plan != null and _plan.gone(above))) and (_plan == null or _plan.may_box(c, _net))


## The rules of World.can_place() for a cable, without the words.
static func may_lie(c: Vector2i, plan: RefCounted = null) -> bool:
	if not World.is_seen(c):
		return false
	var t := World.terrain_at(c)
	if t == World.T.ROCK or t == World.T.CLIFF or World.buried_at(c) != null:
		return false
	var above := World.object_at(c)
	return above == null or World.goes_over(above.def) or (plan != null and plan.gone(above))


# ---------------------------------------------------------------- where to

## The nearest points of the network, not all in one place.
func _find_aims() -> void:
	var near: Array = []
	var mid := _b.centre()
	for id in _on:
		var o: Building = World.buildings.get(id)
		if o != null:
			near.append([absf(o.cell.x - mid.x) + absf(o.cell.y - mid.y), Rect2i(o.cell, Iso.footprint(o.size(), o.facing))])
	if _plan != null:
		for c: Vector2i in _plan.cells(_net):
			near.append([absf(c.x - mid.x) + absf(c.y - mid.y), Rect2i(c, Vector2i.ONE)])
	near.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for e in near:
		var r: Rect2i = e[1]
		if _aims.all(func(a: Rect2i) -> bool: return absi(a.position.x - r.position.x) + absi(a.position.y - r.position.y) >= APART):
			_aims.append(r)
			if _aims.size() >= AIMS:
				return


func _guess(c: Vector2i) -> int:
	var low := 1 << 30
	for r in _aims:
		var a := r.position
		var z := r.end
		var x := maxi(maxi(a.x - c.x, c.x - z.x + 1), 0)
		var y := maxi(maxi(a.y - c.y, c.y - z.y + 1), 0)
		# A corner that cannot be avoided counts, so that not every other corner is tried first.
		var h := (x + y) * STEP + (TURN if x > 0 and y > 0 else 0)
		if h < low:
			low = h
	return low


## Whether everything the search could end at is walled in, and the building is outside.
func _closed_in() -> bool:
	var been := {}
	var queue: Array[Vector2i] = []
	var from: Array = _on.keys()
	if _plan != null:
		from += _plan.cells(_net)
	for id in from:
		var round: Array
		if id is Vector2i:
			round = [id]
		else:
			var o: Building = World.buildings.get(id)
			round = [] if o == null else o.cells()
		for c: Vector2i in round:
			if not _look(c) & (THING | OPEN | SPLIT):
				continue
			for d in Iso.DIRS:
				if not been.has(c + d) and _look(c + d) & FREE:
					been[c + d] = true
					queue.append(c + d)
		while not queue.is_empty():
			var c: Vector2i = queue.pop_back()
			if been.size() >= OPEN_GROUND or _came.has(c):
				return false
			for d in Iso.DIRS:
				if not been.has(c + d) and _look(c + d) & FREE:
					been[c + d] = true
					queue.append(c + d)
	return true


# ---------------------------------------------------------------- what to look at next: buckets of equal length

func _push(c: Vector2i, f: int) -> void:
	if not _heap.has(f):
		_heap[f] = [] as Array[Vector2i]
	_heap[f].append(c)
	_waiting += 1
	if _waiting == 1 or f < _f:
		_f = f


## The latest of the shortest ones, so that open ground is crossed without looking at every way that is as short.
func _pop() -> Vector2i:
	while not _heap.has(_f):
		_f += 1
	var list: Array[Vector2i] = _heap[_f]
	var c: Vector2i = list.pop_back()
	if list.is_empty():
		_heap.erase(_f)
	_waiting -= 1
	return c
