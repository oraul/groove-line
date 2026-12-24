extends PanelContainer
## The coach's card under the status line: what to do next, and a button that shows where. A tap folds it
## to one line. It folds itself while a panel or another tool needs the room, and the message strip moves
## down to stay below it.

const Kit := preload("res://src/ui/kit.gd")
const NAME_PX := 28
const TEXT_PX := 25
const GAP := 8.0

var coach: Node
var hud: Control
var _tap: Button
var _icon: Kit.Icon
var _title: Label
var _fold: Chevron
var _text: Label
var _hint: Label
var _tower: Label
var _button: Button
var _body: HBoxContainer
var _step: Dictionary = {}
var _explain: Dictionary = {}
## Where the message strip starts when the card is away.
var _alerts_top: float = 0.0
var _frame: Highlight


## A small arrow that says which way the card folds.
class Chevron extends Control:
	var down: bool = true:
		set(v):
			if down != v:
				down = v
				queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(36, 36)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var y := 5.0 if down else -5.0
		var c := size * 0.5
		draw_polyline(PackedVector2Array([c + Vector2(-10, -y), c + Vector2(0, y), c + Vector2(10, -y)]), Kit.DIM, 4.0, true)


## A pulsing frame around the piece to pick in the Build panel.
class Highlight extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
		var box := StyleBoxFlat.new()
		box.draw_center = false
		box.border_color = Color(Kit.ACCENT, 0.5 + 0.5 * pulse)
		box.set_border_width_all(5)
		box.set_corner_radius_all(18)
		draw_style_box(box, Rect2(Vector2.ZERO, size))


func _init(owner_coach: Node, h: Control) -> void:
	coach = owner_coach
	hud = h
	_alerts_top = h.alerts.offset_top
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	offset_left = h.EDGE
	offset_right = -h.EDGE
	offset_top = _alerts_top
	# The whole card folds and unfolds; the button on it lies on top.
	_tap = Kit.button("", _tapped, "Bare")
	_tap.mouse_filter = Control.MOUSE_FILTER_STOP
	for s in ["normal", "hover", "pressed"]:
		_tap.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	add_child(_tap)
	var all := Kit.column(4)
	all.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(all)
	var top := Kit.row(10)
	all.add_child(top)
	_icon = Kit.Icon.new("goals", 34, Kit.ACCENT)
	top.add_child(_icon)
	_title = Kit.label("", NAME_PX)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.clip_text = true
	top.add_child(_title)
	_fold = Chevron.new()
	top.add_child(_fold)
	_body = Kit.row(14)
	all.add_child(_body)
	var words := Kit.column(4)
	_body.add_child(words)
	_text = Kit.label("", TEXT_PX, Kit.DIM, true)
	words.add_child(_text)
	_hint = Kit.label("", TEXT_PX, Kit.ACCENT, true)
	words.add_child(_hint)
	_tower = Kit.label("", TEXT_PX, Kit.BLUE, true)
	words.add_child(_tower)
	_button = Kit.button("Show me", _pressed, "Primary")
	_button.custom_minimum_size = Vector2(140, Kit.TAP)
	_button.size_flags_vertical = Control.SIZE_SHRINK_END
	_body.add_child(_button)


func show_step(step: Dictionary, explain: Dictionary) -> void:
	_step = step
	_explain = explain
	var e := explaining_now()
	var from: Dictionary = explain if e else step
	if from.is_empty():
		return
	_put(_title, from["title"])
	_put(_text, from["text"])
	_put(_hint, "" if e else step["hint"])
	_hint.visible = _hint.text != ""
	_put(_tower, "" if e or step.get("in_hand", false) else step.get("tower", ""))
	_tower.visible = _tower.text != ""
	_button.text = "Got it" if e else "Show me"
	_button.visible = e or coach.can_show()
	var bad: bool = step.get("urgent", false) and not e
	_icon.icon = "info" if e or bad else "goals"
	_icon.color = Kit.BAD if bad else (Kit.BLUE if e else Kit.ACCENT)
	var look := Kit.box(Kit.PANEL, 24, 14)
	look.border_width_left = 6
	look.border_color = _icon.color
	add_theme_stylebox_override("panel", look)
	_fit()


func _put(l: Label, text: String) -> void:
	if l.text != text:
		l.text = text


## An explanation has the card, unless something is wrong or a piece is in hand.
func explaining_now() -> bool:
	# A problem comes before an explanation, unless the explanation is about that very problem.
	var other: bool = _step.get("urgent", false) and _step["id"] != _explain.get("id", "")
	return not _explain.is_empty() and not other and hud.tool == null


## The explanation can be read right now.
func explaining() -> bool:
	return visible and _body.visible and explaining_now()


func _tapped() -> void:
	if not _forced():
		coach.fold(not coach.collapsed)


func _pressed() -> void:
	if explaining_now():
		coach.dismiss()
	else:
		coach.show_me()


## Something else needs the room: a panel, a tall card or a tool the step is not about.
func _forced() -> bool:
	var open: Control = hud.open_panel()
	return hud.sheet != null or (open != null and (open != hud.card or open.size.y > hud.size.y * 0.45)) \
		or (hud.tool != null and not _step.get("in_hand", false))


func _process(_delta: float) -> void:
	_fit()


func _fit() -> void:
	if _step.is_empty() or hud.dialog.visible:
		leave()
		return
	visible = true
	var open: bool = not coach.collapsed and not _forced()
	if _body.visible != open:
		_body.visible = open
	_fold.down = not open
	_fold.visible = not _forced()
	custom_minimum_size.y = Kit.TAP
	var want := get_combined_minimum_size().y
	if absf(size.y - want) > 0.5:
		offset_bottom = offset_top + want
	# A panel that still reaches this far up wins.
	var below: Control = hud.open_panel()
	if below != null and below.is_inside_tree() and below.size.y > 0.0 and below.position.y < position.y + want:
		leave()
		return
	hud.alerts.offset_top = _alerts_top + want + GAP
	_frame_wanted()


## Hides the card and gives the message strip its place back.
func leave() -> void:
	visible = false
	hud.alerts.offset_top = _alerts_top
	_frame_wanted()


## Points out the piece to choose while the Build panel is open.
func _frame_wanted() -> void:
	var target: Control = null
	if hud.sheet != null and hud.sheet_name == "build":
		var id: String = _step.get("def_id", "")
		if id != "" and Defs.buildings.has(id) and Defs.buildings[id]["category"] == hud.sheet.category:
			target = hud.sheet.card_of(id)
	if _frame != null and is_instance_valid(_frame) and _frame.get_parent() != target:
		_frame.queue_free()
		_frame = null
	elif _frame != null and not is_instance_valid(_frame):
		_frame = null
	if _frame == null and target != null:
		_frame = Highlight.new()
		target.add_child(_frame)
