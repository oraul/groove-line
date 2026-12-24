extends RefCounted
## Day and night, storms, cold, meteors, and that all of it survives saving.

const Calendar := preload("res://src/systems/weather/calendar.gd")
const Meteors := preload("res://src/systems/weather/meteors.gd")
const DAY := Sim.DAY

var fails: int = 0
var weather: Node
var said: Array = []


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func near(a: float, b: float) -> bool:
	return absf(a - b) < 0.001


func run(main: Node) -> bool:
	weather = Sim.sys("weather")
	if weather == null:
		printerr("  FAIL: weather is not loaded")
		return false
	Sim.running = false
	World.alert.connect(func(_kind: String, text: String, _cell: Vector2i) -> void: said.append(text))
	_day()
	_calendar()
	_storm(main)
	_cold()
	_meteor_rules()
	_shower(main)
	_saving(main)
	await _screen(main)
	return fails == 0


## Jumps to a time without the events in between.
func _at(time: float) -> void:
	Sim.time = time
	weather._last = -1.0


func _heard(part: String) -> int:
	return said.filter(func(t: String) -> bool: return t.contains(part)).size()


func _day() -> void:
	var nights := 0
	var last: float = weather.Light.daylight(0.0)
	var last_light: Color = weather.Light.colour(0.0)
	var jump := 0.0
	var light_jump := 0.0
	for i in 1000:
		_at(5.0 * DAY + DAY * (i + 1) / 1000.0)
		nights += int(weather.is_night())
		var d: float = weather.daylight()
		var c: Color = weather.Light.colour(weather.Light.part_of_day(Sim.time))
		jump = maxf(jump, absf(d - last))
		light_jump = maxf(light_jump, maxf(absf(c.r - last_light.r), absf(c.b - last_light.b)))
		last = d
		last_light = c
		if weather.is_night():
			check(weather.solar_factor() == 0.0, "no sun at night")
	check(absi(nights - 300) < 5, "night is about 300 parts of the day in 1000, not %d" % nights)
	check(jump < 0.03 and light_jump < 0.03, "the light changes smoothly (%.3f, %.3f)" % [jump, light_jump])
	_at(0.3 * DAY)
	check(near(weather.daylight(), 1.0) and weather.ambient().is_equal_approx(Color.WHITE) and not weather.is_night(), "full light at noon")
	check(weather.time_text() == "Midday", "noon has its name")
	_at(0.85 * DAY)
	check(near(weather.daylight(), 0.0) and weather.is_night() and weather.time_text() == "Night", "dark at night")
	var lum: float = weather.ambient().get_luminance()
	check(lum > 0.35 and lum < 0.6, "night stays readable (%.2f)" % lum)
	check(weather.ambient().b > weather.ambient().r * 1.5, "night is blue")
	_at(0.655 * DAY)
	check(weather.ambient().r > weather.ambient().b * 1.3, "dusk is warm")
	_at(0.0)
	check(weather.daylight() > 0.3 and not weather.is_night(), "a new colony starts at dawn")


func _calendar() -> void:
	for s in [1, 2, 3, 77, 12345]:
		var a := Calendar.new(s)
		var b := Calendar.new(s)
		a.plan_to(60.0 * DAY)
		# Worked out bit by bit it is the same.
		for d in 61:
			b.plan_to(d * DAY)
		check(str(a.storms) == str(b.storms) and str(a.showers) == str(b.showers), "seed %d: always the same weather" % s)
		check(a.storms[0]["start"] >= 2.0 * DAY, "seed %d: no storm before day 3" % s)
		check(a.showers[0]["start"] >= 4.0 * DAY, "seed %d: no meteors before day 5" % s)
		for i in a.storms.size():
			var st: Dictionary = a.storms[i]
			var length: float = st["end"] - st["start"]
			check(length >= 60.0 and length <= 90.0, "seed %d: a storm lasts 60 to 90 seconds" % s)
			for t in st["flashes"]:
				check(t > st["start"] and t < st["end"], "seed %d: lightning strikes inside the storm" % s)
			if i > 0:
				var gap: float = (st["start"] - a.storms[i - 1]["start"]) / DAY
				check(gap >= 2.99 and gap <= 6.01, "seed %d: storms are 3 to 6 days apart, not %.1f" % [s, gap])
		for i in a.showers.size():
			var sh: Dictionary = a.showers[i]
			check(weather.Light.is_night(weather.Light.part_of_day(sh["start"])) and weather.Light.is_night(weather.Light.part_of_day(sh["end"])), "seed %d: meteors fall at night" % s)
			check(sh["impacts"].size() >= 2 and sh["impacts"].size() <= 5 and sh["impacts"][-1] < sh["end"], "seed %d: two to five impacts" % s)
			for st in a.storms:
				check(st["end"] < sh["start"] or st["start"] > sh["end"], "seed %d: no meteors in a storm" % s)
			if i > 0:
				var gap: float = (sh["start"] - a.showers[i - 1]["start"]) / DAY
				check(gap > 5.5 and gap < 11.5, "seed %d: showers are 6 to 10 days apart, not %.1f" % [s, gap])
	var one := Calendar.new(1)
	var two := Calendar.new(2)
	one.plan_to(DAY)
	two.plan_to(DAY)
	check(one.storms[0]["start"] != two.storms[0]["start"], "another seed, another sky")
	check(Calendar.way_name(Vector2(0, -5)) == "north" and Calendar.way_name(Vector2(4, 0)) == "east" and Calendar.way_name(Vector2(7, -6)) == "north-east", "directions")


func _storm(main: Node) -> void:
	main.new_game(1)
	var s: Dictionary = weather.schedule(0.0)["storms"][0]
	var signals: Array = []
	var on_start := func(_d: Vector2i) -> void: signals.append("start")
	var on_end := func() -> void: signals.append("end")
	var on_flash := func() -> void: signals.append("flash")
	weather.storm_started.connect(on_start)
	weather.storm_ended.connect(on_end)
	weather.lightning.connect(on_flash)
	_at(s["start"] - Calendar.WARNING - 1.0)
	said.clear()
	Sim.step(5)
	check(weather.weather_text() == "Clear" and weather.walk_factor() == 1.0, "calm before the warning")
	Sim.step(10)
	check(_heard("A dust storm is coming from the ") == 1, "a storm is announced")
	check(weather.weather_text() == "Dusty" and weather.sight_factor() == 1.0, "dust before the storm")
	_at(s["start"] - 0.5)
	Sim.step(int((s["end"] - s["start"]) * 5.0))
	check(weather.weather_text() == "Storm" and weather.is_storm(), "the storm is here")
	check(near(weather.walk_factor(), 0.75) and near(weather.sight_factor(), 0.6), "a storm slows and blinds")
	check(near(weather.solar_factor(), 0.0 if weather.is_night() else 0.3), "a storm dims the sun")
	check(near(weather.storm_strength(), 1.0), "full strength in the middle")
	Sim.step(int((s["end"] - s["start"]) * 5.0) + 10)
	check(not weather.is_storm() and near(weather.walk_factor(), 1.0) and near(weather.sight_factor(), 1.0), "back to normal")
	check(_heard("The storm has passed.") == 1, "the end is announced")
	check(signals.count("start") == 1 and signals.count("end") == 1 and signals.count("flash") == s["flashes"].size(), "signals: %s" % str(signals))
	Sim.step(int(weather.SETTLE * 10.0))
	check(weather.weather_text() == "Clear", "the dust settles")
	weather.storm_started.disconnect(on_start)
	weather.storm_ended.disconnect(on_end)
	weather.lightning.disconnect(on_flash)


func _cold() -> void:
	var flats := Vector2i(10, 10)
	var plains := World.start_cell
	World.biome[World.idx(flats)] = 3
	_at(0.3 * DAY)
	var day: float = weather.cold_at(flats)
	_at(0.85 * DAY)
	var night: float = weather.cold_at(flats)
	weather.force_storm(-30.0)
	var storm: float = weather.cold_at(flats)
	check(day < night and night < storm and day >= 0.0 and storm <= 1.0, "colder at night, coldest in a storm (%.2f %.2f %.2f)" % [day, night, storm])
	check(weather.cold_at(plains) == 0.0 and weather.cold_at(Vector2i(-5, 900)) == 0.0, "only the frost flats are cold")


func _meteor_rules() -> void:
	for s in [1, 7]:
		Sim.main.new_game(s)
		# A colony that is spread out, so many spots are taken.
		Defs.add_building("t_block", {"name": "Block", "class": "deco", "size": Vector2i(2, 2)})
		World.reveal(World.start_cell, 50)
		for i in 40:
			var d := Vector2.from_angle(i * 2.4) * (14.0 + i * 0.7)
			World.place("t_block", World.start_cell + Vector2i(d), 0, 0, true)
		var landed := 0
		for k in 25:
			var plan: Dictionary = Meteors.pick(1000 + k)
			check(str(plan) == str(Meteors.pick(1000 + k)), "the same key gives the same target")
			if plan.is_empty():
				continue
			landed += 1
			var c: Vector2i = plan["cell"]
			_check_far(plan)
			check(World.terrain_at(c) <= World.T.ROUGH, "it hits open ground")
			for cell in plan["cells"]:
				check(not World.deposits.has(cell) and World.object_at(cell) == null and World.terrain_at(cell) <= World.T.ROUGH, "the deposit has room")
				check(World.biome_at(cell) == World.biome_at(c), "one biome")
			check(Defs.biomes[World.biome_at(c)]["resources"].has(plan["item"]) and not World.is_fluid(plan["item"]), "%s belongs to the biome" % plan["item"])
			Meteors.land(plan)
			check(World.terrain_at(c) == World.T.PIT and World.walk(c) == World.Walk.BLOCKED, "it leaves a pit")
			var dec: Dictionary = World.decor.get(c, {})
			check(dec.has("sprite") and dec.has("facing") and dec.has("tint") and Art.has(dec.get("sprite", "")), "the crater has a picture")
			for cell in plan["cells"]:
				var dep: Dictionary = World.deposits.get(cell, {})
				check(dep.get("item", "") == plan["item"] and dep.get("found") == World.is_seen(c) and dep.get("quality_known") == false
					and int(dep.get("quality", -1)) in [0, 1, 2], "a proper deposit")
		check(landed > 5, "seed %d: there is room for meteors (%d of 25)" % [s, landed])
	# Somebody walks up to the spot while it falls.
	Sim.main.new_game(1)
	var cell: Vector2i = weather.force_meteor(5)
	check(cell.x >= 0 and weather.falling.size() == 1, "a meteor is on its way")
	Sim.sys("crew").astronauts[0].put_at(cell.y * World.W + cell.x)
	Sim.step(20)
	check(weather.falling.is_empty() and World.terrain_at(cell) != World.T.PIT, "it burns up rather than hit an astronaut")


func _check_far(plan: Dictionary) -> void:
	for cell in [plan["cell"]] + plan["cells"]:
		for id in World.buildings:
			for b in World.buildings[id].cells():
				if Vector2(b - cell).length() <= 6.0:
					check(false, "a meteor hit %s close to a building" % cell)
					return
		for a in Sim.sys("crew").astronauts:
			if a.pos.distance_to(Vector2(cell)) <= 6.0:
				check(false, "a meteor hit %s close to an astronaut" % cell)


## A whole shower from the calendar, twice: the same craters both times.
func _shower(main: Node) -> void:
	var before: Array = []
	for round in 2:
		main.new_game(3)
		var plan: Dictionary = weather.schedule(8.0 * DAY)["showers"][0]
		var deposits := World.deposits.size()
		_at(plan["start"] - 0.3)
		said.clear()
		var cells: Array = []
		var on_fall := func(c: Vector2i, _item: String) -> void: cells.append(c)
		weather.meteor_fell.connect(on_fall)
		Sim.step(5)
		check(weather.weather_text() == "Meteor shower", "the shower shows")
		Sim.step(400)
		weather.meteor_fell.disconnect(on_fall)
		check(cells.size() >= 1 and cells.size() <= plan["impacts"].size(), "%d of %d came down" % [cells.size(), plan["impacts"].size()])
		check(World.deposits.size() >= deposits + 3 * cells.size(), "each left a deposit")
		check(_heard("A meteor fell to the ") == cells.size(), "each is announced")
		if round == 1:
			check(str(cells) == str(before), "the same seed gives the same craters")
		before = cells
		# One that fell in the dark is found when somebody comes near.
		for c in cells:
			if not World.is_seen(c):
				check(not World.deposits.values().is_empty() and _heard("out in the dark") > 0, "nobody saw it")
				said.clear()
				World.reveal(c, 3.0)
				check(_heard("The crater of a meteor. It left ") == 1, "the crater is found by walking there")
				check(Meteors.AROUND.any(func(d: Vector2i) -> bool: return World.deposits.get(c + d, {}).get("found", false)), "and its deposit shows")
				break


func _saving(main: Node) -> void:
	main.new_game(1)
	Sim.step(20)
	var s: Dictionary = weather.schedule(0.0)["storms"][0]
	_at(s["start"] + 5.0)
	Sim.step(50)
	var target: Vector2i = weather.force_meteor(9)
	Sim.step(3)
	var strength: float = weather.storm_strength()
	var text := JSON.stringify(World.save_dict())
	said.clear()
	main.new_game(2)
	check(not weather.is_storm() and weather.falling.is_empty(), "a new game has a new sky")
	World.load_dict(JSON.parse_string(text))
	check(weather.is_storm() and near(weather.storm_strength(), strength), "the storm goes on after loading")
	check(weather.falling.size() == 1 and weather.falling[0]["cell"] == target, "so does the meteor")
	Sim.step(20)
	check(World.terrain_at(target) == World.T.PIT and weather.falling.is_empty(), "and it lands")
	check(_heard("coming from") == 0, "the storm is not announced again")
	Sim.step(int((s["end"] - Sim.time) * 10.0) + 5)
	check(_heard("The storm has passed.") == 1 and not weather.is_storm(), "and the storm ends on time")
	var item: String = ""
	for d in Meteors.AROUND:
		item = World.deposits.get(target + d, {}).get("item", item)
	text = JSON.stringify(World.save_dict())
	main.new_game(2)
	World.load_dict(JSON.parse_string(text))
	check(World.terrain_at(target) == World.T.PIT and World.decor.has(target), "the crater is still there after loading")
	check(item != "" and Meteors.AROUND.any(func(d: Vector2i) -> bool: return World.deposits.get(target + d, {}).get("item", "") == item), "with its deposit")
	# A save from before there was weather.
	var old: Dictionary = JSON.parse_string(text)
	old["systems"].erase("weather")
	old["time"] = 20.0 * DAY
	said.clear()
	World.load_dict(old)
	Sim.step(5)
	check(_heard("meteor") == 0 and _heard("storm") <= 1, "an old save does not replay the past")


func _screen(main: Node) -> void:
	main.new_game(1)
	_at(0.85 * DAY)
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	check(main.view.ambient.is_equal_approx(weather.ambient()), "the map takes the light")
	check(weather._sky.lamps.visible and weather._sky.lamps.power > 0.9, "lamps are on at night")
	check(weather.weather_text() == "Clear" and not weather._sky._dust.visible, "no dust on a clear night")
	weather.force_storm(-30.0)
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	check(weather._sky._dust.visible, "dust in a storm")
	_at(0.3 * DAY)
	weather._forget()
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	check(not weather._sky.lamps.visible and not weather._sky._night.visible, "lamps are off by day")
	var pill: Control = weather._pill
	check(pill != null and pill.is_visible_in_tree(), "the strip is in the HUD")
	if pill != null:
		await main.get_tree().create_timer(1.2).timeout
		var r := pill.get_global_rect()
		var strip: Control = main.hud._status.get_parent()
		check(not r.intersects(strip.get_global_rect()) and not r.intersects(main.hud._pause.get_global_rect()), "it covers nothing above")
		check(not r.intersects(main.hud.alerts.get_global_rect()), "nor the messages")
		var coach := Sim.sys("coach")
		if coach != null and coach.card != null:
			check(not r.intersects(coach.card.get_global_rect()), "nor the coach's card")
