extends "res://tests/scenarios/coach_common.gd"
## The Goals panel open under the folded card.


func setup(main: Node) -> void:
	await frames(main)
	Sim.sys("coach").current()
	Sim.sys("coach").show_me()
