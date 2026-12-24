extends PanelContainer
## A radio message: who speaks, then the words typing themselves out. It takes no touches and leaves by itself.

const Kit := preload("res://src/ui/kit.gd")
const StoryIcon := preload("res://src/ui/story/story_icon.gd")
const LETTERS := 34.0
const STAY := 6.0
const FADE := 0.6

var _who: Label
var _text: Label
var _icon: StoryIcon
var _shown: float = 0.0
var _left: float = 0.0
var busy: bool = false


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look := Kit.box(Kit.PANEL, 24, 14)
	look.border_width_left = 6
	look.border_color = Kit.BLUE
	add_theme_stylebox_override("panel", look)
	var col := Kit.column(4)
	add_child(col)
	var head := Kit.row(10)
	col.add_child(head)
	_icon = StoryIcon.new("radio", 32, Kit.BLUE)
	head.add_child(_icon)
	_who = Kit.label("", 24, Kit.BLUE)
	_who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_who.clip_text = true
	head.add_child(_who)
	_text = Kit.label("", 26, Kit.TEXT, true)
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	col.add_child(_text)


func say(who: String, text: String) -> void:
	busy = true
	_who.text = who
	_text.text = text
	_text.visible_characters = 0
	_shown = 0.0
	_left = STAY + text.length() * 0.02


func clear() -> void:
	busy = false
	visible = false


## Counts only while it can be seen.
func run(delta: float) -> void:
	if _shown < _text.text.length():
		_shown += delta * LETTERS
		_text.visible_characters = mini(int(_shown), _text.text.length())
		modulate.a = minf(1.0, _shown / 8.0)
		return
	_text.visible_characters = -1
	_left -= delta
	modulate.a = clampf(_left / FADE, 0.0, 1.0)
	if _left <= 0.0:
		clear()
