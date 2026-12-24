extends RefCounted
## A* over the nodes of nav.gd that can be spread over several ticks.
## Call run() until `status` is no longer RUNNING, then path().

const Nav := preload("res://src/systems/crew/nav.gd")
const W := Nav.W
const LAYER := Nav.LAYER

enum { RUNNING, FOUND, NONE, CAPPED }

## A search that gets this long first checks whether the goal is shut in by walls.
const POCKET_AFTER := 600
const POCKET_SIZE := 300
## Node distance for each direction.
const OFFSETS: Array[int] = [1, W, -1, -W]

var status: int = RUNNING
var start: int
var goals: Dictionary
var cap: int
## Callable(node) -> bool: goals to leave out because someone else is heading there.
var taken: Callable
## The explored node closest to the goal, for orders that cannot be completed.
var closest: int
var expanded: int = 0
var _end: int = -1
var _closest_h: int = 1 << 30
var _lo := Vector2i(1 << 20, 1 << 20)
var _hi := Vector2i(-1, -1)
var _g := {}
var _from := {}
var _closed := {}
# Open nodes grouped by estimated total cost, so no sorting is needed.
var _open := {}
var _open_n: int = 0
var _f: int = 0
var _pocket_checked: bool = false


func _init(from: int, goal_nodes: Dictionary, node_cap: int = 6000, taken_by: Callable = Callable()) -> void:
	start = from
	closest = from
	goals = goal_nodes
	cap = node_cap
	taken = taken_by
	if taken.is_valid():
		var any := false
		for n in goals:
			if not taken.call(n):
				any = true
				break
		if not any:
			taken = Callable()
	for n in goals:
		var c := Vector2i((n % LAYER) % W, (n % LAYER) / W)
		_lo = _lo.min(c)
		_hi = _hi.max(c)
	if goals.is_empty():
		status = NONE
		return
	_g[from] = 0
	_f = _guess(from)
	_closest_h = _f
	_push(from, _f)


func _guess(n: int) -> int:
	var x := (n % LAYER) % W
	var y := (n % LAYER) / W
	return Nav.COST_PLAIN * (maxi(0, maxi(_lo.x - x, x - _hi.x)) + maxi(0, maxi(_lo.y - y, y - _hi.y)))


func _push(n: int, f: int) -> void:
	if not _open.has(f):
		_open[f] = []
	_open[f].append(n)
	_open_n += 1
	if f < _f:
		_f = f


## Explores up to `budget` nodes. Returns how many it used.
func run(budget: int) -> int:
	var used := 0
	while status == RUNNING and used < budget:
		if _open_n == 0:
			status = NONE
			break
		while not _open.has(_f):
			_f += 1
		var bucket: Array = _open[_f]
		var n: int = bucket.pop_back()
		_open_n -= 1
		if bucket.is_empty():
			_open.erase(_f)
		if _closed.has(n):
			continue
		_closed[n] = true
		used += 1
		if goals.has(n) and not (taken.is_valid() and taken.call(n)):
			_end = n
			status = FOUND
			break
		if expanded + used >= POCKET_AFTER and not _pocket_checked:
			_pocket_checked = true
			if _goals_shut_in():
				status = NONE
				break
		if expanded + used >= cap:
			status = CAPPED
			break
		var g: int = _g[n]
		# On plain ground the next node is known without looking anything up.
		var plain: bool = n < LAYER and Nav.stairs_at(Vector2i(n % W, n / W)) == null
		for d in 4:
			if plain and _closed.has(n + OFFSETS[d]):
				continue
			var to: int = Nav.neighbour(n, d)
			if to < 0 or _closed.has(to):
				continue
			var w: int = Nav.walk(to)
			var cost := Nav.COST_PLAIN
			if w == Nav.HOP: cost = Nav.COST_HOP
			elif w == Nav.SLOW: cost = Nav.COST_SLOW
			elif Nav.paved(to): cost = Nav.COST_PAVED
			var ng := g + cost
			if ng < int(_g.get(to, 1 << 30)):
				_g[to] = ng
				_from[to] = n
				var h := _guess(to)
				if h < _closest_h and w <= Nav.SLOW:
					_closest_h = h
					closest = to
				_push(to, ng + h)
	expanded += used
	return used


## Looks outwards from the goals: true when the space around them ends before it meets anything explored.
func _goals_shut_in() -> bool:
	var found := {}
	var todo: Array = goals.keys()
	for n in todo:
		found[n] = true
	while not todo.is_empty():
		var n: int = todo.pop_back()
		if _g.has(n) or found.size() > POCKET_SIZE:
			return false
		for d in 4:
			var to: int = Nav.neighbour(n, d)
			if to >= 0 and not found.has(to):
				found[to] = true
				todo.append(to)
	return true


## Nodes from the start to `to` (by default the goal that was reached), both included.
func path(to: int = -1) -> PackedInt32Array:
	var out := PackedInt32Array()
	var n := to if to >= 0 else _end
	if n < 0:
		return out
	out.append(n)
	while n != start:
		n = _from[n]
		out.append(n)
	out.reverse()
	return out
