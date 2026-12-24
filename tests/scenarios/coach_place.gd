extends "res://tests/scenarios/coach_common.gd"
## The dig site in hand with its place on the ore marked.


func setup(main: Node) -> void:
	reach("0.1")
	await frames(main)
	Sim.sys("coach").current()
	main.hud.start_tool("dig_site")
