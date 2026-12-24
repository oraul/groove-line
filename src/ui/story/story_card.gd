extends PanelContainer
## The card of a site, of what was found there, of an event or of a request from orbit. It sits where the
## HUD's own card does. show_page() fills it from a plain description:
##   {key, icon | site, title, sub, text, items: {item: n}, notes: [[text, colour]],
##    choices: [{label, note, ok, kind, action: Callable}], fold: bool}

const Kit := preload("res://src/ui/kit.gd")
const StoryIcon := preload("res://src/ui/story/story_icon.gd")
const Progress := preload("res://src/systems/progress.gd")
const Picture := preload("res://src/ui/story/picture.gd")
## Buttons do not answer this long after the card appears, so a finger on its way to the map picks nothing.
const GUARD_MS := 450

var on_close: Callable
var _head: HBoxContainer
var _body: VBoxContainer
var _born: int = 0
var _key: String = ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var look := Kit.box(Kit.PANEL, 24, 16)
	look.border_width_top = 5
	look.border_color = Kit.ACCENT
	add_theme_stylebox_override("panel", look)
	var all := Kit.column(12)
	add_child(all)
	_head = Kit.row(16)
	all.add_child(_head)
	_body = Kit.column(10)
	all.add_child(_body)


func show_page(p: Dictionary) -> void:
	if p["key"] != _key or not visible:
		_born = Time.get_ticks_msec()
	_key = p["key"]
	visible = true
	var sign_of: Array = [p["key"], p["title"], p.get("sub", ""), p["text"], p.get("items", {}), p.get("notes", []),
		p.get("choices", []).map(func(c: Dictionary) -> Array: return [c["label"], c.get("note", ""), c.get("ok", true)])]
	Kit.sync(_body, sign_of, _fill.bind(p))


func leave() -> void:
	visible = false
	_key = ""


func _fill(p: Dictionary) -> void:
	Kit.clear(_head)
	if p.has("site"):
		var frame := Kit.panel(Color(0, 0, 0, 0), 14, 0)
		frame.add_child(Picture.new(p["site"], Vector2(186, 120)))
		_head.add_child(frame)
	else:
		_head.add_child(StoryIcon.new(p.get("icon", "event"), 56, Kit.ACCENT))
	var words := Kit.column(2)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := Kit.label(p["title"], 32, Kit.TEXT, true)
	words.add_child(title)
	if p.get("sub", "") != "":
		words.add_child(Kit.label(p["sub"], 24, Kit.ACCENT, true))
	_head.add_child(words)
	var close := Kit.button("", func() -> void: on_close.call(), "Bare")
	var icon := StoryIcon.new("down" if p.get("fold", false) else "close", 44, Kit.TEXT)
	if p.get("fold", false):
		icon.draw.connect(func() -> void: icon.draw_polyline(PackedVector2Array([Vector2(10, 17), Vector2(22, 29), Vector2(34, 17)]), Kit.TEXT, 4.5, true))
	icon.position = Vector2(22, 22)
	close.add_child(icon)
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_head.add_child(close)
	if p["text"] != "":
		_body.add_child(Kit.label(p["text"], 27, Kit.TEXT, true))
	if not p.get("items", {}).is_empty():
		var line := Kit.flow()
		for item in p["items"]:
			line.add_child(Kit.chip(item, Progress.count_item(item, p["items"][item]), Kit.GOOD, 36))
		_body.add_child(line)
	for n in p.get("notes", []):
		_body.add_child(Kit.label(n[0], 25, n[1], true))
	for c in p.get("choices", []):
		_body.add_child(_choice(c))


func _choice(c: Dictionary) -> Button:
	var note: String = c.get("note", "")
	var ok: bool = c.get("ok", true)
	var strong: bool = c.get("kind", "") == "Primary" and ok
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	var name_label := Kit.label(c["label"], 28, Kit.ON_ACCENT if strong else (Kit.TEXT if ok else Kit.FAINT), true)
	col.add_child(name_label)
	var tall := 40.0
	if note != "":
		var l := Kit.label(note, 24, Kit.ON_ACCENT if strong else (Kit.DIM if ok else Kit.FAINT), true)
		col.add_child(l)
		var font := get_theme_default_font()
		tall += font.get_multiline_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, 620.0, 24).y
	var b := Kit.card_button(col, func() -> void:
		if Time.get_ticks_msec() - _born >= GUARD_MS:
			c["action"].call(), Vector2(0, tall + 22), c.get("kind", ""))
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	col.offset_left = 20
	b.disabled = not ok
	return b
