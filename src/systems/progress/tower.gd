extends RefCounted
## Draws the elevator tower: a stack of atlas pieces that grows with each finished section, the cable into
## the sky, and the cargo cabin that rides up when a shipment is sent.

## Pieces per section, bottom to top: [sprite, scale, height it adds in pixels].
const PIECES := [
	[["rocket_baseB", 1.9, 150.0]],
	[["structure_detailed", 1.0, 73.0], ["structure_detailed", 1.0, 73.0]],
	[["structure_diagonal", 1.0, 73.0], ["rocket_fuelA", 1.05, 42.0]],
	[["rocket_sidesA", 1.05, 82.0]],
	[["rocket_finsB", 1.05, 56.0], ["rocket_topB", 1.05, 78.0]],
]
const CABLE := Color(0.88, 0.92, 1.0)
## How far the cable can be seen above the tower.
const CABLE_LENGTH := 900.0
const RIDE_SECONDS := 7.0

var _riding: bool = false
var _ride_from: float = -1.0


func start_ride(_index: int) -> void:
	_riding = true
	_ride_from = -1.0


func stop_ride() -> void:
	_riding = false


func collect(view: WorldView, out: Array, b: Building, sections: int) -> void:
	if sections <= 0:
		return
	if _riding:
		if _ride_from < 0.0:
			_ride_from = view.clock
		if view.clock - _ride_from > RIDE_SECONDS:
			_riding = false
	view.add_custom(out, b.centre(), float(b.level), _paint.bind(view, b, sections), 0.2)


func _paint(ci: CanvasItem, view: WorldView, b: Building, sections: int) -> void:
	var foot := view.cell_pos(b.centre(), float(b.level))
	var ride := (view.clock - _ride_from) / RIDE_SECONDS if _riding else -1.0
	var top := 0.0
	for i in sections:
		for p in PIECES[i]:
			top += p[2]
	if sections >= 3:
		var from := foot + Vector2(0, -top)
		ci.draw_polyline_colors(PackedVector2Array([from, from + Vector2(0, -CABLE_LENGTH)]),
			PackedColorArray([CABLE, Color(CABLE, 0.0)]), 4.0)
	var at := 0.0
	for i in sections:
		for p in PIECES[i]:
			Art.draw_sprite(ci, p[0], b.facing, view.rot, foot + Vector2(0, -at), Color.WHITE, p[1])
			at += p[2]
	if ride >= 0.0:
		# The cabin climbs the front of the tower, faster and faster, and fades high above it.
		var h := ride * ride * (top + CABLE_LENGTH * 0.8)
		var fade := clampf((1.0 - ride) * 4.0, 0.0, 1.0)
		var spot := foot + Vector2(0, 26.0 - h)
		ci.draw_circle(spot + Vector2(0, -34), 62.0, Color(1.0, 0.85, 0.4, 0.18 * fade))
		Art.draw_sprite(ci, "monorail_trainBox", b.facing, view.rot, spot, Color(1, 1, 1, fade), 0.8)
