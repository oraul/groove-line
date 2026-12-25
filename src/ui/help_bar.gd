extends VBoxContainer
## The Help button on the card of a miner or machine. Every tap speeds the building up for a moment; the line at the
## bottom of the button shows how far the next piece is.

const Kit := preload("res://src/ui/kit.gd")
const Help := preload("res://src/systems/production/help.gd")
const HEIGHT := 96.0

var building: Building = null
var _button: Button
var _title: Label
var _say: Label
var _line: Line


## How far the next piece is, 0..1.
class Line extends Control:
	var part: float = 0.0:
		set(v):
			if absf(v - part) > 0.002:
				part = v
				queue_redraw()

	func _init() -> void:
		custom_minimum_size.y = 8
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(Kit.ON_ACCENT, 0.25))
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * part, size.y)), Kit.ON_ACCENT)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var col := Kit.column(0)
	_title = Kit.label("Help", 30, Kit.ON_ACCENT)
	_say = Kit.label("", 24, Kit.ON_ACCENT)
	for l: Label in [_title, _say]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	_line = Line.new()
	col.add_child(_line)
	_button = Kit.card_button(col, tap, Vector2(0, HEIGHT), "Primary")
	add_child(_button)


## Shows the button for a building it can help, and hides it for any other.
func show_for(b: Building) -> void:
	building = b
	visible = _offered(b)
	_update()


static func _offered(b: Building) -> bool:
	var machines := Sim.sys("machines")
	if b == null or machines == null or not machines.has_method("can_help"):
		return false
	# A full miner keeps the button, so the card does not jump each time somebody empties it.
	return machines.can_help(b) or (b.built and not b.remove_marked and b.cls() == "miner" and b.data.get("item", "") != "")


func _process(_delta: float) -> void:
	if visible and building != null:
		_update()


func _update() -> void:
	if not visible:
		return
	var can: bool = Sim.sys("machines").can_help(building)
	var left := Help.left(building)
	_button.disabled = not can
	var ink := Kit.ON_ACCENT if can else Kit.DIM
	if _title.get_theme_color("font_color") != ink:
		_title.add_theme_color_override("font_color", ink)
		_say.add_theme_color_override("font_color", ink)
	_say.text = "Helped: runs faster for %d s" % ceili(left) if left > 0.0 \
		else ("Keep tapping to make it run faster" if can else "It is full, so helping does nothing")
	_line.part = Help.part_done(building) if can else 0.0


func tap() -> void:
	if building != null:
		push(building)
		_update()


## Helps a building once, with something to see and hear. Returns false when there is nothing to help with.
static func push(b: Building) -> bool:
	var machines := Sim.sys("machines")
	if machines == null or not machines.has_method("help") or not machines.help(b):
		return false
	var fx := Sim.sys("fx")
	if fx != null:
		fx.burst(b.centre(), "pop")
		fx.works.finished(b)
	var audio := Sim.sys("audio")
	if audio != null:
		audio.sfx("tap")
	return true
