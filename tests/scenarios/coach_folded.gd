extends "res://tests/scenarios/coach_common.gd"
## The card folded to one line, with messages below it.


func setup(main: Node) -> void:
	reach("0.1")
	Sim.sys("coach").fold(true)
	await frames(main)
	World.say("info", "A message below the card.")
