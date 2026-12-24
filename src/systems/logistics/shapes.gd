extends RefCounted
## Code-drawn geometry for belts and pipes. A shape is a list of parts, each a set of coloured triangles
## around the cell's ground centre. Shapes are built once and kept; a frame only shifts them into place
## and joins everything at the same depth into one draw call.
##
## Local space: x runs along the piece's direction of travel, y to its right, h is height in pixels.
## `sd` is the direction as seen on screen, (facing + view rotation) & 3.

const Palette := preload("res://src/view/palette.gd")

const BELT_H := 6.0
const RAIL_H := 9.0
const HALF := 0.29
const EDGE := 0.37
## Pictures in one cycle of the moving chevrons.
const FRAMES := 10
const CHEVRON_GAP := 0.5

static var SURFACE: Color = Palette.of("belt_surface")
static var RAIL: Color = Palette.of("belt_rail")
static var CHEVRON: Color = Palette.of("belt_chevron")
const SHADE := Color(0, 0, 0, 0.25)
const BOX := Color("d8dde3")
static var MOUTH: Color = Palette.of("belt_mouth")
const BLUE := Color(0.45, 0.75, 1.0)

## Looks: how a piece is tinted.
enum Look { BUILT, BLUEPRINT, REMOVING }


class Part extends RefCounted:
	## Depth added on top of the cell's own, and the level it is sorted with.
	var bias: float = 0.0
	var level: int = 0
	var verts := PackedVector2Array()
	var cols := PackedColorArray()


## Everything drawn at one depth this frame.
class Batch extends RefCounted:
	var cell: Vector2
	var level: float
	var bias: float
	var verts := PackedVector2Array()
	var cols := PackedColorArray()
	## 0, 1, 2, ...: the renderer wants an index per corner.
	static var _count := PackedInt32Array()
	func paint(ci: CanvasItem) -> void:
		if verts.is_empty():
			return
		var n := verts.size()
		if _count.size() < n:
			_count = PackedInt32Array(range(n * 2))
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _count.slice(0, n), verts, cols)


var _cache: Dictionary = {}
var _rails: Dictionary = {}
var _batches: Dictionary = {}
var _sd: int = 0
var _part: Part = null
var _look: int = 0


# ---------------------------------------------------------------- batching

func begin() -> void:
	_batches = {}


func put(cell: Vector2, rot: int, level: int, parts: Array) -> void:
	var at := Iso.to_screen(cell, rot, level)
	var d := Iso.depth(cell, rot)
	var move := Transform2D(0.0, at)
	for p: Part in parts:
		var key := roundi((d + float(level + p.level) * 1.5 + p.bias) * 100.0)
		var batch: Batch = _batches.get(key)
		if batch == null:
			batch = Batch.new()
			batch.cell = cell
			batch.level = float(level + p.level)
			batch.bias = p.bias
			_batches[key] = batch
		batch.verts.append_array(move * p.verts)
		batch.cols.append_array(p.cols)


## Hands over what was put together since begin(), to keep for later frames.
func finish() -> Array:
	return _batches.values()


static func show(view: WorldView, out: Array, batches: Array) -> void:
	for batch: Batch in batches:
		view.add_custom(out, batch.cell, batch.level, batch.paint, batch.bias)


# ---------------------------------------------------------------- building blocks

func _pt(x: float, y: float, h: float) -> Vector2:
	var r := Iso.rot_vec(Vector2(x, y), _sd)
	return Vector2((r.x - r.y) * Iso.HALF_W, (r.x + r.y) * Iso.HALF_H - h)


func _new_part(bias: float, level: int = 0) -> Part:
	_part = Part.new()
	_part.bias = bias
	_part.level = level
	return _part


func _tint(c: Color) -> Color:
	if _look == Look.BLUEPRINT:
		var l := c.get_luminance()
		return Color(BLUE.r * (0.45 + l * 0.7), BLUE.g * (0.45 + l * 0.7), BLUE.b * (0.6 + l * 0.6), c.a * 0.5)
	if _look == Look.REMOVING:
		return c.lerp(Color(1.0, 0.3, 0.25, c.a), 0.5)
	return c


func _tri(a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	_part.verts.append_array(PackedVector2Array([a, b, c]))
	_part.cols.append_array(PackedColorArray([col, col, col]))


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	var t := _tint(col)
	_tri(a, b, c, t)
	_tri(a, c, d, t)


## A box standing on the ground: the two sides that face the viewer, and the top.
func _box(x0: float, x1: float, y0: float, y1: float, h0: float, h1: float, col: Color) -> void:
	var p := Iso.rot_vec(Vector2(x0, y0), _sd)
	var q := Iso.rot_vec(Vector2(x1, y1), _sd)
	var lo := p.min(q)
	var hi := p.max(q)
	var keep := _sd
	_sd = 0
	_quad(_pt(hi.x, lo.y, h1), _pt(hi.x, hi.y, h1), _pt(hi.x, hi.y, h0), _pt(hi.x, lo.y, h0), col.darkened(0.42))
	_quad(_pt(lo.x, hi.y, h1), _pt(hi.x, hi.y, h1), _pt(hi.x, hi.y, h0), _pt(lo.x, hi.y, h0), col.darkened(0.22))
	_quad(_pt(lo.x, lo.y, h1), _pt(hi.x, lo.y, h1), _pt(hi.x, hi.y, h1), _pt(lo.x, hi.y, h1), col)
	_sd = keep


## A dark opening on the side of a box that faces local direction `dir`, if that side can be seen.
func _mouth(dir: int, dist: float, half: float, h0: float, h1: float, rim: Color) -> void:
	if ((dir + _sd) & 3) > 1:
		return
	for i in 2:
		var w := half + 0.045 if i == 0 else half
		var top := h1 + 3.0 if i == 0 else h1
		var a := _turned(dist, -w, dir)
		var b := _turned(dist, w, dir)
		_quad(_pt(a.x, a.y, top), _pt(b.x, b.y, top), _pt(b.x, b.y, h0), _pt(a.x, a.y, h0), rim if i == 0 else MOUTH)


func _turned(x: float, y: float, dir: int) -> Vector2:
	return Iso.rot_vec(Vector2(x, y), dir)


func _arrow(from: Vector2, to: Vector2, h: float, col: Color, w: float = 0.045, head: float = 0.13) -> void:
	var d := (to - from).normalized()
	var n := Vector2(-d.y, d.x)
	var neck := to - d * head
	var c := _tint(col)
	var pts: Array = []
	for v: Vector2 in [from - n * w, neck - n * w, neck + n * w, from + n * w, neck - n * head * 0.85, to, neck + n * head * 0.85]:
		pts.append(_pt(v.x, v.y, h))
	_tri(pts[0], pts[1], pts[2], c)
	_tri(pts[0], pts[2], pts[3], c)
	_tri(pts[4], pts[5], pts[6], c)


## Where an item is, in local space, `t` cells into a lane it entered from `side`.
static func path(t: float, side: int) -> Vector2:
	if side == 0:
		return Vector2(t - 0.5, 0)
	var s := -1.0 if side == 1 else 1.0
	if t <= 0.0:
		return Vector2(0.0, s * (0.5 - t))
	if t >= 1.0:
		return Vector2(t - 0.5, 0)
	var a := t * PI * 0.5
	return Vector2(0.5 - 0.5 * cos(a), s * (0.5 - 0.5 * sin(a)))


static func _heading(t: float, side: int) -> Vector2:
	if side == 0:
		return Vector2(1, 0)
	var a := clampf(t, 0.0, 1.0) * PI * 0.5
	return Vector2(sin(a), (1.0 if side == 1 else -1.0) * cos(a))


## A piece of conveyor from t0 to t1 along the path from `side`. `lift` maps t to extra height.
func _strip(t0: float, t1: float, side: int, rail: Color, lift: Callable = Callable(), skirt: bool = true) -> void:
	var n := 8 if side != 0 else (12 if lift.is_valid() else 1)
	var c: Array = []
	var nrm: Array = []
	var hs: Array = []
	for i in n + 1:
		var t := lerpf(t0, t1, float(i) / n)
		var d := _heading(t, side)
		c.append(path(t, side))
		nrm.append(Vector2(-d.y, d.x))
		hs.append(lift.call(t) if lift.is_valid() else 0.0)
	var at := func(i: int, off: float, h: float) -> Vector2:
		var v: Vector2 = c[i] + nrm[i] * off
		return _pt(v.x, v.y, h + hs[i])
	var ground := func(i: int, off: float) -> Vector2:
		var v: Vector2 = c[i] + nrm[i] * off
		return _pt(v.x, v.y, 0.0)
	if skirt:
		# Sides first: whatever faces away ends up under the top.
		for i in n:
			for e: float in [-EDGE, EDGE]:
				_quad(at.call(i, e, RAIL_H), at.call(i + 1, e, RAIL_H), ground.call(i + 1, e), ground.call(i, e), rail.darkened(0.5))
		for i: int in [0, n]:
			_quad(at.call(i, -EDGE, BELT_H), at.call(i, EDGE, BELT_H), ground.call(i, EDGE), ground.call(i, -EDGE), rail.darkened(0.6))
	for i in n:
		_quad(at.call(i, -EDGE, BELT_H), at.call(i + 1, -EDGE, BELT_H), at.call(i + 1, EDGE, BELT_H), at.call(i, EDGE, BELT_H), SURFACE)
	for i in n:
		for e: float in [-1.0, 1.0]:
			# The inner face of the rail, then its top.
			_quad(at.call(i, e * HALF, BELT_H), at.call(i + 1, e * HALF, BELT_H), at.call(i + 1, e * HALF, RAIL_H), at.call(i, e * HALF, RAIL_H), rail.darkened(0.35))
			_quad(at.call(i, e * HALF, RAIL_H), at.call(i + 1, e * HALF, RAIL_H), at.call(i + 1, e * EDGE, RAIL_H), at.call(i, e * EDGE, RAIL_H), rail)


func _chevrons(frame: int, t0: float, t1: float, side: int, lift: Callable = Callable()) -> void:
	var t := t0 + CHEVRON_GAP * float(frame) / FRAMES
	while t < t1 - 0.001:
		var col := CHEVRON
		# Fade at the ends so they do not pop where the next piece takes over.
		col.a = clampf(minf(t - t0, t1 - t) / 0.12, 0.0, 1.0) * 0.9
		var c := path(t, side)
		var d := _heading(t, side)
		var n := Vector2(-d.y, d.x)
		var h := BELT_H + (float(lift.call(t)) if lift.is_valid() else 0.0)
		for e: float in [-1.0, 1.0]:
			var a := c + d * 0.09
			var b := c - d * 0.06 + n * e * 0.21
			var w := d * 0.085
			_quad(_pt(a.x, a.y, h), _pt(b.x, b.y, h), _pt(b.x - w.x, b.y - w.y, h), _pt(a.x - w.x, a.y - w.y, h), col)
		t += CHEVRON_GAP


# ---------------------------------------------------------------- belts

## `mask`: bit 0 fed from behind, bit 1 from side 1, bit 3 from side 3.
func belt(sd: int, mask: int, frame: int, rail: Color, look: int) -> Array:
	# The commonest piece by far, so its key is a plain number.
	var key := mask | sd << 4 | frame << 6 | look << 10 | _rail_index(rail) << 12
	var known: Variant = _cache.get(key)
	if known != null:
		return known
	_sd = sd
	_look = look
	var part := _new_part(-0.4)
	if mask == 2 or mask == 8:
		var side := 1 if mask == 2 else 3
		_strip(0.0, 1.0, side, rail)
		_chevrons(frame, 0.0, 1.0, side)
	else:
		_strip(0.0, 1.0, 0, rail)
		for side: int in [1, 3]:
			if mask & (1 << side):
				_stub(side, rail)
		_chevrons(frame, 0.0, 1.0, 0)
	_cache[key] = [part]
	return _cache[key]


func _rail_index(rail: Color) -> int:
	var i: Variant = _rails.get(rail)
	if i == null:
		i = _rails.size()
		_rails[rail] = i
	return i


## The short joint where a belt comes in from the side of a straight one.
func _stub(side: int, rail: Color) -> void:
	var s := -1.0 if side == 1 else 1.0
	var a := s * 0.5
	var b := s * (HALF - 0.01)
	_quad(_pt(-EDGE, a, RAIL_H), _pt(EDGE, a, RAIL_H), _pt(EDGE, a, 0), _pt(-EDGE, a, 0), rail.darkened(0.6))
	for e: float in [-EDGE, EDGE]:
		_quad(_pt(e, a, RAIL_H), _pt(e, b, RAIL_H), _pt(e, b, 0), _pt(e, a, 0), rail.darkened(0.5))
	_quad(_pt(-EDGE, a, BELT_H), _pt(EDGE, a, BELT_H), _pt(EDGE, b, BELT_H), _pt(-EDGE, b, BELT_H), SURFACE)
	for e: float in [-1.0, 1.0]:
		_quad(_pt(e * HALF, a, RAIL_H), _pt(e * EDGE, a, RAIL_H), _pt(e * EDGE, b, RAIL_H), _pt(e * HALF, b, RAIL_H), rail)


## Splitters and mergers. `outs` holds one colour per side: front, left, right; a merger passes [].
func junction(sd: int, outs: Array, body: Color, look: int) -> Array:
	var key := ["junction", sd, outs, body, look]
	if _cache.has(key):
		return _cache[key]
	_sd = sd
	_look = look
	var part := _new_part(0.0)
	var h := 25.0
	# Short lips under the box so belts run into it without a gap.
	_box(-0.5, 0.5, -0.36, 0.36, 0, BELT_H, SURFACE)
	_box(-0.36, 0.36, -0.5, 0.5, 0, BELT_H, SURFACE)
	_box(-0.44, 0.44, -0.44, 0.44, 0, h, body)
	for d in 4:
		_mouth(d, 0.442, 0.25, 2.0, 18.0, body.lightened(0.25))
	var hub := Palette.of("belt_hub")
	_quad(_pt(-0.36, -0.36, h), _pt(0.36, -0.36, h), _pt(0.36, 0.36, h), _pt(-0.36, 0.36, h), hub)
	if outs.is_empty():
		for d: int in [1, 3]:
			_arrow(_turned(-0.33, 0, d), _turned(-0.09, 0, d), h, Palette.of("belt_hint"), 0.035, 0.1)
		_arrow(Vector2(-0.33, 0), Vector2(-0.09, 0), h, Palette.of("belt_hint"), 0.035, 0.1)
		_arrow(Vector2(0.0, 0), Vector2(0.34, 0), h, CHEVRON, 0.06, 0.18)
	else:
		_arrow(Vector2(-0.33, 0), Vector2(-0.07, 0), h, Palette.of("belt_hint"), 0.045, 0.12)
		var dirs := [0, 3, 1]
		for i in 3:
			var col: Color = outs[i]
			if col.a > 0.0:
				_arrow(_turned(0.05, 0, dirs[i]), _turned(0.34, 0, dirs[i]), h, col, 0.045, 0.15)
			else:
				# Closed: a bar across instead of an arrow.
				var bar := Palette.of("closed")
				var a := _turned(0.27, -0.13, dirs[i])
				var b := _turned(0.27, 0.13, dirs[i])
				var w := _turned(0.06, 0, dirs[i])
				_quad(_pt(a.x, a.y, h), _pt(b.x, b.y, h), _pt(b.x + w.x, b.y + w.y, h), _pt(a.x + w.x, a.y + w.y, h), bar)
	_cache[key] = [part]
	return _cache[key]


## Height of a bridge deck `t` cells in.
static func deck(t: float) -> float:
	return 22.0 * smoothstep(0.0, 0.3, minf(t, 1.0 - t))


## `under`: map-relative direction of the lower lane (1 or 3), 0 when nothing runs through it.
func bridge(sd: int, under: int, frame: int, rail: Color, look: int) -> Array:
	var key := ["bridge", sd, under, frame, rail, look]
	if _cache.has(key):
		return _cache[key]
	_look = look
	var low := _new_part(-0.4)
	if under != 0:
		_sd = (sd + under) & 3
		_strip(0.0, 1.0, 0, rail)
		_chevrons(frame, 0.0, 1.0, 0)
	_sd = sd
	var high := _new_part(0.05)
	_strip(0.0, 1.0, 0, rail, deck)
	# Tunnel openings below the deck, over the sides just drawn.
	for d: int in [1, 3]:
		_mouth(d, EDGE + 0.004, 0.2, BELT_H if under != 0 else 1.0, 20.0, rail)
	_chevrons(frame, 0.0, 1.0, 0, deck)
	_cache[key] = [low, high]
	return _cache[key]


func underground(sd: int, exit: bool, frame: int, rail: Color, look: int) -> Array:
	var key := ["underground", sd, exit, frame, rail, look]
	if _cache.has(key):
		return _cache[key]
	_sd = sd
	_look = look
	var strip := _new_part(-0.4)
	var t0 := 0.45 if exit else 0.0
	_strip(t0, t0 + 0.55, 0, rail)
	_chevrons(frame, t0, t0 + 0.55, 0)
	var x0 := -0.5 if exit else 0.02
	var x1 := -0.02 if exit else 0.5
	# On screen the hood sits half a step towards or away from the viewer.
	var near := 1.0 if (sd < 2) != exit else -1.0
	var hood := _new_part(0.25 * near + 0.2)
	var h := 24.0
	var body := Palette.of("belt_hood")
	_box(x0, x1, -0.42, 0.42, 0, h, body)
	if exit:
		_mouth(0, x1 + 0.002, 0.28, BELT_H, 20.0, CHEVRON)
	else:
		_mouth(2, -x0 + 0.002, 0.28, BELT_H, 20.0, CHEVRON)
	var mid := (x0 + x1) * 0.5
	_arrow(Vector2(mid - 0.17, 0), Vector2(mid + 0.17, 0), h, CHEVRON, 0.05, 0.17)
	_cache[key] = [strip, hood]
	return _cache[key]


func lift(sd: int, up: bool, frame: int, rail: Color, look: int) -> Array:
	var key := ["lift", sd, up, frame, rail, look]
	if _cache.has(key):
		return _cache[key]
	_sd = sd
	_look = look
	var high := func(_t: float) -> float: return Iso.LEVEL_H
	var lower := _new_part(-0.4)
	var a := 0.0 if up else 0.5
	_strip(a, a + 0.5, 0, rail)
	_chevrons(frame, a, a + 0.5, 0)
	var body := Palette.of("belt_hood")
	var mast := _new_part(0.1)
	_box(-0.24, 0.24, -0.38, 0.38, 0, Iso.LEVEL_H, body)
	_mouth(2 if up else 0, 0.243, 0.26, BELT_H, 22.0, rail)
	var upper := _new_part(-0.35, 1)
	var c := 0.5 if up else 0.0
	_strip(c, c + 0.5, 0, rail, high, false)
	for e: float in [-EDGE, EDGE]:
		_quad(_pt(c - 0.5, e, Iso.LEVEL_H + RAIL_H), _pt(c, e, Iso.LEVEL_H + RAIL_H), _pt(c, e, Iso.LEVEL_H - 2.0), _pt(c - 0.5, e, Iso.LEVEL_H - 2.0), rail.darkened(0.45))
	_chevrons(frame, c, c + 0.5, 0, high)
	var top := Iso.LEVEL_H + 24.0
	var cap := _new_part(0.1, 1)
	_box(-0.24, 0.24, -0.38, 0.38, Iso.LEVEL_H - 1.0, top, body)
	_mouth(0 if up else 2, 0.243, 0.26, Iso.LEVEL_H + BELT_H, top - 4.0, rail)
	# A big arrow standing on whichever long side faces the viewer.
	for d: int in [0, 1]:
		var local := (d - _sd) & 3
		var dist := 0.244 if (local & 1) == 0 else 0.384
		if (local == 0 and up) or (local == 2 and not up):
			continue
		var lo := Iso.LEVEL_H + 3.0
		var hi := top - 4.0
		var tip := hi if up else lo
		var base := lo if up else hi
		var neck := lerpf(base, tip, 0.45)
		var col := _tint(CHEVRON)
		var pts: Array = []
		for v: Vector2 in [Vector2(-0.05, base), Vector2(0.05, base), Vector2(0.05, neck), Vector2(-0.05, neck), Vector2(-0.14, neck), Vector2(0.14, neck), Vector2(0, tip)]:
			var q := _turned(dist, v.x, local)
			pts.append(_pt(q.x, q.y, v.y))
		_tri(pts[0], pts[1], pts[2], col)
		_tri(pts[0], pts[2], pts[3], col)
		_tri(pts[4], pts[5], pts[6], col)
	# The upper parts are positioned with the ground cell, so their height is already in the points.
	_cache[key] = [lower, mast, upper, cap]
	return _cache[key]


# ---------------------------------------------------------------- pipes

static var PIPE: Color = Palette.of("pipe")
const PIPE_R := 0.115
const PIPE_H := 11.0

## Bands across a round tube lit from above: [offset across, height, colour shift].
func _tube(dir: int, x0: float, x1: float, col: Color, glow: Color, look_shade: bool = true) -> void:
	var bands := 6
	var prev := Vector2.ZERO
	var lit := []
	# A soft shadow on the ground.
	if look_shade and _look == Look.BUILT:
		var a := _turned(x0, -PIPE_R, dir); var b := _turned(x1, -PIPE_R, dir)
		var c := _turned(x1, PIPE_R * 1.3, dir); var d := _turned(x0, PIPE_R * 1.3, dir)
		_quad(_pt(a.x, a.y, 0), _pt(b.x, b.y, 0), _pt(c.x, c.y, 0), _pt(d.x, d.y, 0), SHADE)
	for i in bands + 1:
		var ang := PI * i / bands
		lit.append(Vector2(-cos(ang) * PIPE_R, sin(ang) * 9.0))
	# Paint from the side facing away to the side facing the viewer.
	var seen := (dir + _sd) & 3
	var flip := seen == 1 or seen == 2
	for i in bands:
		var k := bands - 1 - i if flip else i
		var p: Vector2 = lit[k]
		var q: Vector2 = lit[k + 1]
		var from_far := float(i) + 0.5
		var shade: Color
		if from_far < 1.0:
			shade = col.darkened(0.12)
		elif from_far < 2.0:
			shade = col.lightened(0.45)
		elif from_far < 4.0:
			shade = col.lerp(glow, glow.a)
			shade.a = 1.0
		elif from_far < 5.0:
			shade = col.darkened(0.3)
		else:
			shade = col.darkened(0.5)
		var a := _turned(x0, p.x, dir); var b := _turned(x1, p.x, dir)
		var c := _turned(x1, q.x, dir); var d := _turned(x0, q.x, dir)
		_quad(_pt(a.x, a.y, PIPE_H - 4.0 + p.y), _pt(b.x, b.y, PIPE_H - 4.0 + p.y), _pt(c.x, c.y, PIPE_H - 4.0 + q.y), _pt(d.x, d.y, PIPE_H - 4.0 + q.y), shade)
	# Underside, so the tube reads as lifted off the ground.
	prev = lit[0] if flip else lit[bands]
	var u := _turned(x0, prev.x, dir); var v := _turned(x1, prev.x, dir)
	_quad(_pt(u.x, u.y, PIPE_H - 4.0), _pt(v.x, v.y, PIPE_H - 4.0), _pt(v.x, v.y, 2.0), _pt(u.x, u.y, 2.0), col.darkened(0.62))


func _ball(r: float, h: float, col: Color) -> void:
	var n := 14
	var c := _pt(0, 0, h)
	for ring in 3:
		var k: float = [1.0, 0.78, 0.4][ring]
		var shade: Color = _tint([col.darkened(0.45), col, col.lightened(0.5)][ring])
		var o := c + Vector2(-r * 0.12, -r * 0.16) * ring
		for i in n:
			var a := TAU * i / n
			var b := TAU * (i + 1) / n
			_tri(o, o + Vector2(cos(a), sin(a) * 0.85) * r * k, o + Vector2(cos(b), sin(b) * 0.85) * r * k, shade)


## `mask`: one bit per screen direction the pipe joins in. `valve`: 0 none, 1 open, 2 closed.
func pipe(mask: int, glow: Color, body: Color, valve: int, look: int) -> Array:
	var key := ["pipe", mask, glow, body, valve, look]
	if _cache.has(key):
		return _cache[key]
	_sd = 0
	_look = look
	var part := _new_part(-0.2)
	var straight := mask == 5 or mask == 10
	var shown := mask if mask != 0 else 5
	var reach := 0.5 if mask != 0 else 0.25
	for d: int in [2, 3, 0, 1]:
		if shown & (1 << d):
			_tube(d, 0.0, reach, body, glow)
	# A flange where pieces meet keeps long runs readable.
	if not straight or mask == 0:
		_ball(12.5, PIPE_H + 1.0, body.lerp(Color(glow.r, glow.g, glow.b), glow.a * 0.7))
	if valve != 0:
		var paint := Palette.of("open") if valve == 1 else Palette.of("closed")
		_box(-0.17, 0.17, -0.17, 0.17, 2.0, 22.0, body.darkened(0.15))
		var c := _pt(0, 0, 32.0)
		_quad(c + Vector2(-2, 0), c + Vector2(2, 0), c + Vector2(2, 12), c + Vector2(-2, 12), body.darkened(0.4))
		var n := 18
		for i in n:
			var a := TAU * i / n
			var b := TAU * (i + 1) / n
			var p := Vector2(cos(a) * 17.0, sin(a) * 8.5)
			var q := Vector2(cos(b) * 17.0, sin(b) * 8.5)
			_quad(c + p + Vector2(0, 3), c + q + Vector2(0, 3), c + q * 0.62 + Vector2(0, 3), c + p * 0.62 + Vector2(0, 3), paint.darkened(0.4))
			_quad(c + p, c + q, c + q * 0.62, c + p * 0.62, paint)
		# The spokes lie along an open pipe and across a closed one.
		var along := Vector2(14, 7) if mask & 1 or mask & 4 else Vector2(-14, 7)
		if valve == 2:
			along.x = -along.x
		var w := Vector2(-along.y, along.x).normalized() * 2.5
		_quad(c - along + w, c + along + w, c + along - w, c - along - w, paint.lightened(0.35))
	_cache[key] = [part]
	return _cache[key]


## An upright tank over a footprint, filled to `fill` (0..1, in tenths).
func tank(foot: Vector2, fill: float, glow: Color, body: Color, look: int) -> Array:
	var key := ["tank", foot, fill, glow, body, look]
	if _cache.has(key):
		return _cache[key]
	_sd = 0
	_look = look
	var part := _new_part(0.0)
	var r := minf(foot.x, foot.y) * 0.42
	var rx := r * Iso.HALF_W * 1.41
	var ry := r * Iso.HALF_H * 1.41
	var tall := 40.0 + 26.0 * minf(foot.x, foot.y)
	_wall(rx, ry, 0.0, tall, body)
	# A gauge on the front.
	var gw := 6.0
	var g0 := 12.0 - ry
	var g1 := tall - 10.0 - ry
	_quad(Vector2(-gw, -g0), Vector2(gw, -g0), Vector2(gw, -g1), Vector2(-gw, -g1), MOUTH)
	if fill > 0.0:
		var top := lerpf(g0 + 2.0, g1 - 2.0, fill)
		_quad(Vector2(-gw + 2, -g0 - 2), Vector2(gw - 2, -g0 - 2), Vector2(gw - 2, -top), Vector2(-gw + 2, -top), Color(glow.r, glow.g, glow.b))
	var lid := Vector2(0, -tall)
	var n := 24
	for ring in 2:
		var k := 1.0 if ring == 0 else 0.72
		var shade := _tint(body.lightened(0.25) if ring == 0 else body.lightened(0.05))
		for i in n:
			var a := TAU * i / n
			var b := TAU * (i + 1) / n
			_tri(lid, lid + Vector2(cos(a) * rx, sin(a) * ry) * k, lid + Vector2(cos(b) * rx, sin(b) * ry) * k, shade)
	_cache[key] = [part]
	return _cache[key]


func _wall(rx: float, ry: float, h0: float, h1: float, body: Color) -> void:
	var n := 14
	for i in n:
		var a := PI * i / n
		var b := PI * (i + 1) / n
		var p := Vector2(cos(a) * rx, sin(a) * ry)
		var q := Vector2(cos(b) * rx, sin(b) * ry)
		# Lit from the left.
		var k := float(i) / (n - 1)
		var shade := body.darkened(lerpf(0.5, 0.08, k)) if k < 0.8 else body.darkened(0.16)
		_quad(p - Vector2(0, h1), q - Vector2(0, h1), q - Vector2(0, h0), p - Vector2(0, h0), shade)
