extends RefCounted
## Chooses where the discoveries of a map are. The same map and seed always give the same places.
##
## Every site stands in the middle of a 3 by 3 patch of open ground that can be walked to from the landing,
## away from deposits and other sites, on land that is still in the shadow.

const Stories := preload("res://src/data/stories.gd")
const APART := 13.0
const TRIES := 900
const AROUND := [Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]
## Nothing is hidden closer to the landing than this.
const START_CLEAR := 20.0

var _reach := PackedByteArray()
var _taken: Array = []


## [{id, type, variant, cell, stand}] for the entries of Stories.SITES.
func place_all(rng: RandomNumberGenerator) -> Array:
	_reach = reachable()
	_taken.clear()
	var out: Array = []
	var count := {}
	for i in Stories.SITES.size():
		var s: Array = Stories.SITES[i]
		var variant := int(count.get(s[0], 0))
		count[s[0]] = variant + 1
		var cell := _find(rng, s[1], s[2], s[3])
		if cell.x < 0:
			# The land has little room at that distance; anywhere in the biome will do.
			cell = _find(rng, s[1], START_CLEAR, 1e9)
		if cell.x >= 0:
			_taken.append(cell)
			out.append({"id": i, "type": s[0], "variant": variant, "cell": cell, "stand": cell + AROUND[0]})
	return out


## One more place in the shadow at a distance from the landing, whatever the biome; (-1, -1) if there is none.
func place_one(rng: RandomNumberGenerator, taken: Array, nearest: float, farthest: float) -> Vector2i:
	_reach = reachable()
	_taken = taken
	return _find(rng, -1, nearest, farthest)


func _find(rng: RandomNumberGenerator, biome: int, nearest: float, farthest: float) -> Vector2i:
	for n in TRIES:
		var c: Vector2i
		if farthest < 1000.0:
			# Even over the ring, so near and far are equally likely.
			var r := rng.randf_range(nearest, farthest)
			c = World.start_cell + Vector2i((Vector2.from_angle(rng.randf() * TAU) * r).round())
		else:
			c = Vector2i(rng.randi_range(2, World.W - 3), rng.randi_range(2, World.H - 3))
		if biome >= 0 and World.biome_at(c) != biome:
			continue
		if fits(c) and Vector2(c - World.start_cell).length() >= nearest:
			return c
	return Vector2i(-1, -1)


func fits(c: Vector2i) -> bool:
	if c.x < 2 or c.y < 2 or c.x > World.W - 3 or c.y > World.H - 3:
		return false
	for y in range(-1, 2):
		for x in range(-1, 2):
			var at := c + Vector2i(x, y)
			var i := World.idx(at)
			if _reach[i] == 0 or World.seen[i] == 1 or World.deposits.has(at) or World.object_at(at) != null or World.floor_at(at) != null:
				return false
	for t in _taken:
		if (t - c).length_squared() < APART * APART:
			return false
	return true


## 1 on every cell that can be walked to from the landing over bare ground.
static func reachable() -> PackedByteArray:
	var w := World.W
	var n := w * World.H
	var terrain := World.terrain
	var out := PackedByteArray()
	out.resize(n)
	var from := World.idx(World.start_cell)
	var queue := PackedInt32Array([from])
	out[from] = 1
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		var x := c % w
		for d in 4:
			var to := c
			if d == 0:
				if x == w - 1: continue
				to += 1
			elif d == 1:
				to += w
				if to >= n: continue
			elif d == 2:
				if x == 0: continue
				to -= 1
			else:
				to -= w
				if to < 0: continue
			if out[to] == 0 and terrain[to] <= World.T.ROUGH:
				out[to] = 1
				queue.append(to)
	return out
