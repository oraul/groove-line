extends "res://tests/scenarios/songbook_common.gd"
## The list of tunes and songs. --songs=N of the player, --locked, --ask=name or --ask=delete for the first of them, --menu for
## the menu with its button.


func setup(main: Node) -> void:
	village_with_songs(main)
	Sim.sys("progress").section = 3
	for i in int(main.args.get("songs", "2")):
		song(["Smelter Ramble", "Lamp Oil", "Wide Conveyor Parade", "Dust"][i % 4])
	if main.args.has("menu"):
		main.hud.show_menu()
		return
	main.hud.show_songbook()
	var page: Control = main.hud.dialog._panel.get_child(0).get_child(0)
	if main.args.has("ask"):
		page.call("ask_" + main.args["ask"], Sim.sys("band").songs.list[0]["id"])
