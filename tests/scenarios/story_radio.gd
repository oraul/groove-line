extends "res://tests/scenarios/story_common.gd"
## The radio answers a shipment, with a request from orbit still open and a site just spotted.


func setup(main: Node) -> void:
	await frames(main)
	var events := Sim.sys("events")
	events.open_request("bell", 6, 600.0, [["drop", {"copper_plate": 40}]])
	World.reveal(nth("lander")["cell"], 5.0)
	Sim.sys("progress").shipment_sent.emit(int(main.args.get("n", "0")))
	await frames(main, 20)
	if main.args.has("request"):
		main.hud.get_meta("story").open_request()
