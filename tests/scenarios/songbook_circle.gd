extends "res://tests/scenarios/songbook_common.gd"
## The card of the music circle with the button to the songbook. --playing: the band plays a song of the player.


func setup(main: Node) -> void:
	var b := village_with_songs(main)
	song("Smelter Ramble")
	if main.args.has("playing"):
		play(b)
	main.hud.select_building(b)
