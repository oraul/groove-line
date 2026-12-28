extends Control
## The grid of one line of a song: time from left to right, high notes on top. A tap puts a note or takes it away. It is
## drawn again only when something changed; the play line is a child that just moves.

signal tapped(step: int, row: int)

const Kit := preload("res://src/ui/kit.gd")
const Songbook := preload("res://src/systems/band/songbook.gd")
const Music := preload("res://src/data/band_music.gd")
const COLORS := {"melody": Color("f2a63c"), "bass": Color("7cc0f0"), "drum": Color("ff8371")}
const CELL := Color(0.24, 0.205, 0.215)
const HOME := Color(0.33, 0.285, 0.28)
## Further than this and the finger was scrolling.
const SLACK := 16.0

var song: Dictionary
var line: String
var locked: bool
var cell := Vector2(40, 40)
var _down := Vector2(-1, -1)
var _head: ColorRect


## `wide`: the room for 16 steps.
func _init(s: Dictionary, l: String, wide: float, high: float, is_locked: bool) -> void:
	song = s
	line = l
	locked = is_locked
	cell = Vector2(wide / Music.SHORT, high / Songbook.rows(line))
	custom_minimum_size = Vector2(cell.x * int(song["steps"]), high)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_head = ColorRect.new()
	_head.color = Color(1, 1, 1, 0.75)
	_head.size = Vector2(4, high)
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head.visible = false
	add_child(_head)


## Moves the play line; below 0 it is hidden.
func show_step(step: float) -> void:
	_head.visible = step >= 0.0
	_head.position.x = step * cell.x - 2.0


## Whether a row is the one the scale begins with.
func is_home(row: int) -> bool:
	return line != "drum" and row % Music.SCALES[song["scale"]]["steps"].size() == 0


func rect_of(step: int, row: int) -> Rect2:
	return Rect2(step * cell.x, size.y - (row + 1) * cell.y, cell.x, cell.y)


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	# Compared on the screen: the grid itself moves when it is scrolled.
	if event.pressed:
		_down = event.global_position
	elif _down.x >= 0.0:
		var near := _down.distance_to(event.global_position) <= SLACK
		_down = Vector2(-1, -1)
		var at := Vector2i((Vector2(event.position.x, size.y - event.position.y) / cell).floor())
		if near and at.x >= 0 and at.x < int(song["steps"]) and at.y >= 0 and at.y < Songbook.rows(line):
			tapped.emit(at.x, at.y)


func _draw() -> void:
	var fade := 0.35 if locked else 1.0
	for row in Songbook.rows(line):
		for step in int(song["steps"]):
			var c := HOME if is_home(row) else CELL
			# Beats are told apart by two shades, the first of each bar by a gap.
			if step / 4 % 2 == 1:
				c = c.darkened(0.24)
			draw_rect(rect_of(step, row).grow(-1.5), Color(c, fade))
	for step in range(8, int(song["steps"]), 8):
		draw_rect(Rect2(step * cell.x - 1.5, 0, 3, size.y), Color(Kit.DIM, 0.6 * fade))
	if locked:
		return
	for n in song["lines"][line]:
		if n[0] < int(song["steps"]):
			draw_style_box(Kit.box(COLORS[line], 9, 0), rect_of(n[0], n[1]).grow(-3.0))
	if line == "drum":
		for row in Songbook.rows(line):
			for part in range(0, int(song["steps"]), Music.SHORT):
				var at := rect_of(part, row).position + Vector2(9, 26)
				draw_string_outline(get_theme_default_font(), at, Music.DRUMS[row][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, Color(0, 0, 0, 0.6))
				draw_string(get_theme_default_font(), at, Music.DRUMS[row][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Kit.TEXT)
