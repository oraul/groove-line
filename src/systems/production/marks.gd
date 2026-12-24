extends RefCounted
## Small signs drawn in code above buildings. All take a CanvasItem, a centre in world pixels and a scale.

const AMBER := Color(1.0, 0.76, 0.28)
const RED := Color(1.0, 0.45, 0.36)
const BLUE := Color(0.55, 0.82, 1.0)
const BACK := Color(0.11, 0.09, 0.11, 0.88)


## Screen-size correction: signs shrink less than the map when zoomed out.
static func scale_for(zoom: float) -> float:
	return clampf(0.9 / zoom, 0.8, 2.0)


## How far above its ground point the picture of a building reaches (negative pixels).
static func top_of(b: Building, rot: int) -> float:
	var base: String = b.def.get("sprite", "")
	var s: Array = Art.sprites.get(base + "_" + Iso.suffix(b.facing + int(b.def.get("sprite_turn", 0)), rot), [])
	return -60.0 if s.is_empty() else float(s[5]) * float(b.def.get("sprite_scale", 1.0))


static func bubble(ci: CanvasItem, p: Vector2, s: float, ring: Color, pulse: float) -> void:
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-6, 15) * s, p + Vector2(6, 15) * s, p + Vector2(0, 25) * s]), BACK)
	ci.draw_circle(p, 18.0 * s, BACK)
	ci.draw_arc(p, 18.0 * s, 0, TAU, 24, Color(ring, 0.55 + 0.45 * pulse), (2.0 + 1.5 * pulse) * s)


## Waiting for an input: the missing item with an arrow pointing in.
static func starved(ci: CanvasItem, p: Vector2, s: float, item: String, pulse: float) -> void:
	bubble(ci, p, s, AMBER, pulse)
	Art.draw_item(ci, item, p + Vector2(0, 4) * s, 17.0 * s)
	var y := p.y + (-14.0 + 3.0 * pulse) * s
	ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 6 * s, y), Vector2(p.x + 6 * s, y), Vector2(p.x, y + 7 * s)]), AMBER)


## Output is full: a stack of bars under a closed lid.
static func blocked(ci: CanvasItem, p: Vector2, s: float, pulse: float) -> void:
	bubble(ci, p, s, RED, pulse)
	for i in 3:
		ci.draw_rect(Rect2(p + Vector2(-7, 5 - i * 5) * s, Vector2(14, 3.5) * s), Color(0.93, 0.9, 0.86))
	ci.draw_rect(Rect2(p + Vector2(-10, -11) * s, Vector2(20, 3) * s), RED)


## Nothing chosen: a question mark.
static func question(ci: CanvasItem, p: Vector2, s: float, pulse: float) -> void:
	bubble(ci, p, s, BLUE, pulse)
	ci.draw_arc(p + Vector2(0, -4) * s, 5.5 * s, -PI, PI * 0.4, 12, BLUE, 3.0 * s)
	ci.draw_line(p + Vector2(1, 1) * s, p + Vector2(0, 5) * s, BLUE, 3.0 * s)
	ci.draw_circle(p + Vector2(0, 10) * s, 2.0 * s, BLUE)


## Low power: a lightning bolt.
static func bolt(ci: CanvasItem, p: Vector2, s: float, pulse: float) -> void:
	ci.draw_circle(p, 12.0 * s, BACK)
	var c := Color(1.0, 0.88, 0.3, 0.6 + 0.4 * pulse)
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(3, -9) * s, p + Vector2(-6, 2) * s, p + Vector2(1, 2) * s]), c)
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-3, 9) * s, p + Vector2(6, -2) * s, p + Vector2(-1, -2) * s]), c)
