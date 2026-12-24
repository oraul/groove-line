extends "res://tests/scenarios/sides_common.gd"
## A selected machine: large arrows with the items beside them, and the row on its card.

var what := "manufacturer"
var recipe := "motor"
var turn := 0
var facing := 0


func setup(main: Node) -> void:
	plain(main, 0.9, turn)
	var b := put(what, 0, 0, facing)
	if recipe != "":
		b.recipe = recipe
	put("smelter", -4, -3)
	main.hud.select_building(b)
