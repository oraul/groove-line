extends RefCounted
## Shared look of the interface: colours, theme and small builders, so every panel matches.

const Icon := preload("res://src/ui/icon.gd")

const PANEL := Color(0.105, 0.085, 0.09, 0.94)
const CARD := Color(0.2, 0.17, 0.175, 0.95)
const BUTTON := Color(0.27, 0.235, 0.24, 0.97)
const BUTTON_DOWN := Color(0.38, 0.33, 0.33, 1.0)
const TEXT := Color(0.96, 0.94, 0.91)
const DIM := Color(0.76, 0.72, 0.70)
const FAINT := Color(0.52, 0.48, 0.47)
const ACCENT := Color("f2a63c")
const ON_ACCENT := Color(0.13, 0.09, 0.05)
const GOOD := Color("86d684")
const BAD := Color("ff8371")
const BLUE := Color("7cc0f0")

## Smallest side of anything that can be tapped.
const TAP := 88.0
const SMALL := 24
const BODY := 27
const LARGE := 32

static var _theme: Theme


static func box(color: Color, radius: int = 18, pad: int = 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font_size = BODY
	t.set_stylebox("panel", "PanelContainer", box(PANEL, 24, 14))
	t.set_color("font_color", "Label", TEXT)
	for n in ["VBoxContainer", "HBoxContainer"]:
		t.set_constant("separation", n, 10)
	for n in ["h_separation", "v_separation"]:
		t.set_constant(n, "GridContainer", 10)
		t.set_constant(n, "HFlowContainer", 12)
	_button_type(t, "Button", BUTTON, BUTTON_DOWN, TEXT)
	t.add_type("Primary")
	t.set_type_variation("Primary", "Button")
	_button_type(t, "Primary", ACCENT, ACCENT.darkened(0.2), ON_ACCENT)
	t.add_type("Danger")
	t.set_type_variation("Danger", "Button")
	_button_type(t, "Danger", Color("8c3a31"), Color("a84a3f"), TEXT)
	t.add_type("Chosen")
	t.set_type_variation("Chosen", "Button")
	_button_type(t, "Chosen", BUTTON, BUTTON_DOWN, ACCENT)
	for s in ["normal", "hover", "pressed"]:
		var b: StyleBoxFlat = t.get_stylebox(s, "Chosen")
		b.set_border_width_all(3)
		b.border_color = ACCENT
	t.add_type("Bare")
	t.set_type_variation("Bare", "Button")
	_button_type(t, "Bare", Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.1), TEXT)
	_theme = t
	return t


static func _button_type(t: Theme, kind: String, up: Color, down: Color, text: Color) -> void:
	# Touch screens have no hover, so it must look like the resting state.
	t.set_stylebox("normal", kind, box(up, 18, 10))
	t.set_stylebox("hover", kind, box(up, 18, 10))
	t.set_stylebox("pressed", kind, box(down, 18, 10))
	t.set_stylebox("disabled", kind, box(Color(BUTTON, 0.4), 18, 10))
	t.set_stylebox("focus", kind, StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, kind, text)
	t.set_color("font_disabled_color", kind, FAINT)


static func label(text: String, px: int = BODY, color: Color = TEXT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", -2)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## kind: "" (normal), "Primary", "Danger", "Chosen" or "Bare".
static func button(text: String, action: Callable, kind: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	# Lets a drag that starts on the button scroll the list around it.
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.custom_minimum_size = Vector2(TAP, TAP)
	b.theme_type_variation = kind
	# After the touch has been fully handled: many actions take the button itself away.
	b.pressed.connect(action, CONNECT_DEFERRED)
	return b


## A button holding any content; the content does not take touches.
static func card_button(content: Control, action: Callable, min_size: Vector2, kind: String = "") -> Button:
	var b := button("", action, kind)
	b.custom_minimum_size = min_size.max(Vector2(TAP, TAP))
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 12; content.offset_right = -12
	content.offset_top = 8; content.offset_bottom = -8
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(content)
	return b


## An icon, with an optional small label under it.
static func icon_button(icon: String, action: Callable, text: String = "", kind: String = "", min_size: Vector2 = Vector2(TAP, TAP)) -> Button:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	var tint := ON_ACCENT if kind == "Primary" else (ACCENT if kind == "Chosen" else TEXT)
	var i := Icon.new(icon, 46.0 if text == "" else 44.0, tint)
	i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(i)
	var b := card_button(col, action, min_size, kind)
	if text != "":
		var l := label(text, SMALL, tint)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
		b.set_meta("label", l)
	b.set_meta("icon", i)
	return b


## Greys out an icon button and stops it reacting.
static func enable(b: Button, on: bool) -> void:
	if b.disabled == on:
		b.disabled = not on
		var tint := FAINT if not on else (ON_ACCENT if b.theme_type_variation == "Primary" else TEXT)
		b.get_meta("icon").color = tint
		b.get_meta("label").add_theme_color_override("font_color", tint)


## Item picture followed by a number or short text.
static func chip(item: String, text: String, color: Color = TEXT, px: float = 32.0) -> HBoxContainer:
	var h := row(5)
	var i := ItemIcon.new(item, px)
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(i)
	h.add_child(label(text, 26, color))
	return h


static func row(gap: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", gap)
	return h


static func column(gap: int = 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", gap)
	return v


static func flow() -> HFlowContainer:
	var f := HFlowContainer.new()
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return f


static func panel(color: Color, radius: int = 18, pad: int = 14) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(color, radius, pad))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


## A list that scrolls by dragging. `across` = true for a strip that scrolls sideways.
static func scroller(content: Control, across: bool = false) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.scroll_deadzone = 14
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if across else ScrollContainer.SCROLL_MODE_DISABLED
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if across else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not across:
		s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(content)
	return s


## "1 piece", "3 pieces".
static func count(n: int, one: String) -> String:
	return "%d %s%s" % [n, one, "" if n == 1 else "s"]


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


## Refills `holder` through build() only when `signature` differs from last time, so open panels can
## be refreshed often without rebuilding what is unchanged (or being pressed).
static func sync(holder: Control, signature: Variant, build: Callable) -> bool:
	var key := str(signature)
	if holder.has_meta("sig") and holder.get_meta("sig") == key:
		return false
	holder.set_meta("sig", key)
	clear(holder)
	build.call()
	return true
