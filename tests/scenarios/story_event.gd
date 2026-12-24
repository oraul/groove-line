extends "res://tests/scenarios/story_common.gd"
## An event card. --id=NAME picks the event, --fold=1 puts it aside.


func setup(main: Node) -> void:
	await frames(main)
	if main.args.has("parts"):
		parts()
	World.say("good", "Milestone reached: Stockroom.")
	Sim.sys("events").trigger(main.args.get("id", "m_birthday"))
	await frames(main, 30)
	if main.args.has("fold"):
		main.hud.get_meta("story").close()
