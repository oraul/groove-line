extends PanelContainer
## A small strip under the status line: where the sun or moon stands, the time of day and the weather.
## The status line moves up a little to make room, and the message strip and the coach's card down.

const Kit := preload("res://src/ui/kit.gd")
const TEXT_PX := 23
const HEIGHT := 36.0
const EVERY := 0.25
const COLOURS := {"Clear": Color("cfc8c4"), "Dusty": Color("e0b070"), "Storm": Color("ff9d5c"), "Meteor shower": Color("a9c8ff")}

var _weather: Node
var _dial: Dial
var _sign: Sign
var _time: Label
var _word: Label
var _since: float = 1.0


func _init(weather: Node, hud: Control) -> void:
	_weather = weather
	name = "Weather"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look := Kit.box(Kit.PANEL, 16, 12)
	look.content_margin_top = 2
	look.content_margin_bottom = 2
	add_theme_stylebox_override("panel", look)
	var row := Kit.row(8)
	add_child(row)
	_dial = Dial.new()
	row.add_child(_dial)
	_time = Kit.label("", TEXT_PX)
	row.add_child(_time)
	_sign = Sign.new()
	row.add_child(_sign)
	_word = Kit.label("", TEXT_PX)
	row.add_child(_word)
	var alerts: Control = hud.alerts
	var strip: Control = hud._status.get_parent()
	strip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	custom_minimum_size.y = HEIGHT
	position = Vector2(hud.EDGE, hud.EDGE + strip.custom_minimum_size.y + 4.0)
	alerts.offset_top = maxf(alerts.offset_top, position.y + HEIGHT + 6.0)
	alerts.get_parent().add_child(self)
	# Below the panels, so an open one is never covered.
	alerts.get_parent().move_child(self, 0)


func _process(delta: float) -> void:
	_since += delta
	if _since < EVERY:
		return
	_since = 0.0
	_put(_time, _weather.time_text())
	var word: String = _weather.weather_text()
	if _word.text != word:
		_put(_word, word)
		_word.add_theme_color_override("font_color", COLOURS.get(word, Kit.TEXT))
		_sign.what = word
		_sign.queue_redraw()
	_sign.night = _weather.is_night()
	_dial.show_part(fposmod(Sim.time / Sim.DAY, 1.0))
	if word == "Storm":
		_sign.queue_redraw()


func _put(l: Label, text: String) -> void:
	if l.text != text:
		l.text = text
		reset_size()


## The sky as a half circle: the sun crosses it by day, the moon by night.
class Dial extends Control:
	const NIGHT_FROM := 0.70
	var _part: float = -1.0

	func _init() -> void:
		custom_minimum_size = Vector2(50, 30)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_part(p: float) -> void:
		if absf(p - _part) > 0.004:
			_part = p
			queue_redraw()

	func _draw() -> void:
		var night := _part >= NIGHT_FROM
		var f := (_part - NIGHT_FROM) / (1.0 - NIGHT_FROM) if night else _part / NIGHT_FROM
		var c := Vector2(25, 26)
		draw_arc(c, 19.0, PI, TAU, 20, Color(1, 1, 1, 0.22), 2.0, true)
		draw_line(Vector2(2, 27), Vector2(48, 27), Color(1, 1, 1, 0.35), 2.0)
		var p := c + Vector2.from_angle(PI + PI * f) * 19.0
		p.y = minf(p.y, 22.0)
		if night:
			draw_circle(p, 7.0, Color("c9d8ff"), true, -1.0, true)
			draw_circle(p + Vector2(3.4, -2.0), 5.6, Color("1b1617"), true, -1.0, true)
		else:
			draw_circle(p, 10.0, Color(1.0, 0.8, 0.35, 0.3), true, -1.0, true)
			draw_circle(p, 6.5, Color("ffc94f"), true, -1.0, true)


## A picture for the weather.
class Sign extends Control:
	var what: String = "Clear"
	var night: bool = false:
		set(v):
			if night != v:
				night = v
				queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(28, 28)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var col: Color = COLOURS.get(what, Color.WHITE)
		match what:
			"Storm", "Dusty":
				# Gusts, curling up at the end.
				for i in 3:
					var y := 8.0 + i * 6.5
					var x := 2.0 + (i % 2) * 4.0
					draw_line(Vector2(x, y), Vector2(x + 15.0, y), Color(col, 1.0 if what == "Storm" else 0.8), 2.6, true)
					draw_arc(Vector2(x + 15.0, y - 3.0), 3.0, PI * 0.5, -PI * 0.7, 10, Color(col, 1.0 if what == "Storm" else 0.8), 2.6, true)
			"Meteor shower":
				draw_line(Vector2(25, 3), Vector2(10, 18), Color(col, 0.7), 3.0, true)
				draw_circle(Vector2(8, 20), 5.0, Color("ffc27a"), true, -1.0, true)
				draw_line(Vector2(14, 2), Vector2(6, 10), Color(col, 0.45), 2.0, true)
			_:
				if night:
					# Stars.
					for s in [[Vector2(9, 9), 5.0], [Vector2(20, 14), 4.0], [Vector2(10, 21), 3.0]]:
						draw_line(s[0] - Vector2(s[1], 0), s[0] + Vector2(s[1], 0), col, 1.8, true)
						draw_line(s[0] - Vector2(0, s[1]), s[0] + Vector2(0, s[1]), col, 1.8, true)
				else:
					# A small cloudless sky: a ring with rays.
					draw_arc(Vector2(14, 14), 5.0, 0.0, TAU, 20, col, 2.4, true)
					for i in 8:
						var d := Vector2.from_angle(i * TAU / 8.0)
						draw_line(Vector2(14, 14) + d * 8.5, Vector2(14, 14) + d * 12.0, col, 2.2, true)
