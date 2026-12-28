extends "res://tests/scenarios/songbook_common.gd"
## The workshop of a song. --line=melody, bass or drum, --locked, --long with --half=1 for its second half, --play, --empty,
## --tap=SCALE taps a scale.


func setup(main: Node) -> void:
	village_with_songs(main)
	var s := song("Smelter Ramble", main.args.has("long"))
	if main.args.has("empty"):
		s["lines"]["melody"].clear()
	main.hud.show_songbook(s["id"])
	var shop: Control = main.hud.dialog._panel.get_child(0).get_child(0).workshop
	shop.show_line(main.args.get("line", "melody"))
	if main.args.has("tap"):
		shop.choose_scale(main.args["tap"])
	if main.args.has("play"):
		shop.toggle_play()
	await main.get_tree().create_timer(0.3).timeout
	shop.show_half(int(main.args.get("half", "0")))
