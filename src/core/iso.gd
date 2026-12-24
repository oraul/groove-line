class_name Iso
## Isometric maths shared by every system.
##
## A cell is an integer grid position. Cell (x, y) has its ground centre at to_screen(Vector2(x, y)).
## +x runs down-right on screen, +y runs down-left. The view can be turned in quarter steps (rot 0..3).
## Facings are 0..3 meaning +x, +y, -x, -y; they index DIRS.

const HALF_W := 65.0
const HALF_H := 32.5
## Screen height of the raised level, in pixels.
const LEVEL_H := 40.0
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const SUFFIX: Array[String] = ["SE", "SW", "NW", "NE"]


static func rot_vec(v: Vector2, rot: int) -> Vector2:
	match rot & 3:
		1: return Vector2(-v.y, v.x)
		2: return Vector2(-v.x, -v.y)
		3: return Vector2(v.y, -v.x)
	return v


## World pixel position of a cell (fractional cells allowed). level 1 is the raised level.
static func to_screen(cell: Vector2, rot: int = 0, level: float = 0.0) -> Vector2:
	var r := rot_vec(cell, rot)
	return Vector2((r.x - r.y) * HALF_W, (r.x + r.y) * HALF_H - level * LEVEL_H)


## Inverse of to_screen: fractional cell under a world pixel position.
static func to_cell(p: Vector2, rot: int = 0, level: float = 0.0) -> Vector2:
	var py := p.y + level * LEVEL_H
	var rx := (p.x / HALF_W + py / HALF_H) * 0.5
	var ry := (py / HALF_H - p.x / HALF_W) * 0.5
	return rot_vec(Vector2(rx, ry), (4 - rot) & 3)


static func pick(p: Vector2, rot: int = 0, level: float = 0.0) -> Vector2i:
	var c := to_cell(p, rot, level)
	return Vector2i(roundi(c.x), roundi(c.y))


## Larger is nearer the viewer. Draw in increasing depth.
static func depth(cell: Vector2, rot: int = 0) -> float:
	var r := rot_vec(cell, rot)
	return r.x + r.y


## Atlas suffix for something facing `facing` when the view is turned by `rot`.
static func suffix(facing: int, rot: int = 0) -> String:
	return SUFFIX[(facing + rot) & 3]


static func dir_index(v: Vector2i) -> int:
	return DIRS.find(v)


## Footprint of a building of `size` (as defined at facing 0) once turned to `facing`.
static func footprint(size: Vector2i, facing: int) -> Vector2i:
	return Vector2i(size.y, size.x) if (facing & 1) == 1 else size


## Maps a cell local to the unrotated footprint onto the map. `origin` is the footprint's minimum corner.
static func local_to_cell(origin: Vector2i, size: Vector2i, facing: int, local: Vector2i) -> Vector2i:
	match facing & 3:
		1: return origin + Vector2i(size.y - 1 - local.y, local.x)
		2: return origin + Vector2i(size.x - 1 - local.x, size.y - 1 - local.y)
		3: return origin + Vector2i(local.y, size.x - 1 - local.x)
	return origin + local


static func cells(origin: Vector2i, size: Vector2i, facing: int) -> Array[Vector2i]:
	var f := footprint(size, facing)
	var out: Array[Vector2i] = []
	for y in f.y:
		for x in f.x:
			out.append(origin + Vector2i(x, y))
	return out


## Centre of a footprint in fractional cells: where a multi-tile sprite is anchored.
static func centre(origin: Vector2i, size: Vector2i, facing: int) -> Vector2:
	var f := footprint(size, facing)
	return Vector2(origin) + (Vector2(f) - Vector2.ONE) * 0.5


## Corner points of one cell's ground diamond in world pixels, clockwise from the top.
static func diamond(cell: Vector2, rot: int = 0, level: float = 0.0, grow: float = 0.0) -> PackedVector2Array:
	var c := to_screen(cell, rot, level)
	return PackedVector2Array([
		c + Vector2(0, -HALF_H - grow * 0.5), c + Vector2(HALF_W + grow, 0),
		c + Vector2(0, HALF_H + grow * 0.5), c + Vector2(-HALF_W - grow, 0)])
