extends RefCounted
## Plays the real game with every system, the real content and the generated map: once from landing to the
## second shipment, and once to the first shipment with a save and load on the way. With --music it builds a music
## circle as well, to see what the evenings cost.

const Game := preload("res://tests/play/game.gd")
const SAVE_AT := "power"
const LAST := "first_shipment"
## Seconds. Something small goes up between the big shipments.
const LONGEST_SILENCE := 900.0
## With --music somebody has an instrument of their own by then.
const OWNED_BY := 3600.0


func run(main: Node) -> bool:
	var g := Game.new(main)
	var done := g.play()
	print("  milestones: ", g.timeline())
	if not done:
		return false
	var band := Sim.sys("band")
	if band != null:
		print("  %d evenings with the band, %d own an instrument" % [band.sessions.number,
			Sim.sys("crew").astronauts.filter(func(a: Object) -> bool: return not a.owns.is_empty()).size()])
		if main.args.has("music") and (g.owners.is_empty() or g.owners.values().min() > OWNED_BY):
			printerr("  FAIL: nobody owned an instrument within the first hour")
			return false
	if g.collapses > 0 or g.deaths > 0:
		printerr("  FAIL: %d astronauts collapsed and %d died in a colony that did everything right" % [g.collapses, g.deaths])
		return false
	var silence := g.longest_silence()
	print("  longest time without music after section 1: %d:%02d" % [int(silence) / 60, int(silence) % 60])
	if silence > LONGEST_SILENCE:
		printerr("  FAIL: too long without music")
		return false
	print("  again, with a save and load on the way")
	main.new_game(1)
	g = Game.new(main)
	g.quiet = true
	if not g.play(Game.STEPS[0], SAVE_AT):
		return false
	var t0 := Time.get_ticks_usec()
	var text := JSON.stringify(World.save_dict())
	var spent := Time.get_ticks_usec() - t0
	var before := g.stock_line()
	main.new_game(2)
	var parsed: Variant = JSON.parse_string(text)
	if not World.load_dict(parsed):
		printerr("  FAIL: the save does not load")
		return false
	main.view.reload()
	g.look_up()
	if g.stock_line() != before:
		printerr("  FAIL: stock after loading: %s, before: %s" % [g.stock_line(), before])
		return false
	print("  saved %d buildings: %.0f KB in %.1f ms" % [World.buildings.size(), text.length() / 1024.0, spent / 1000.0])
	g.quiet = false
	var steps := Game.STEPS
	return g.play(steps[steps.find(SAVE_AT) + 1], LAST)
