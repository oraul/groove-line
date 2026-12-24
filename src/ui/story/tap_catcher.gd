extends Control
## Notices a tap on a discovery. It lies just above the HUD's gesture pad, is only there for a finger that
## lands on a known site, and passes everything on to the pad, so drags, pinches and taps on people and
## buildings work as anywhere else.

const TAP_PX := 16.0
const TAP_MS := 400

var hud: Control
var pad: Control
var _from := Vector2.ZERO
var _at_ms: int = 0
var _index: int = -1


func _init(h: Control, gestures: Control) -> void:
	hud = h
	pad = gestures
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _has_point(point: Vector2) -> bool:
	return hud.sheet == null and hud.tool == null and not _site_under(point).is_empty()


## The known site under a screen position; its picture reaches up over the cells behind it.
func _site_under(pos: Vector2) -> Dictionary:
	var finds := Sim.sys("finds")
	if finds == null:
		return {}
	for down in [0.0, 60.0]:
		var s: Dictionary = finds.site_at(Vector2i(hud.cell_under(pos + Vector2(0, down) * hud.view.zoom).round()))
		if not s.is_empty():
			return s
	return {}


func _gui_input(event: InputEvent) -> void:
	pad._gui_input(event)
	accept_event()
	if not event is InputEventScreenTouch:
		return
	if event.pressed:
		_from = event.position
		_at_ms = Time.get_ticks_msec()
		_index = event.index if pad._fingers.size() <= 1 else -1
	elif event.index == _index:
		_index = -1
		# Someone or something standing here was picked instead.
		if event.canceled or pad._was_pinch or event.position.distance_to(_from) >= TAP_PX or Time.get_ticks_msec() - _at_ms >= TAP_MS or hud.card.visible:
			return
		var s := _site_under(_from)
		if not s.is_empty():
			get_parent().get_meta("story").open_site(s["id"])
