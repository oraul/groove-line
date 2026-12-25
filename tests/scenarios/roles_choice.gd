extends "res://tests/scenarios/roles_common.gd"
## Two candidates with a suggested role each.


func setup(main: Node) -> void:
	offer(roles(main))
