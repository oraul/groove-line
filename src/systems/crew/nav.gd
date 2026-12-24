extends RefCounted
## Where astronauts can walk. The path search over these rules is in path_search.gd.
##
## A node is one cell on one level packed into an int: level * W * H + y * W + x.
##
## STAIRS: a built piece of class "stairs" stands on level 0 and is itself walkable. It can only be
## entered and left along its facing: behind it (cell - DIRS[facing]) on level 0, in front of it
## (cell + DIRS[facing]) on level 1. Stairs that stand on a cliff cell also join the level 0 cell in
## front, so they cross the cliff. Nobody rests on stairs or on a low piece.

const W := World.W
const LAYER := World.W * World.H
const FREE := World.Walk.FREE
const SLOW := World.Walk.SLOW
const HOP := World.Walk.HOP
const BLOCKED := World.Walk.BLOCKED

const COST_PLAIN := 10
const COST_PAVED := 8
const COST_SLOW := 20
const COST_HOP := 13


static func node(c: Vector2i, level: int = 0) -> int:
	return level * LAYER + c.y * W + c.x


static func cell(n: int) -> Vector2i:
	var i := n % LAYER
	return Vector2i(i % W, i / W)


static func level(n: int) -> int:
	return n / LAYER


## The built stairs on a level 0 cell, or null.
static func stairs_at(c: Vector2i) -> Building:
	var b: Building = World.object_at(c, 0)
	return b if b != null and b.built and b.cls() == "stairs" else null


## World.walk, except that stairs can be walked on.
static func walk(n: int) -> int:
	var c := cell(n)
	var w: int = World.walk(c, level(n))
	if w >= HOP and n < LAYER and stairs_at(c) != null:
		return FREE
	return w


## Whether an astronaut may stop here.
static func can_rest(n: int) -> bool:
	return n >= 0 and World.walk(cell(n), level(n)) <= SLOW


## Whether the floor here is one that makes walking faster.
static func paved(n: int) -> bool:
	var f: Building = World.floor_at(cell(n), level(n))
	return f != null and f.built and (f.cls() == "foundation" or f.cls() == "walkway")


static func _on_cliff(s: Building) -> bool:
	for c in s.cells():
		var t: int = World.terrain_at(c)
		if t == World.T.CLIFF or t == World.T.ROCK:
			return true
	return false


## The node reached by one step in direction d (0..3), or -1. Low pieces count as reachable.
static func neighbour(n: int, d: int) -> int:
	var c := cell(n)
	var to: Vector2i = c + Iso.DIRS[d]
	if not World.in_bounds(to):
		return -1
	if n >= LAYER:
		var down := stairs_at(to)
		if down != null and d == ((down.facing + 2) & 3):
			return node(to)
		return node(to, 1) if World.walk(to, 1) != BLOCKED else -1
	var here := stairs_at(c)
	if here != null and World.object_at(to, 0) != here:
		if d == here.facing:
			if World.walk(to, 1) != BLOCKED:
				return node(to, 1)
			if not _on_cliff(here):
				return -1
		elif d != ((here.facing + 2) & 3):
			return -1
	var w: int = World.walk(to, 0)
	if w >= HOP:
		var s := stairs_at(to)
		if s != null:
			var ok: bool = s == here or d == s.facing or (d == ((s.facing + 2) & 3) and _on_cliff(s))
			return node(to) if ok else -1
	return node(to) if w != BLOCKED else -1


## All nodes from which someone can work on a building. `tier` widens the reach (0, 1, 2) for
## buildings that are closely surrounded. Raised pieces can also be reached from the ground at the
## edge of a platform; platforms themselves are reached from below.
static func reach(b: Building, tier: int = 0) -> Dictionary:
	var out := {}
	var f := Iso.footprint(b.size(), b.facing)
	var own := {}
	for c in b.cells():
		own[c] = true
	for r in range(1 + tier, 4):
		for y in range(b.cell.y - r, b.cell.y + f.y + r):
			for x in range(b.cell.x - r, b.cell.x + f.x + r):
				var c := Vector2i(x, y)
				var platform: bool = b.level == 1 and b.def["height"] == "floor"
				if own.has(c) and not platform:
					continue
				if b.level == 1 and can_rest(node(c, 1)):
					out[node(c, 1)] = true
				if b.level == 0 or platform or World.floor_at(c, 1) == null:
					if can_rest(node(c)):
						out[node(c)] = true
		if out.is_empty() and not b.built:
			for c in own:
				if can_rest(node(c, b.level)):
					out[node(c, b.level)] = true
		if not out.is_empty():
			break
	return out


## The closest node where someone can stop, looking outwards in a square; -1 if there is none within
## `radius`. `skip` is a Callable(node) -> bool for nodes to leave out.
static func nearest_rest(from: int, radius: int = 12, skip: Callable = Callable()) -> int:
	var c := cell(from)
	var l := level(from)
	var best := -1
	var best_d := 1e9
	for r in range(0, radius + 1):
		if float(r) > best_d:
			break
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var to := c + Vector2i(x, y)
				if not World.in_bounds(to):
					continue
				for k in 2:
					var lv := l if k == 0 else 1 - l
					var n := node(to, lv)
					var dist := sqrt(float(x * x + y * y)) + 0.5 * k
					if dist < best_d and can_rest(n) and not (skip.is_valid() and skip.call(n)):
						best = n; best_d = dist
	return best
