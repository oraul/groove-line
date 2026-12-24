extends Node
## Brings up the choice of a new astronaut once, as soon as nothing else is open, and keeps a dot on the Crew
## button while somebody waits for an answer.

const Kit := preload("res://src/ui/kit.gd")

var hud: Control
var _offered: int = 0
var _dot: Control


func _init(h: Control) -> void:
	hud = h


## `button` is the Crew button of the bottom bar.
func mark(button: Control) -> void:
	_dot = Control.new()
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_dot.visible = false
	_dot.draw.connect(func() -> void:
		_dot.draw_circle(Vector2(30, 20), 14.0, Kit.PANEL, true, -1.0, true)
		_dot.draw_circle(Vector2(30, 20), 10.0, Kit.ACCENT, true, -1.0, true))
	button.add_child(_dot)


## A card of the story layer or a show has the screen; the choice comes up after it.
func _something_on() -> bool:
	var story: Variant = hud.get_meta("story") if hud.has_meta("story") else null
	var fx := Sim.sys("fx")
	return (story != null and story.page != "") or (fx != null and fx.has_method("busy") and fx.busy())


func _process(_delta: float) -> void:
	var crew := Sim.sys("crew")
	var list: Variant = crew.get("candidates") if crew != null else null
	var waiting: bool = list is Array and not list.is_empty()
	_dot.visible = waiting
	if not waiting:
		return
	var id: int = list[0].get_instance_id()
	if id != _offered and hud.sheet == null and hud.tool == null and not hud.card.visible and not hud.dialog.visible and not _something_on():
		_offered = id
		hud.open_sheet("arrival")
	elif hud.sheet_name == "arrival":
		_offered = id
