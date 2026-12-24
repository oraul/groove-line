extends Node
## System "mapgen": fills World with a map made from a seed. The same seed always gives the same map.
##
## LAYOUT: the red plains are a disc in the middle. Two crossing lines through the centre split the rest
## into four quarters, one per outer biome, in an order and at an angle picked by the seed. Every
## position is pushed around by noise first, which is what makes the borders organic.
##
## ORDER OF WORK: biomes and terrain, scattered rocks and craters, passes (so that every pocket of open
## land can be walked to), decor, deposits, starting deposits, first reveal.
##
## Noise is sampled in whole-map images, one byte per cell, which is much faster than asking cell by cell.
## Entries in World.decor with the same look share one dictionary: replace an entry, never edit it.

const Look := preload("res://src/systems/map/look.gd")

## Radius of the red plains before noise.
const PLAINS_R := 64.0
## No decor or deposits this close to the start.
const CLEAR_R := 6.0
## No rocks or craters this close to the start, so the starting deposits have room.
const OPEN_R := 13.0
## Pockets of open land smaller than this are left closed.
const MIN_POCKET := 40
const BORDER_WALL := 2.6
const CANYON_PERIOD := 11.0
## How near a plot edge (as a noise byte) the highland walls stand.
const CELL_WALL := 15

## Item weights per biome. Every item comes up in proportion, not by luck.
const RESOURCES := [
	{"iron_ore": 5, "copper_ore": 4, "limestone": 3, "coal": 1, "water": 2},
	{"coal": 3, "sulfur": 2},
	{"crude_oil": 1},
	{"water": 2, "bauxite": 2, "tin_ore": 2},
	{"quartz": 6, "iron_ore": 1, "copper_ore": 1, "limestone": 1, "coal": 1, "sulfur": 1, "bauxite": 1, "tin_ore": 1},
]
## Chance of poor and of normal deposits per biome; the rest are rich. In the highlands only quartz varies.
const QUALITY := [[0.35, 0.55], [0.3, 0.5], [0.3, 0.5], [0.3, 0.5], [0.0, 0.4]]
## One deposit cluster per this many cells of a biome.
const CELLS_PER_CLUSTER := [230, 260, 300, 260, 280]
## Rock clusters and craters per 1000 cells of a biome.
const ROCKS := [2.2, 1.6, 3.0, 9.0, 2.5]
const CRATERS := [0.8, 0.4, 0.5, 1.0, 0.5]

var _rng := RandomNumberGenerator.new()
## 1 on every cell that can be walked to from the start. Only valid during generate().
var _reach := PackedByteArray()
var _area := PackedInt32Array()


func _ready() -> void:
	World.building_changed.connect(_on_building_changed)
	World.building_removed.connect(_on_building_removed)
	World.world_loaded.connect(_dress_again)


func generate(seed: int) -> void:
	_rng.seed = hash(seed)
	World.deposits.clear()
	World.decor.clear()
	_shape_land(seed)
	_scatter()
	_open_passes()
	_dress()
	_place_start_deposits()
	_place_deposits()
	_reach = PackedByteArray()
	World.reveal(World.start_cell, 11)


# ---------------------------------------------------------------- land

func _noise(seed: int, freq: float, octaves: int, cellular: bool = false) -> PackedByteArray:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = freq
	n.fractal_octaves = octaves
	n.fractal_type = FastNoiseLite.FRACTAL_FBM if octaves > 1 else FastNoiseLite.FRACTAL_NONE
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	if cellular:
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
		n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		n.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
		n.domain_warp_enabled = true
		n.domain_warp_amplitude = 9.0
		n.domain_warp_frequency = 0.04
	return n.get_image(World.W, World.H, false, false, false).get_data()


func _shape_land(seed: int) -> void:
	var s := hash(seed) & 0xffffff
	var wx := _noise(s + 1, 0.012, 3)
	var wy := _noise(s + 2, 0.012, 3)
	var bend := _noise(s + 3, 0.02, 2)
	var gaps := _noise(s + 4, 0.045, 1)
	var pools := _noise(s + 5, 0.07, 2)
	var cells := _noise(s + 6, 0.034, 1, true)
	var order := [1, 2, 3, 4]
	for i in range(3, 0, -1):
		var j := _rng.randi_range(0, i)
		var t: int = order[i]; order[i] = order[j]; order[j] = t
	var turn := _rng.randf() * TAU
	var ca := cos(turn); var sa := sin(turn)
	var canyon_turn := _rng.randf() * TAU
	var cc := cos(canyon_turn); var cs := sin(canyon_turn)
	var w := World.W
	var biome := World.biome
	var terrain := World.terrain
	var start := World.start_cell
	_area.resize(5); _area.fill(0)
	var i := -1
	for y in World.H:
		for x in w:
			i += 1
			var px := float(x - start.x) + (wx[i] - 127.5) * 0.24
			var py := float(y - start.y) + (wy[i] - 127.5) * 0.24
			var r := sqrt(px * px + py * py)
			if r < PLAINS_R or absi(x - start.x) + absi(y - start.y) < 40:
				biome[i] = 0
				terrain[i] = World.T.GROUND
				_area[0] += 1
				continue
			var u := px * ca + py * sa
			var v := py * ca - px * sa
			var b: int = order[(1 if u > 0.0 else 0) + (2 if v > 0.0 else 0)]
			biome[i] = b
			_area[b] += 1
			var gap := gaps[i]
			var t := World.T.GROUND
			match b:
				1:
					# Evenly spaced walls, bent by noise, with a break now and then.
					var f := fposmod((x - start.x) * cc + (y - start.y) * cs + (bend[i] - 127.5) * 0.16, CANYON_PERIOD)
					if f < 2.6 and gap < 168:
						t = World.T.CLIFF
				2:
					var p := pools[i]
					if p > 168:
						t = World.T.PIT
					elif p > 62:
						t = World.T.ROUGH
				4:
					# Walls along the edges of large irregular plots, and along the border of the biome.
					var edge := minf(r - PLAINS_R, minf(absf(u), absf(v)))
					if (cells[i] < CELL_WALL or edge < BORDER_WALL) and gap < 180:
						t = World.T.CLIFF
			terrain[i] = t
	World.biome = biome
	World.terrain = terrain


## Small groups of rocks and single craters.
func _scatter() -> void:
	var total := World.W * World.H
	var tries := int(total * 0.012)
	for n in tries:
		var c := Vector2i(_rng.randi_range(1, World.W - 2), _rng.randi_range(1, World.H - 2))
		var roll := _rng.randf() * 12.0
		var size := _rng.randi_range(1, 5)
		var b := World.biome_at(c)
		if roll < ROCKS[b]:
			for k in size:
				if _is_open(c):
					World.terrain[World.idx(c)] = World.T.ROCK
				c += Iso.DIRS[_rng.randi_range(0, 3)]
		elif roll < ROCKS[b] + CRATERS[b] and _is_open(c):
			World.terrain[World.idx(c)] = World.T.PIT


func _is_open(c: Vector2i) -> bool:
	if not World.in_bounds(c) or (c - World.start_cell).length_squared() < OPEN_R * OPEN_R:
		return false
	var t := World.terrain[World.idx(c)]
	return t == World.T.GROUND or t == World.T.ROUGH


# ---------------------------------------------------------------- passes

## Spreads out from the start. Open land is free to cross; blocked cells are crossed only when nothing
## else is left, so each closed pocket is found by the thinnest wall in front of it. Pockets worth
## visiting get a pass cut through that wall.
func _open_passes() -> void:
	var w := World.W
	var n := w * World.H
	var terrain := World.terrain
	var parent := PackedInt32Array()
	parent.resize(n); parent.fill(-1)
	_reach.resize(n); _reach.fill(0)
	var steps := [1, w, -1, -w]
	var start := World.idx(World.start_cell)
	parent[start] = start
	var walls := PackedInt32Array()
	_flood(start, terrain, parent, walls)
	for c in n:
		if parent[c] >= 0 and terrain[c] <= World.T.ROUGH:
			_reach[c] = 1
	while not walls.is_empty():
		var next := PackedInt32Array()
		for c in walls:
			var x := c % w
			for d in 4:
				if (d == 0 and x == w - 1) or (d == 2 and x == 0):
					continue
				var to: int = c + steps[d]
				if to < 0 or to >= n or parent[to] >= 0:
					continue
				parent[to] = c
				if terrain[to] > World.T.ROUGH:
					next.append(to)
					continue
				var pocket := _flood(to, terrain, parent, next)
				if pocket.size() >= MIN_POCKET:
					for p in pocket:
						_reach[p] = 1
					terrain = _cut(to, terrain, parent)
		walls = next
	World.terrain = terrain


## Fills the pocket of open land around `from`. Blocked cells on its rim are added to `rim`.
func _flood(from: int, terrain: PackedByteArray, parent: PackedInt32Array, rim: PackedInt32Array) -> PackedInt32Array:
	var w := World.W
	var n := terrain.size()
	var queue := PackedInt32Array([from])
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
			if parent[to] >= 0:
				continue
			parent[to] = c
			if terrain[to] > World.T.ROUGH:
				rim.append(to)
			else:
				queue.append(to)
	return queue


## Opens a pass three cells wide along the way back to land that is already open.
func _cut(from: int, terrain: PackedByteArray, parent: PackedInt32Array) -> PackedByteArray:
	var w := World.W
	var n := terrain.size()
	var c := from
	while parent[c] != c:
		if terrain[c] > World.T.ROUGH:
			for o in [0, 1, -1, w, -w]:
				var k: int = c + o
				if k >= 0 and k < n and terrain[k] > World.T.ROUGH:
					terrain[k] = World.T.ROUGH if World.biome[k] == 2 else World.T.GROUND
			_reach[c] = 1
		elif _reach[c] == 1 and c != from:
			var p := parent[c]
			if terrain[p] <= World.T.ROUGH:
				break
		c = parent[c]
	return terrain


# ---------------------------------------------------------------- decor

func _dress() -> void:
	var terrain := World.terrain
	var look := Look.new()
	var i := 0
	for y in World.H:
		for x in World.W:
			if terrain[i] >= World.T.ROCK:
				World.decor[Vector2i(x, y)] = look.pick(terrain[i], World.biome[i], x, y)
			i += 1


## Decor is not saved. After loading it is made again, except where a foundation covers a pit.
func _dress_again() -> void:
	World.decor.clear()
	_dress()
	for id in World.buildings:
		var b: Building = World.buildings[id]
		if _covers(b):
			for c in b.cells():
				if World.terrain_at(c) == World.T.PIT:
					World.decor.erase(c)
	_tell_view()


static func _covers(b: Building) -> bool:
	return b.built and b.level == 0 and b.def.get("height", "") == "floor"


## A finished foundation covers the crater or tar under it; the picture comes back when it is removed.
func _on_building_changed(b: Building) -> void:
	if not _covers(b):
		return
	var changed := false
	for c in b.cells():
		if World.terrain_at(c) == World.T.PIT and World.decor.erase(c):
			changed = true
	if changed:
		_tell_view(b.cells())


func _on_building_removed(b: Building) -> void:
	if b.level != 0 or b.def.get("height", "") != "floor":
		return
	var look: RefCounted = null
	for c in b.cells():
		if World.terrain_at(c) == World.T.PIT and not World.decor.has(c):
			if look == null:
				look = Look.new()
			World.decor[c] = look.pick(World.T.PIT, World.biome_at(c), c.x, c.y)
	if look != null:
		_tell_view(b.cells())


func _tell_view(cells: Array = []) -> void:
	if Sim.main != null and Sim.main.view != null:
		Sim.main.view.things_changed(cells)


# ---------------------------------------------------------------- deposits

## The five deposits a new colony can count on, spread around the hub inside the first revealed area.
func _place_start_deposits() -> void:
	var kinds := ["iron_ore", "copper_ore", "iron_ore", "limestone", "water"]
	var turn := _rng.randf() * TAU
	for k in kinds.size():
		var a := turn + TAU * k / kinds.size() + _rng.randf_range(-0.12, 0.12)
		var c := World.start_cell + Vector2i((Vector2.from_angle(a) * 8.8).round())
		_cluster(c, kinds[k], 1, 6 if kinds[k] == "iron_ore" else 5, true, 7.0, 10.6)
	# Coal is rare on the plains, so one deposit always lies a short walk away.
	for attempt in 40:
		var c := World.start_cell + Vector2i((Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(20.0, 30.0)).round())
		if _cluster(c, "coal", 1, 6, false):
			break


func _place_deposits() -> void:
	for b in 5:
		var deck: Array = []
		for item in RESOURCES[b]:
			for k in int(RESOURCES[b][item]):
				deck.append(item)
		var want := maxi(deck.size() * 2, int(_area[b] / float(CELLS_PER_CLUSTER[b])))
		var placed := 0
		for attempt in want * 60:
			if placed >= want:
				break
			var c := Vector2i(_rng.randi_range(2, World.W - 3), _rng.randi_range(2, World.H - 3))
			if World.biome_at(c) != b:
				continue
			var item: String = deck[placed % deck.size()]
			var roll := _rng.randf()
			var q := 0 if roll < QUALITY[b][0] else (1 if roll < QUALITY[b][0] + QUALITY[b][1] else 2)
			if b == 4 and item != "quartz":
				q = 2
			if _cluster(c, item, q, _rng.randi_range(4, 9), false):
				placed += 1


## Places one compact cluster of up to `size` cells around `c`, all in the same biome. Clusters never
## touch each other. Returns false, placing nothing, when fewer than 3 cells fit.
func _cluster(c: Vector2i, item: String, quality: int, size: int, known: bool,
		min_r: float = CLEAR_R + 1.0, max_r: float = 1e9) -> bool:
	if not _can_hold(c, World.biome_at(c), min_r, max_r):
		return false
	var chosen: Array[Vector2i] = [c]
	var rim: Array[Vector2i] = []
	var last := c
	while chosen.size() < size:
		for d in Iso.DIRS:
			var to := last + d
			if not chosen.has(to) and _can_hold(to, World.biome_at(c), min_r, max_r):
				# Listed once per neighbour already chosen, which keeps the shape compact.
				rim.append(to)
		if rim.is_empty():
			break
		last = rim[_rng.randi_range(0, rim.size() - 1)]
		chosen.append(last)
		while rim.has(last):
			rim.erase(last)
	if chosen.size() < 3:
		return false
	for cell in chosen:
		World.deposits[cell] = {"item": item, "quality": quality, "found": known, "quality_known": known}
	return true


func _can_hold(c: Vector2i, biome: int, min_r: float, max_r: float) -> bool:
	if not World.in_bounds(c) or World.biome_at(c) != biome:
		return false
	var i := World.idx(c)
	if _reach[i] == 0 or World.terrain[i] > World.T.ROUGH:
		return false
	var r := Vector2(c - World.start_cell).length()
	if r < min_r or r > max_r:
		return false
	for y in range(-1, 2):
		for x in range(-1, 2):
			if World.deposits.has(c + Vector2i(x, y)):
				return false
	return true
