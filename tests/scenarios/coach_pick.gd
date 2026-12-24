extends "res://tests/scenarios/coach_common.gd"
## The Build panel with the piece to choose framed.


func setup(main: Node) -> void:
	reach("0.1")
	await frames(main)
	Sim.sys("coach").current()
	Sim.sys("coach").show_me()
