extends RefCounted
## A bouncing arrow and a pulsing ring over one spot on the map, for a few seconds. It joins the view's
## overlay painters only while it has something to show.

const Kit := preload("res://src/ui/kit.gd")
const Marks := preload("res://src/systems/production/marks.gd")
const FADE := 0.5

## Set while the arrow belongs to the piece in hand and should leave with it.
var by_tool: bool = false
var _view: WorldView = null
var _cell := Vector2.ZERO
var _up: float = 0.0
var _left: float = 0.0


## `up` lifts the arrow over a building: negative pixels above its ground point.
func point(view: WorldView, cell: Vector2, up: float, seconds: float) -> void:
	_cell = cell
	_up = up
	_left = seconds
	if _view == null:
		_view = view
		view.overlay_painters.append(_paint)


func stop() -> void:
	if _view != null and is_instance_valid(_view):
		_view.overlay_painters.erase(_paint)
	_view = null
	_left = 0.0
	by_tool = false


func run(delta: float) -> void:
	if _view == null:
		return
	_left -= delta
	if _left <= 0.0:
		stop()


func active() -> bool:
	return _view != null


func _paint(ci: CanvasItem) -> void:
	var s := Marks.scale_for(_view.zoom)
	var alpha := clampf(_left / FADE, 0.0, 1.0)
	var beat := 0.5 + 0.5 * sin(_view.clock * 5.0)
	var ground := _view.cell_pos(_cell)
	for i in 2:
		var grow := fposmod(_view.clock * 0.8 + i * 0.5, 1.0)
		var ring := Art._ellipse(ground, (22.0 + 50.0 * grow) * s, (11.0 + 25.0 * grow) * s, 32)
		ring.append(ring[0])
		ci.draw_polyline(ring, Color(Kit.ACCENT, (1.0 - grow) * alpha), 5.0 * s, true)
	var tip := ground + Vector2(0, _up - (14.0 + 16.0 * beat) * s)
	var back := Color(Kit.PANEL, alpha)
	ci.draw_colored_polygon(_arrow(tip + Vector2(0, 6) * s, s * 1.18), back)
	ci.draw_colored_polygon(_arrow(tip, s), Color(Kit.ACCENT, alpha))


static func _arrow(tip: Vector2, s: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in [Vector2(0, 0), Vector2(-27, -30), Vector2(-11, -30), Vector2(-11, -62), Vector2(11, -62), Vector2(11, -30), Vector2(27, -30)]:
		out.append(tip + p * s)
	return out
