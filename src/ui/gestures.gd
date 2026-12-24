extends Control
## Turns touches on the map into taps, drags and pinches. It lies under every other control, so a
## finger that lands on a button or panel belongs to that control and never arrives here.
##
## The HUD is told through: tap(pos), drag(pos, moved, finished), pinch(old_centre, new_centre, ratio),
## and touch_began().

const TAP_PX := 16.0
const TAP_MS := 400

var hud: Control
var _fingers: Dictionary = {}      # touch index -> last position
var _start := Vector2.ZERO
var _start_ms: int = 0
var _dragging: bool = false
## A second finger was used; the finger left behind must not become a tap or move the outline.
var _was_pinch: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release_all()


func release_all() -> void:
	if _dragging:
		hud.drag(_fingers.values()[0] if not _fingers.is_empty() else _start, Vector2.ZERO, true)
	_fingers.clear()
	_dragging = false
	_was_pinch = false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index, event.position, event.canceled)
		accept_event()
	elif event is InputEventScreenDrag:
		_move(event.index, event.position)
		accept_event()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			hud.pinch(event.position, event.position, 1.12)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			hud.pinch(event.position, event.position, 1.0 / 1.12)
	elif event is InputEventMagnifyGesture:
		hud.pinch(event.position, event.position, event.factor)


func _press(index: int, pos: Vector2) -> void:
	if _fingers.is_empty():
		_start = pos
		_start_ms = Time.get_ticks_msec()
		_dragging = false
		_was_pinch = false
	elif not _was_pinch:
		_was_pinch = true
		if _dragging:
			_dragging = false
			hud.drag(_fingers.values()[0], Vector2.ZERO, true)
	_fingers[index] = pos
	hud.touch_began()


func _move(index: int, pos: Vector2) -> void:
	if not _fingers.has(index):
		return
	var old: Vector2 = _fingers[index]
	if _fingers.size() >= 2:
		var ids := _fingers.keys()
		if index != ids[0] and index != ids[1]:
			_fingers[index] = pos
			return
		var a: Vector2 = _fingers[ids[0]]
		var b: Vector2 = _fingers[ids[1]]
		_fingers[index] = pos
		var a2: Vector2 = _fingers[ids[0]]
		var b2: Vector2 = _fingers[ids[1]]
		var ratio := a2.distance_to(b2) / maxf(a.distance_to(b), 1.0)
		hud.pinch((a + b) * 0.5, (a2 + b2) * 0.5, clampf(ratio, 0.5, 2.0))
		return
	if _was_pinch:
		_fingers[index] = pos
		return
	if not _dragging:
		if pos.distance_to(_start) < TAP_PX:
			_fingers[index] = pos
			return
		_dragging = true
		# Count from the first contact so the ground sits exactly under the finger.
		old = _start
	_fingers[index] = pos
	hud.drag(pos, pos - old, false)


func _release(index: int, pos: Vector2, canceled: bool) -> void:
	if not _fingers.has(index):
		return
	_fingers.erase(index)
	if not _fingers.is_empty():
		return
	if _dragging:
		_dragging = false
		hud.drag(pos, Vector2.ZERO, true)
	elif not _was_pinch and not canceled and pos.distance_to(_start) < TAP_PX and Time.get_ticks_msec() - _start_ms < TAP_MS:
		hud.tap(pos)
	_was_pinch = false
