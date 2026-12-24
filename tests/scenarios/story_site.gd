extends "res://tests/scenarios/story_common.gd"
## One kind of site on the map. --type=NAME, --nth=N, --show=card opens its card, --show=result visits it first.


func setup(main: Node) -> void:
	var s := nth(main.args.get("type", "lander"), int(main.args.get("nth", "0")))
	var show: String = main.args.get("show", "")
	parts()
	look_at(main, s, float(main.args.get("zoom", "0.8")))
	main.view.rot = int(main.args.get("turn", "0"))
	await frames(main)
	if show == "result":
		visit(s)
	elif show == "card":
		main.hud.get_meta("story").go_to_site(s["id"])
	elif show == "tap":
		main.hud.view.set_focus(Vector2(s["cell"]))
		await frames(main)
