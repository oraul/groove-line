extends RefCounted
## Ten minutes of a real colony with every system, saved in the middle of everything at once, read into a
## fresh game, and played on. Also: a colony saved before weather, events and discoveries existed, and
## saves that cannot be read.

const Game := preload("res://tests/play/game.gd")
## Systems that came later; a save without them must still load.
const LATER := ["weather", "events", "finds", "firsts", "fx", "coach", "band"]
## What the crew remembers since then.
const LATER_CREW := ["candidates", "auto_choose", "bubbles", "bonds", "fun", "next_alert"]
const LATER_PERSON := ["traits", "skills", "health", "conditions", "mood", "ate", "ate_ago", "slept", "toil", "cold", "care", "care_left",
	"look", "life", "born", "trim", "arrived", "died", "cause", "farewell", "story", "proud", "builds", "lands", "home", "mourns", "mourns_left",
	"owns", "music", "sessions"]

var fails: int = 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("  FAIL: ", what)


func run(main: Node) -> bool:
	var weather: Object = Sim.sys("weather")
	var events: Object = Sim.sys("events")
	var finds: Object = Sim.sys("finds")
	var fx: Object = Sim.sys("fx")
	var crew: Object = Sim.sys("crew")
	var coach: Object = Sim.sys("coach")
	fx.forced = true
	var g := Game.new(main)
	g.quiet = true
	if not g.play(Game.STEPS[0], "workbench"):
		return false
	Sim.step(maxi(0, int((600.0 - Sim.time) * 10.0)))

	# Everything at once.
	Sim.running = false
	World.place("elevator", World.start_cell + Vector2i(8, 8), 0, 0, true)
	Sim.step(10)
	weather.force_storm(5.0, 60.0)
	events.trigger("m_tune")
	events.open_request("iron_plate", 6, 300.0, [])
	finds.add_mood("A view to remember.", 0.1, 2.0)
	var target: Dictionary = {}
	for s in finds.sites:
		if target.is_empty() or Vector2(s["cell"] - World.start_cell).length() < Vector2(target["cell"] - World.start_cell).length():
			target = s
	World.reveal(target["cell"], 5.0)
	Sim.step(5)
	check(target["state"] == "spotted", "a discovery in sight")
	var walker: Object = crew.astronauts[0]
	walker.water = 1.0
	check(finds.investigate(target["id"], walker), "and somebody on the way")
	crew.candidates = crew.recruits.pair()
	Sim.step(5)
	weather.force_meteor(3)
	fx.ceremony.start(0, Sim.sys("progress").elevator())
	Sim.step(5)
	check(not events.current.is_empty() and weather.falling.size() == 1 and not finds.walks.is_empty() and fx.ceremony.active(),
			"the middle of everything: %s, %d meteors, %d on the way, show %s" % [events.current, weather.falling.size(), finds.walks.size(), fx.ceremony.active()])

	var text := JSON.stringify(World.save_dict())
	var was := _states()
	var plan := str(weather.schedule(Sim.time + 3.0 * Sim.DAY))
	var journal := _journal(finds)
	var at := Sim.time
	main.new_game(2)
	Sim.step(20)
	check(World.load_dict(JSON.parse_string(text)), "it loads")
	main.view.reload()
	var now := _states()
	for id in was:
		check(now.get(id) == was[id], "%s is as it was:\n    %s\n    %s" % ([id] + _difference(was[id], str(now.get(id)))))
	check(is_equal_approx(Sim.time, at) and str(weather.schedule(at + 3.0 * Sim.DAY)) == plan, "the same weather ahead")
	check(_journal(finds) == journal, "the same journal")
	check(not fx.busy() and not fx.ceremony.active(), "no show is left over")
	check(not events.card().is_empty() and events.can_send_request() == (World.stock("iron_plate") >= 6), "the question still waits")
	check(events.choose(0), "and can be answered")
	var craters: int = World.deposits.size()
	var logged: int = events.lines.size()
	Sim.step(900)
	check(weather.falling.is_empty() and World.deposits.size() > craters, "the meteor still comes down")
	check(events.lines.size() > logged, "and the log goes on")
	check(crew.astronauts.all(func(a: Object) -> bool: return a.alive), "everyone lives")
	check(not coach.current().is_empty(), "the coach has a next step")

	_older(main, text)
	_unreadable(main, text)
	fx.forced = false
	return fails == 0


func _journal(finds: Object) -> String:
	return str(finds.journal().map(func(s: Dictionary) -> Array: return [s["id"], s["state"], s["title"], s["line"], s["text"]]))


func _states() -> Dictionary:
	var out := {}
	for s in Sim.systems:
		if s["obj"].has_method("save_state"):
			# Through JSON once, so that 1 and 1.0 are the same.
			out[s["name"]] = JSON.stringify(JSON.parse_string(JSON.stringify(s["obj"].save_state())))
	return out


## The parts around the first difference.
func _difference(a: String, b: String) -> Array:
	var i := 0
	while i < mini(a.length(), b.length()) and a[i] == b[i]:
		i += 1
	return [a.substr(maxi(0, i - 60), 140), b.substr(maxi(0, i - 60), 140)]


func _older(main: Node, text: String) -> void:
	var old: Dictionary = JSON.parse_string(text)
	for id in LATER:
		old["systems"].erase(id)
	for k in LATER_CREW:
		old["systems"]["crew"].erase(k)
	for e in old["systems"]["crew"]["astronauts"]:
		for k in LATER_PERSON:
			e.erase(k)
	main.new_game(3)
	check(World.load_dict(old), "an older colony loads")
	main.view.reload()
	var crew: Object = Sim.sys("crew")
	var finds: Object = Sim.sys("finds")
	check(Sim.sys("events").current.is_empty() and Sim.sys("weather").falling.is_empty(), "with nothing left from before")
	check(finds.sites.size() >= 5, "and gets things to discover: %d" % finds.sites.size())
	for a in crew.astronauts:
		check(not a.traits.is_empty() and not a.life.is_empty(), "%s gets traits and a life" % a.name)
	Sim.step(600)
	check(crew.astronauts.all(func(a: Object) -> bool: return a.alive), "and lives on")


func _unreadable(main: Node, text: String) -> void:
	main.new_game(4)
	var mark := World.seed_value
	for v in [1, 3]:
		var d: Dictionary = JSON.parse_string(text)
		d["v"] = v
		check(not World.load_dict(d) and World.seed_value == mark, "version %d is refused and nothing is touched" % v)
	check(not World.load_dict({}) and World.seed_value == mark, "so is an empty one")
