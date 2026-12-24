extends "res://src/ui/icon.gd"
## The interface's line icons plus the few that belong to discoveries and events: "book", "radio", "event",
## "crew", "find". Anything else is drawn by the base.


func _init(icon_name: String = "", px: float = 40.0, tint: Color = Color.WHITE) -> void:
	super(icon_name, px, tint)


func _draw() -> void:
	var s := minf(size.x, size.y) / 24.0
	var o := size * 0.5 - Vector2(12, 12) * s
	var w := 2.4 * s
	match icon:
		"book":
			for side in [-1.0, 1.0]:
				_line([12, 7, 12 + side * 4, 5, 12 + side * 9, 5.5, 12 + side * 9, 18, 12 + side * 4, 17.5, 12, 19.5], o, s, w)
			_line([12, 7, 12, 19.5], o, s, w)
			_line([5.8, 9.5, 9, 9.3], o, s, w * 0.8)
			_line([15, 9.3, 18.2, 9.5], o, s, w * 0.8)
			_line([5.8, 13, 9, 12.8], o, s, w * 0.8)
			_line([15, 12.8, 18.2, 13], o, s, w * 0.8)
		"radio":
			draw_circle(o + Vector2(12, 12) * s, 2.4 * s, color, true, -1.0, true)
			for r in [5.5, 9.5]:
				draw_arc(o + Vector2(12, 12) * s, r * s, -0.8, 0.8, 12, color, w, true)
				draw_arc(o + Vector2(12, 12) * s, r * s, PI - 0.8, PI + 0.8, 12, color, w, true)
		"event":
			_line([4, 5, 20, 5, 20, 16, 11, 16, 7, 20, 7, 16, 4, 16, 4, 5], o, s, w)
			_line([12, 8, 12, 10.6], o, s, w)
			draw_circle(o + Vector2(12, 13.4) * s, 1.4 * s, color, true, -1.0, true)
		"find":
			_line([12, 3, 14.4, 9.6, 21, 12, 14.4, 14.4, 12, 21, 9.6, 14.4, 3, 12, 9.6, 9.6, 12, 3], o, s, w)
		_:
			super()


func _line(pts: Array, o: Vector2, s: float, w: float) -> void:
	var p := PackedVector2Array()
	for i in range(0, pts.size(), 2):
		p.append(o + Vector2(pts[i], pts[i + 1]) * s)
	draw_polyline(p, color, w, true)
