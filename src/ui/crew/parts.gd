extends RefCounted
## Small pieces shared by the crew panels: gauges, trait tags and skill meters.

const Kit := preload("res://src/ui/kit.gd")
const Traits := preload("res://src/data/traits.gd")

const STRENGTH := Color("2f6340")
const WEAKNESS := Color("85402f")
const HEALTH := Color("ef8d9c")
const MOOD := Color("c9a3f0")
const SKILL_NAMES := {"building": "Building", "hauling": "Hauling", "scouting": "Scouting", "medicine": "Medicine"}


## A coloured tag with a trait's name.
static func tag(id: String, chosen: bool = false) -> PanelContainer:
	var t: Dictionary = Traits.ALL[id]
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look := Kit.box(STRENGTH if t["good"] else WEAKNESS, 14, 7)
	look.content_margin_left = 14
	look.content_margin_right = 14
	if chosen:
		look.set_border_width_all(3)
		look.border_color = Kit.TEXT
	p.add_theme_stylebox_override("panel", look)
	p.add_child(Kit.label(t["name"], 25))
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return p


## The same tag inside an area large enough for a finger.
static func tag_button(id: String, chosen: bool, action: Callable) -> Button:
	var b := Kit.button("", action, "Bare")
	var wide := ThemeDB.fallback_font.get_string_size(Traits.ALL[id]["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + 28.0
	b.custom_minimum_size = Vector2(maxf(Kit.TAP, ceilf(wide)), Kit.TAP)
	for s in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	var mid := CenterContainer.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mid.add_child(tag(id, chosen))
	b.add_child(mid)
	return b


## The four skills, `columns` side by side. Returns the meters by skill id, to be kept up to date.
static func skill_grid(holder: GridContainer) -> Dictionary:
	var out := {}
	for s in SKILL_NAMES:
		out[s] = Gauge.new("", SKILL_NAMES[s], Kit.ACCENT, 122.0)
		out[s].numbered = true
		holder.add_child(out[s])
	return out


static func grid(columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 20)
	g.add_theme_constant_override("v_separation", 6)
	return g


## A named level bar: an icon if there is one, a word, the bar and, for skills, the level.
class Gauge extends Control:
	var icon: String
	var word: String
	var color: Color
	var word_wide: float
	## Shows the whole number out of ten; otherwise a low value turns red.
	var numbered: bool = false
	var value: float = 0.0:
		set(v):
			if absf(v - value) > 0.004:
				value = v
				queue_redraw()

	func _init(icon_name: String, text: String, tint: Color, wide: float = 90.0) -> void:
		icon = icon_name
		word = text
		color = tint
		word_wide = wide
		custom_minimum_size = Vector2(150, 32)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var x := 0.0
		if icon != "":
			Kit.Icon.paint(self, icon, Vector2(15, size.y * 0.5), 28, color)
			x = 38.0
		var font := get_theme_default_font()
		var base := size.y * 0.5 + 9.0
		draw_string(font, Vector2(x, base), word, HORIZONTAL_ALIGNMENT_LEFT, word_wide, 24, Kit.DIM)
		x += word_wide
		var end := size.x
		if numbered:
			end -= 34.0
			draw_string(font, Vector2(end + 4.0, base), str(int(value * 10.0 + 0.001)), HORIZONTAL_ALIGNMENT_RIGHT, 30.0, 24, Kit.TEXT)
		var r := Rect2(x, size.y * 0.5 - 7.0, maxf(end - x, 20.0), 14.0)
		draw_style_box(Kit.box(Color(0, 0, 0, 0.45), 7, 0), r)
		var v := clampf(value, 0.0, 1.0)
		if v > 0.01:
			r.size.x = maxf(14.0, r.size.x * v)
			draw_style_box(Kit.box(Kit.BAD if v < 0.25 and not numbered else color, 7, 0), r)


## A small arrow: up in green for what helps, down in red for what does not.
class Arrow extends Control:
	var up: bool

	func _init(is_up: bool) -> void:
		up = is_up
		custom_minimum_size = Vector2(24, 24)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var y := -7.0 if up else 7.0
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, y), c + Vector2(9, -y), c + Vector2(-9, -y)]), Kit.GOOD if up else Kit.BAD)
