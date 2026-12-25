extends "res://src/ui/tool.gd"
## Placing more of a building that stands already: like picking it in Build, but every piece starts with the
## direction, the recipe and the filter of the first one.

var _recipe: String = ""
var _filter: Array = []


func start_copy(b: Building, at: Vector2) -> void:
	_recipe = b.recipe
	_filter = b.data.get("filter", []).duplicate()
	start_place(b.def_id, at)
	facing = b.facing
	level = b.level
	move_to(at)
	if mode == "piece" and not ok:
		_settle()


func confirm() -> int:
	var before := placed.size()
	var n := super()
	if placed.size() > before:
		for b: Building in placed[-1]:
			_give_settings(b)
	return n


func _give_settings(b: Building) -> void:
	var machines := Sim.sys("machines")
	if _recipe != "" and machines != null:
		machines.set_recipe(b, _recipe)
	if not _filter.is_empty():
		World.set_filter(b, _filter)


func status() -> Array:
	if mode == "piece" and _just_placed:
		return ["Placed, set up like the first one. Drag to the next spot.", "ok"]
	return super()
