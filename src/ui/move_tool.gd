extends "res://src/ui/tool.gd"
## The tool for one building that stands somewhere else: drag its outline, turn it, confirm. Until then the building
## stays and works where it is.

const Move := preload("res://src/systems/logistics/move.gd")

var moving: Building
var _note: String = ""


func start_move(b: Building) -> void:
	moving = b
	_note = Move.cable_note(b)
	def_id = b.def_id
	def = b.def
	mode = "piece"
	facing = b.facing
	level = b.level
	cell = b.cell
	_centre = b.centre()
	refresh()


func _is_there() -> bool:
	return World.buildings.get(moving.id) == moving


func _unmoved() -> bool:
	return cell == moving.cell and facing == moving.facing and level == moving.level


func refresh() -> void:
	var r := Move.check(moving, cell, facing, level)
	ok = r["ok"]
	reason = r["reason"]


func can_confirm() -> bool:
	return ok and not _unmoved()


func can_change_level() -> bool:
	return def["height"] != "floor" and super()


func price() -> Dictionary:
	return {}


func confirm() -> int:
	refresh()
	if not can_confirm():
		return 0
	_finish(Move.apply(moving, cell, facing, level))
	return 1


## Cancel: the building was never away.
func step_back() -> bool:
	_finish(moving)
	return true


func _finish(b: Building) -> void:
	hud.end_tool()
	if b != null and World.buildings.get(b.id) == b:
		hud.select_building(b)


func status() -> Array:
	if not _is_there():
		return ["This one is gone.", "bad"]
	if _unmoved():
		return ["Drag it to its new place." + _note, "info"]
	return ["It fits here. Confirm to move it." + _note, "ok"] if ok else [reason, "bad"]


func paint(ci: CanvasItem) -> void:
	if _is_there():
		for c in moving.cells():
			_diamond(ci, Vector2(c), moving.level, MARK, 0.3)
		outline(ci, view, Vector2(moving.cell), Vector2(Iso.footprint(moving.size(), moving.facing)), moving.level, MARK)
	super(ci)
