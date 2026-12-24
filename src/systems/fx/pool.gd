extends RefCounted
## All loose particles of the game in plain arrays, at most CAP of them. Positions are map pixels as the
## view is turned now (WorldView.cell_pos), so the pool is emptied when the view turns.

const Pictures := preload("res://src/systems/fx/pictures.gd")
const CAP := 320

## Live particles.
var count: int = 0
var _at := PackedVector2Array()
var _speed := PackedVector2Array()
## x: seconds lived, y: seconds to live
var _age := PackedVector2Array()
## x: size at birth, y: size at the end
var _size := PackedVector2Array()
## x: pull downwards (pixels per second squared), y: share of speed lost per second
var _force := PackedVector2Array()
var _colour := PackedColorArray()
var _kind := PackedByteArray()
var _glow := PackedByteArray()


func _init() -> void:
	for a in [_at, _speed, _age, _size, _force, _colour, _kind, _glow]:
		a.resize(CAP)


func clear() -> void:
	count = 0


## Adds a particle; when the pool is full it is left out. glow: it shines, so the map light does not dim it.
func add(kind: int, at: Vector2, speed: Vector2, life: float, size: Vector2, col: Color, force := Vector2.ZERO, glow := false) -> void:
	if count >= CAP:
		return
	_kind[count] = kind
	_at[count] = at
	_speed[count] = speed
	_age[count] = Vector2(0.0, life)
	_size[count] = size
	_force[count] = force
	_colour[count] = col
	_glow[count] = int(glow)
	count += 1


func advance(dt: float) -> void:
	var i := 0
	while i < count:
		var age := _age[i]
		age.x += dt
		if age.x >= age.y:
			# The last one takes the place of the one that went.
			count -= 1
			_kind[i] = _kind[count]; _at[i] = _at[count]; _speed[i] = _speed[count]; _age[i] = _age[count]
			_size[i] = _size[count]; _force[i] = _force[count]; _colour[i] = _colour[count]; _glow[i] = _glow[count]
			continue
		_age[i] = age
		var f := _force[i]
		var v := _speed[i]
		v.y += f.x * dt
		v *= maxf(0.0, 1.0 - f.y * dt)
		_speed[i] = v
		_at[i] += v * dt
		i += 1


func paint(ci: CanvasItem, ambient: Color) -> void:
	var tex := Pictures.texture()
	for i in count:
		var age := _age[i]
		var k := age.x / age.y
		var kind := _kind[i]
		var s := lerpf(_size[i].x, _size[i].y, k)
		var col := _colour[i]
		if _glow[i] == 1:
			col = Pictures.lit(col, ambient)
		# In quickly, out slowly.
		col.a *= minf(1.0, minf(k * 8.0, (1.0 - k) * 1.8))
		var at := _at[i]
		if kind == Pictures.SPARK:
			ci.draw_set_transform(at, _speed[i].angle())
			ci.draw_texture_rect_region(tex, Rect2(-s, -s * 0.5, s * 2.0, s), Pictures.region(kind), col)
			ci.draw_set_transform(Vector2.ZERO)
			continue
		if kind == Pictures.NOTE or kind == Pictures.PAIR:
			at.x += sin(age.x * 2.6 + i) * 9.0
		ci.draw_texture_rect_region(tex, Rect2(at.x - s * 0.5, at.y - s * 0.5, s, s), Pictures.region(kind), col)
