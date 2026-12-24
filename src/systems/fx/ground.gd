extends RefCounted
## Marks on the ground: footprints that fade and rings of dust that spread. Kept in cells, so they stay in
## place when the view turns, and drawn under everything that stands on the ground.

const Pictures := preload("res://src/systems/fx/pictures.gd")
const PRINTS := 150
const PRINT_LIFE := 9.0
const RINGS := 12
const PRINT := Color(0.16, 0.05, 0.04, 0.42)

## [cell, seconds lived]; the oldest is written over.
var prints: Array = []
var _next: int = 0
## [cell, level, radius in pixels, life, seconds lived, colour]
var rings: Array = []


func clear() -> void:
	prints.clear()
	rings.clear()
	_next = 0


func add_print(cell: Vector2) -> void:
	if prints.size() < PRINTS:
		prints.append([cell, 0.0])
		return
	prints[_next] = [cell, 0.0]
	_next = (_next + 1) % PRINTS


func add_ring(cell: Vector2, level: float, radius: float, life: float, col: Color) -> void:
	if rings.size() >= RINGS:
		rings.pop_front()
	rings.append([cell, level, radius, life, 0.0, col])


func advance(dt: float) -> void:
	var live := false
	for p in prints:
		p[1] += dt
		live = live or p[1] < PRINT_LIFE
	if not live:
		prints.clear()
		_next = 0
	for i in range(rings.size() - 1, -1, -1):
		rings[i][4] += dt
		if rings[i][4] >= rings[i][3]:
			rings.remove_at(i)


func empty() -> bool:
	return prints.is_empty() and rings.is_empty()


func paint(ci: CanvasItem, view: WorldView) -> void:
	var tex := Pictures.texture()
	var disc := Pictures.region(Pictures.DISC)
	if view.zoom > 0.5:
		for p in prints:
			var left: float = 1.0 - p[1] / PRINT_LIFE
			if left > 0.0:
				var at := view.cell_pos(p[0])
				ci.draw_texture_rect_region(tex, Rect2(at.x - 5.5, at.y - 3.0, 11.0, 6.0), disc, Color(PRINT, PRINT.a * minf(1.0, left * 1.6)))
	var ring := Pictures.region(Pictures.RING)
	for r in rings:
		var k: float = r[4] / r[3]
		var wide: float = r[2] * (0.35 + 0.65 * sqrt(k)) * 2.0
		var at := view.cell_pos(r[0], r[1])
		ci.draw_texture_rect_region(tex, Rect2(at.x - wide * 0.5, at.y - wide * 0.25, wide, wide * 0.5), ring, Color(r[5], r[5].a * (1.0 - k)))
