extends VBoxContainer
## The pills under the status line: up to three recent messages, newest first. Tapping one moves the
## camera to where it happened.

const Kit := preload("res://src/ui/kit.gd")
const SHOWN := 3
const LIFE := 8.0
const LOOK := {
	"crew": ["crew", Color("ff8371")], "stock": ["stock", Color("f2a63c")], "line": ["line", Color("7cc0f0")],
	"power": ["bolt", Color("ffd75e")], "info": ["info", Color("cfc8c4")], "good": ["good", Color("86d684")],
}

var hud: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)


func push(kind: String, text: String, cell: Vector2i = Vector2i(-1, -1)) -> void:
	for c in get_children():
		if c.get_meta("text") == text:
			c.queue_free()
			remove_child(c)
	var look: Array = LOOK.get(kind, LOOK["info"])
	var line := Kit.row(12)
	line.add_child(Kit.Icon.new(look[0], 40.0, look[1]))
	var font := get_theme_default_font()
	var limit := 540.0
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.BODY).x + 4.0
	var l := Kit.label(text, Kit.BODY, Kit.TEXT, wide > limit)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(l)
	var tall := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, limit, Kit.BODY).y
	var pill := Kit.card_button(line, _tapped.bind(cell), Vector2(minf(wide, limit) + 40 + 12 + 40, tall + 24))
	line.offset_left = 18
	line.offset_top = 2; line.offset_bottom = -2
	l.add_theme_constant_override("line_spacing", -6)
	for s in ["normal", "hover", "pressed", "disabled"]:
		var b := Kit.box(Kit.PANEL, 26, 10)
		b.border_width_left = 6
		b.border_color = look[1]
		pill.add_theme_stylebox_override(s, b)
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pill.disabled = cell.x < 0
	# A message with nowhere to go should not block the map under it.
	if cell.x < 0:
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.set_meta("text", text)
	pill.set_meta("left", LIFE)
	add_child(pill)
	move_child(pill, 0)
	while get_child_count() > SHOWN:
		var last := get_child(get_child_count() - 1)
		remove_child(last)
		last.queue_free()
	set_process(true)


func clear() -> void:
	Kit.clear(self)


func _tapped(cell: Vector2i) -> void:
	hud.go_to(Vector2(cell))


func _process(delta: float) -> void:
	if get_child_count() == 0:
		set_process(false)
		return
	# With a panel open only the newest shows, so that some of the map does too. The others wait.
	var over: Control = hud.open_panel()
	for c in get_children():
		var first := c == get_child(0)
		if over != null and not first:
			_show(c, 0.0)
			continue
		var left: float = c.get_meta("left") - delta
		c.set_meta("left", left)
		# One that reaches under an open sheet or card would shine through its heading.
		var under: bool = over != null and c.global_position.y + c.size.y > over.global_position.y
		_show(c, 0.0 if under else clampf(left, 0.0, 1.0))
		if left <= 0.0:
			remove_child(c)
			c.queue_free()


## One that cannot be seen does not take taps either.
static func _show(pill: Button, alpha: float) -> void:
	pill.modulate.a = alpha
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE if alpha <= 0.0 or pill.disabled else Control.MOUSE_FILTER_PASS
