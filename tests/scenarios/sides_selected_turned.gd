extends "res://tests/scenarios/sides_selected.gd"
## A refinery, with a pipe and a belt on each side, turned once and seen from another side.


func _init() -> void:
	what = "refinery"
	recipe = "plastic"
	turn = 1
	facing = 1
