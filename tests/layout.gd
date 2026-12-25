extends RefCounted
## Everything that wants the player's attention at once, with each kind of panel open in turn: no two pieces
## of the interface may lie on top of each other.

const Scene := preload("res://tests/scenarios/all_at_once.gd")
const OPEN := ["event", "site", "person", "machine", "tool", "arrival", "journal", "section"]

var fails: int = 0


func run(main: Node) -> bool:
	Sim.sys("fx").forced = true
	for what in OPEN:
		main.args["with"] = what
		# A title needs an elevator.
		main.args["until"] = "first_shipment" if what == "section" else "shelter"
		main.new_game(1)
		await Scene.new().setup(main)
		for i in 60:
			await main.get_tree().process_frame
			Sim.sys("fx")._advance(1.0 / 60.0)
		var parts := _parts(main.hud)
		# The choice between two astronauts takes the room of the guide's card.
		if parts.size() < (4 if what == "arrival" else 5):
			fails += 1
			printerr("  FAIL: with %s open only %s is on the screen" % [what, parts.keys()])
		if what == "section" and not parts.has("the title"):
			fails += 1
			printerr("  FAIL: the section has no title")
		var names := parts.keys()
		for i in names.size():
			for k in range(i + 1, names.size()):
				var both: Rect2 = parts[names[i]].intersection(parts[names[k]])
				if both.size.x > 3.0 and both.size.y > 3.0:
					fails += 1
					printerr("  FAIL: with %s open, %s lies on %s: %s" % [what, names[i], names[k], both])
	Sim.sys("fx").forced = false
	main.args.erase("until")
	main.args.erase("with")
	return fails == 0


## What can be seen: name -> where on the screen.
func _parts(hud: Control) -> Dictionary:
	var out := {}
	var add := func(name: String, c: Variant) -> void:
		if c is Control and c.is_visible_in_tree() and c.modulate.a > 0.05 and c.size.x > 0.0:
			out[name] = c.get_global_rect()
	add.call("the status line", hud._status.get_parent())
	add.call("the pause button", hud._pause)
	add.call("the coach", Sim.sys("coach").card)
	add.call("the weather", Sim.sys("weather")._pill)
	for i in hud.alerts.get_child_count():
		add.call("message %d" % i, hud.alerts.get_child(i))
	add.call("the card", hud.card)
	add.call("the panel", hud.sheet)
	add.call("the tool bar", hud._tool_panel)
	add.call("the corner buttons", hud._corner)
	var story: Control = hud.get_meta("story")
	add.call("the story card", story.card)
	add.call("the radio", story.banner)
	add.call("the journal buttons", story._left)
	var stage: Control = Sim.sys("fx")._stage
	if stage != null and stage.visible and stage._show > 0.05:
		out["the title"] = Rect2(stage._title.global_position, Vector2(stage._title.size.x, 100.0))
	return out
