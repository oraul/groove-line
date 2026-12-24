extends Control
## The screen during a show: dark bars at the edges, a banner with the name of the shipment, and a cover that
## takes the touches so a tap skips the show. The rest of the interface fades out meanwhile.

const Kit := preload("res://src/ui/kit.gd")

signal skipped()

const FADE := 0.45
const BAR := 92.0
## What the radio banner and the bottom bar take at most.
const RADIO := 370.0
## Seconds after which a banner that found no room is forgotten.
const PATIENCE := 20.0

## 0..1: how dark the whole screen is.
var veil: float = 0.0

var _hud: Control
var _title: Label
var _line: Label
var _hint: Label
var _colour := Color.WHITE
var _left: float = 0.0
var _show: float = 0.0
var _bars: float = 0.0
var _cinema: bool = false
var _wait: float = 0.0
## Seconds a plain banner has waited for a free screen.
var _held: float = 0.0


func _init(hud: Control) -> void:
	_hud = hud
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_title = Kit.label("", 46)
	_line = Kit.label("", 29, Kit.TEXT, true)
	_hint = Kit.label("Tap to skip", Kit.SMALL, Kit.DIM)
	for l in [_title, _line, _hint]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(l)


func present(title: String, line: String, colour: Color, seconds: float, cinema: bool) -> void:
	_title.text = title
	_line.text = line
	_colour = colour
	_left = seconds
	_wait = 0.5 if cinema else 0.0
	_held = 0.0
	_cinema = cinema
	_hint.visible = cinema
	mouse_filter = Control.MOUSE_FILTER_STOP if cinema else Control.MOUSE_FILTER_IGNORE
	visible = true


func dismiss() -> void:
	_left = 0.0
	_wait = 0.0
	_cinema = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func showing() -> bool:
	return visible


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed or event is InputEventMouseButton and event.pressed:
		# The first moment is safe from a tap that was meant for the map.
		if _show > 0.3:
			skipped.emit()
	accept_event()


func advance(delta: float) -> void:
	if not visible:
		return
	# A plain banner has no business on top of something the player is reading. It comes afterwards, or not at all.
	if not _cinema and _bars <= 0.0 and _left > 0.0 and _in_use():
		_held += delta
		if _held > PATIENCE:
			dismiss()
		_wait = maxf(_wait, 0.4)
	_wait -= delta
	if _wait <= 0.0:
		_left -= delta
	_show = move_toward(_show, 1.0 if _left > 0.0 and _wait <= 0.0 else 0.0, delta / FADE)
	_bars = move_toward(_bars, 1.0 if _cinema else 0.0, delta / FADE)
	_interface(1.0 - _bars)
	if _show <= 0.0 and _bars <= 0.0 and _left <= 0.0 and veil <= 0.0:
		visible = false
		return
	var ease_in := smoothstep(0.0, 1.0, _show)
	# A plain banner goes between the messages above and the radio below.
	var middle: float = _hud.alerts.offset_top + (_hud.alerts.size.y if _hud.alerts.get_child_count() > 0 else 0.0)
	middle = (middle + size.y - RADIO) * 0.5
	# With a request open, the buttons on the left reach up to it.
	var story: Control = _hud.get_meta("story", null)
	if story != null and story._left.is_visible_in_tree():
		middle = minf(middle, story._left.position.y - 80.0)
	var y := (size.y * 0.862 if _bars > 0.0 or _cinema else middle) + 24.0 * (1.0 - ease_in)
	for l in [[_title, y - 52.0, 60.0], [_line, y + 8.0, 40.0], [_hint, size.y - BAR + 18.0, 40.0]]:
		l[0].position = Vector2(30, l[1])
		l[0].size = Vector2(size.x - 60, l[2])
		l[0].modulate.a = ease_in
	queue_redraw()


func _in_use() -> bool:
	return _hud.dialog.visible or _hud.open_panel() != null or _hud.tool != null


## Fades the rest of the interface.
func _interface(alpha: float) -> void:
	var all: Control = _hud.alerts.get_parent()
	all.modulate.a = alpha
	all.visible = alpha > 0.0


func _exit_tree() -> void:
	if is_instance_valid(_hud) and _hud.alerts != null:
		_interface(1.0)


func _draw() -> void:
	var dark := Color(0.04, 0.025, 0.035)
	if veil > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(dark, veil))
	var bar := BAR * smoothstep(0.0, 1.0, _bars)
	if bar > 0.0:
		draw_rect(Rect2(0, 0, size.x, bar), dark)
		draw_rect(Rect2(0, size.y - bar, size.x, bar), dark)
	if _show <= 0.0:
		return
	var a := smoothstep(0.0, 1.0, _show)
	var y := _title.position.y - 16.0
	var mid := size.x * 0.5
	var clear := Color(dark, 0.0)
	var full := Color(dark, 0.86 * a)
	for s in [[0.0, mid, clear, full], [mid, size.x, full, clear]]:
		draw_polygon(PackedVector2Array([Vector2(s[0], y), Vector2(s[1], y), Vector2(s[1], y + 136.0), Vector2(s[0], y + 136.0)]),
			PackedColorArray([s[2], s[3], s[3], s[2]]))
	# A line in the family's colour that opens from the middle.
	var half := size.x * 0.4 * a
	for edge in [y, y + 134.0]:
		draw_polygon(PackedVector2Array([Vector2(mid - half, edge), Vector2(mid, edge - 2.0), Vector2(mid + half, edge), Vector2(mid, edge + 2.0)]),
			PackedColorArray([Color(_colour, 0.0), Color(_colour, a), Color(_colour, 0.0), Color(_colour, a)]))
