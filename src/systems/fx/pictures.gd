extends RefCounted
## Small white pictures for effects (soft dot, cloud, note, spark and so on), painted once in code into one
## texture. Sharing a texture lets hundreds of them go to the screen together.

enum { SOFT, DISC, CLOUD, CHIP, SPARK, NOTE, PAIR, RING }

const CELL := 48
const COUNT := 8

static var _texture: Texture2D = null


static func texture() -> Texture2D:
	if _texture == null:
		_texture = _make()
	return _texture


static func region(kind: int) -> Rect2:
	# Half a pixel in, so a neighbour never shows at the edge.
	return Rect2(kind * CELL + 0.5, 0.5, CELL - 1.0, CELL - 1.0)


## Draws one picture centred on `at`.
static func draw(ci: CanvasItem, kind: int, at: Vector2, size: Vector2, col: Color) -> void:
	ci.draw_texture_rect_region(texture(), Rect2(at - size * 0.5, size), region(kind), col)


## A lamp stays bright when the map light is low: its colour is raised by what the light takes away.
static func lit(col: Color, ambient: Color) -> Color:
	return Color(col.r / maxf(ambient.r, 0.2), col.g / maxf(ambient.g, 0.2), col.b / maxf(ambient.b, 0.2), col.a)


static func _make() -> Texture2D:
	var data := PackedByteArray()
	data.resize(CELL * COUNT * CELL * 2)
	var half := CELL * 0.5
	for kind in COUNT:
		for y in CELL:
			for x in CELL:
				# From -1 to 1 across the picture, with a clear margin at the edge.
				var p := Vector2(x + 0.5 - half, y + 0.5 - half) / (half - 1.5)
				var i := (y * CELL * COUNT + kind * CELL + x) * 2
				data[i] = 255
				data[i + 1] = int(clampf(_alpha(kind, p), 0.0, 1.0) * 255.0)
	return ImageTexture.create_from_image(Image.create_from_data(CELL * COUNT, CELL, false, Image.FORMAT_LA8, data))


## Coverage at a point; shapes are given by their distance, softened over about a pixel and a half.
static func _alpha(kind: int, p: Vector2) -> float:
	var r := p.length()
	match kind:
		SOFT:
			var f := clampf(1.0 - r, 0.0, 1.0)
			return f * f * (3.0 - 2.0 * f)
		DISC:
			return (0.95 - r) * 14.0
		CLOUD:
			var a := maxf(1.0 - (p - Vector2(-0.3, 0.15)).length() / 0.62, 1.0 - (p - Vector2(0.32, 0.2)).length() / 0.58)
			a = maxf(a, 1.0 - (p - Vector2(0.02, -0.25)).length() / 0.68)
			return a * 3.0
		CHIP:
			return (0.8 - absf(p.x) * 0.9 - absf(p.y + p.x * 0.3) * 0.8) * 9.0
		SPARK:
			return pow(clampf(1.0 - absf(p.x), 0.0, 1.0), 0.7) * clampf(1.0 - absf(p.y) / 0.2, 0.0, 1.0) * 1.6
		NOTE:
			var d := minf(_head(p - Vector2(-0.18, 0.6)), _box(p, Vector2(0.12, -0.15), Vector2(0.06, 0.72)))
			var flag := maxf(_box(p, Vector2(0.32, -0.62), Vector2(0.24, 0.6)), absf(p.y + 0.72 - (p.x - 0.12) * 1.15) - 0.17)
			return 0.5 - minf(d, flag) * 14.0
		PAIR:
			var d := minf(_head(p - Vector2(-0.55, 0.62)), _head(p - Vector2(0.4, 0.5)))
			d = minf(d, minf(_box(p, Vector2(-0.31, -0.05), Vector2(0.055, 0.68)), _box(p, Vector2(0.64, -0.17), Vector2(0.055, 0.68))))
			var beam := maxf(absf(p.x - 0.165) - 0.53, absf(p.y + 0.68 + (p.x - 0.165) * 0.12) - 0.13)
			return 0.5 - minf(d, beam) * 14.0
		RING:
			return clampf(1.0 - absf(r - 0.78) / 0.2, 0.0, 1.0)
	return 0.0


static func _head(p: Vector2) -> float:
	var q := p.rotated(0.4)
	return (Vector2(q.x / 0.36, q.y / 0.26).length() - 1.0) * 0.28


static func _box(p: Vector2, c: Vector2, half: Vector2) -> float:
	return maxf(absf(p.x - c.x) - half.x, absf(p.y - c.y) - half.y)
