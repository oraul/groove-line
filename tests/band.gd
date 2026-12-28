extends RefCounted
## The crew's music: favourites, instruments of their own, evenings at the circle, and what is played there.

const Instruments := preload("res://src/data/instruments.gd")
const Music := preload("res://src/data/band_music.gd")
const Arranger := preload("res://src/systems/band/arranger.gd")
const Sessions := preload("res://src/systems/band/sessions.gd")
const Life := preload("res://src/systems/crew/life.gd")
const CONFIG := "user://band_test.cfg"
const O := Vector2i(150, 150)
const LUTE := "t_lute"
const PIPE := "t_whistle"

var fails: int = 0
var main: Node
var crew: Node
var band: Node
var audio: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("  FAIL: ", what)


func run(m: Node) -> bool:
	main = m
	crew = Sim.sys("crew")
	band = Sim.sys("band")
	audio = Sim.sys("audio")
	if band == null or crew == null or audio == null:
		printerr("  FAIL: band, crew or audio is missing")
		return false
	audio.config_path = CONFIG
	audio.by_tick = true
	audio.set_muted(false)
	Sim.running = false
	Defs.add_item(LUTE, {"name": "Lute", "color": Color("b8652a"), "shape": "instrument"})
	Defs.add_item(PIPE, {"name": "Whistle", "color": Color("b8652a"), "shape": "instrument"})
	Defs.add_recipe("t_make_lute", {"machine": "t_none", "in": {}, "out": {LUTE: 1}, "time": 5.0})
	Defs.add_building("t_hub", {"class": "hub", "size": Vector2i(2, 2), "capacity": 0})
	Defs.add_building("t_store", {"class": "storage", "size": Vector2i(1, 1), "capacity": 4000})
	Defs.add_building("t_beds", {"class": "habitat", "params": {"beds": 24}})
	Defs.add_building("t_circle", {"class": "music_spot", "size": Vector2i(2, 2), "height": "low", "params": {"players": 4, "radius": 6}})
	Defs.add_building("t_stage", {"class": "music_spot", "size": Vector2i(3, 3), "height": "low", "params": {"players": 7, "radius": 10}})
	for t in ["favourites", "early", "demand", "old_save", "spare", "gift", "wishes", "save", "death", "session", "claims", "needs", "collapse", "removed",
			"calling", "evening", "learning", "rivals_and_mood", "silent_part", "farewell", "shipment", "orbit", "concert", "muted", "parts", "levels",
			"voices", "timing", "harmony", "tunes", "names", "written"]:
		var before := fails
		call("t_" + t)
		if fails > before:
			printerr("  in ", t)
	DirAccess.remove_absolute(CONFIG)
	return fails == 0


# ---------------------------------------------------------------- helpers

## An empty colony with a storage, beds, enough to eat and `n` people whose favourite is the lute.
func fresh(n: int, circle: String = "t_circle") -> Building:
	World.reset(1)
	World.seen.fill(1)
	Sim.time = Sim.DAY * 0.1
	crew.auto_choose = false
	World.place("t_hub", O, 0, 0, true)
	World.place("t_store", O + Vector2i(-3, 0), 0, 0, true)
	World.place("t_beds", O + Vector2i(-6, 0), 0, 0, true)
	World.stock_add("ration", 200)
	World.stock_add("drinking_water", 200)
	for i in n:
		var a: Object = crew.spawn(O + Vector2i(i, 4), "T%d" % i)
		a.awake = 0.0
		a.born = 30
		a.traits = []
		a.changed()
		a.life["favourite"] = LUTE
		a.life["instrument"] = "lute"
		a.music = 4.0
	if circle == "":
		return null
	var b := World.place(circle, O + Vector2i(5, 4), 0, 0, true)
	main.view.set_focus(b.centre())
	main.view._process(0.0)
	# No evening before a test asks for one.
	band.sessions.last_evening = 1000
	return b


func own(i: int, item: String) -> void:
	crew.astronauts[i].owns = {"item": item, "day": 1}


func until(cond: Callable, seconds: float) -> bool:
	for i in int(seconds * 10):
		if cond.call():
			return true
		Sim.step(1)
	return cond.call()


func reload() -> void:
	var d: Variant = JSON.parse_string(JSON.stringify(World.save_dict()))
	World.reset(2)
	check(World.load_dict(d), "the save loads")


func moods(who: String, reason: String) -> Array:
	return Sim.sys("finds").mood_boosts.filter(func(m: Dictionary) -> bool: return m["who"] == who and m["reason"] == reason)


func player(who: String, item: String, skill: float, more: Dictionary = {}) -> Dictionary:
	return {"name": who, "item": item, "skill": skill, "friend": false, "rival": 0}.merged(more, true)


# ---------------------------------------------------------------- favourites and owning

func t_favourites() -> void:
	# Enough people for the newcomers to love anything, not only what can be made early.
	fresh(crew.Life.EARLY, "")
	var made := {}
	for id in Defs.recipes:
		made.merge(Defs.recipes[id]["out"])
	check(Instruments.all().size() >= 5 and Instruments.all().has(LUTE), "the list follows the content")
	check(not Instruments.all().has(PIPE), "nobody can make a whistle here")
	var seen := {}
	for i in 200:
		var a: Object = crew.Astronaut.new()
		a.name = "P%d" % i
		crew.recruits.shape(a)
		var item: String = a.life["favourite"]
		seen[item] = true
		check(made.has(item), "%s can be made" % item)
		check(a.life["line"].contains(Instruments.word(item)), "the line names it: " + a.life["line"])
		check(a.music >= 3.0 if a.life["plays"] else a.music < 1.0, "who plays is better than who wishes")
	check(seen.size() >= Instruments.all().size() - 2, "all kinds are somebody's favourite: %d" % seen.size())
	for old in Instruments.NEAREST:
		check(made.has(Instruments.settle(old)), "%s becomes something that can be made" % old)


## The first to come mostly love what the colony can soon make.
func t_early() -> void:
	fresh(0, "")
	var early := Instruments.all(true)
	check(early.has("bell") and early.has("cymbal") and not early.has("guitar") and not early.has(LUTE), "bells come early: %s" % [early])
	var n := 0
	for i in 200:
		var a: Object = crew.Astronaut.new()
		a.name = "P%d" % i
		crew.recruits.shape(a)
		n += int(early.has(a.life["favourite"]))
	check(n >= 130 and n < 200, "of the first ones most love an early instrument: %d in 200" % n)


## What the tower wants in all of its cabins and what orbit asks for beside it is not spare.
func t_demand() -> void:
	fresh(0, "")
	var progress := Sim.sys("progress")
	World.stock_add("bell", 50)
	var ship: Dictionary = Defs.elevator[0]["ship"]
	band.owners.look()
	check(band.owners.spare("bell") == 50 - int(ship["bell"]) - band.Owners.MARGIN, "before the section stands: %d" % band.owners.spare("bell"))
	var tower := World.place("elevator", O + Vector2i(0, 12), 0, 0, true)
	progress.stage = "ship"
	progress.cabin = 1
	progress.orbit.item = "bell"
	progress.orbit.n = 3
	tower.data["orbit"] = "bell"
	var left := 3
	for k in [1, 2]:
		left += int(progress.load_of(Defs.elevator[0], k)["bell"])
	band.owners.look()
	check(band.owners.spare("bell") == 50 - left - band.Owners.MARGIN, "two cabins and a small one to go: %d" % band.owners.spare("bell"))


func t_old_save() -> void:
	fresh(2)
	var d: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	d["systems"].erase("band")
	for e in d["systems"]["crew"]["astronauts"]:
		for k in ["owns", "music", "sessions"]:
			e.erase(k)
		e["life"] = {"line": "Used to be a baker, from a harbour. Hums and plays the cello.", "job": "baker", "hobby": "Hums", "instrument": "cello", "plays": true}
	check(World.load_dict(d), "a save from before the band loads")
	for a in crew.astronauts:
		check(a.life["favourite"] == Instruments.settle("cello") and Instruments.all().has(a.life["favourite"]), "the cello became a %s" % a.life["favourite"])
		check(a.life["line"].ends_with("plays the %s." % a.life["instrument"]), "and the line says so: " + a.life["line"])
		check(a.owns.is_empty() and a.sessions == 0 and a.music >= 3.0, "nothing owned, but they can play")
	Sim.step(50)


func t_spare() -> void:
	fresh(2)
	var a: Object = crew.astronauts[0]
	World.stock_add(LUTE, 2)
	Sim.step(100)
	check(a.owns.is_empty() and World.stock(LUTE) == 2, "two are not enough to spare one")
	World.stock_add(LUTE, 1)
	check(until(func() -> bool: return World.stock(LUTE) == 2, 60), "the third is fetched")
	var who: Array = crew.astronauts.filter(func(x: Object) -> bool: return not x.owns.is_empty())
	check(who.size() == 1 and who[0].owns["item"] == LUTE and who[0].owns["day"] == 1, "and belongs to one of them")
	check(who[0].story.any(func(e: Array) -> bool: return e[1].contains("a lute of their own")), "a line in their story: %s" % [who[0].story])
	check(moods(who[0].name, band.Owners.REASON).size() == 1, "and they are glad")
	check(band.about(who[0]) == ["Owns a lute, since day 1.", false], "the card says so: %s" % [band.about(who[0])])
	Sim.step(200)
	check(World.stock(LUTE) == 2, "the last two stay")
	# What orbit asked for is not spare.
	World.stock_add(LUTE, 4)
	Sim.sys("events").request = {"item": LUTE, "n": 9, "until": Sim.time + 999.0, "reward": []}
	Sim.step(200)
	check(World.stock(LUTE) == 6, "nothing is taken that orbit waits for")
	Sim.sys("events").request = {}
	check(until(func() -> bool: return World.stock(LUTE) == 5, 60), "after that the other one gets theirs")
	check(crew.astronauts.all(func(x: Object) -> bool: return x.owns.get("item", "") == LUTE and x.job.is_empty()), "both own one and are free")


func t_gift() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	check(not band.can_give(a) and not band.give(a), "there is none to give")
	World.stock_add(LUTE, 1)
	check(band.can_give(a) and band.give_label(a) == "Give a lute", "the last one can be given by hand")
	check(band.give(a) and World.stock(LUTE) == 0 and a.owns["item"] == LUTE, "it is theirs")
	check(Sim.sys("stats") == null or int(Sim.sys("stats")._sum.get(LUTE, [0, 0])[1]) == 1, "and counts as used on the production page")
	check(not band.can_give(a), "one is enough")
	check(moods(a.name, band.Owners.REASON).size() == 1, "glad about it")


func t_wishes() -> void:
	fresh(1)
	var a: Object = crew.astronauts[0]
	check(band.about(a) == ["Would love a lute. Nobody has made one yet.", true], "nobody has made one: %s" % [band.about(a)])
	World.stock_add(LUTE, 2)
	Sim.step(20)
	check(band.about(a)[0] == "Would love a lute. The colony has none to spare.", "none to spare")
	World.stock_take({LUTE: 2})
	Sim.step(20)
	check(band.about(a)[0] == "Would love a lute. There is none in storage.", "there was one once")
	a.life["plays"] = true
	check(band.about(a, true)[0] == "Plays the lute.", "a candidate")


func t_save() -> void:
	var b := fresh(3)
	own(0, LUTE)
	var a: Object = crew.astronauts[0]
	a.music = 5.5
	a.sessions = 7
	b.data["name"] = "The Test Band"
	band.sessions.silent = [{"part": "bass", "left": 2}]
	band.sessions.farewells = ["Ada"]
	band.told["own"] = true
	var before := JSON.stringify(band.save_state())
	reload()
	a = crew.astronauts[0]
	check(a.owns == {"item": LUTE, "day": 1} and a.sessions == 7 and is_equal_approx(a.music, 5.5), "what they own and can do is kept")
	check(JSON.stringify(band.save_state()) == before, "the band remembers: %s" % JSON.stringify(band.save_state()))
	check(band.spots.size() == 1 and band.best_spot().data["name"] == "The Test Band", "the circle is found again")
	# In the middle of an evening: it is over, and nobody is stuck.
	World.stock_add("bell", 5)
	band.sessions.farewells.clear()
	check(band.sessions.start("called"), "people are called")
	check(until(func() -> bool: return band.sessions.playing(), 40), "and play")
	reload()
	check(not band.sessions.on() and crew.astronauts.all(func(x: Object) -> bool: return x.job.is_empty()), "nobody sits there after loading")
	Sim.step(100)


func t_death() -> void:
	fresh(2)
	own(0, LUTE)
	own(1, LUTE)
	var a: Object = crew.astronauts[0]
	var n := World.stock(LUTE)
	crew._die(a)
	check(World.stock(LUTE) == n + 1 and a.owns.is_empty(), "without a memorial it goes back to storage")
	check(a.story.any(func(e: Array) -> bool: return e[1].contains("back to storage")), "their story tells it")
	check(World.is_unlocked("memorial"), "the memorial can be built now")
	var stone := World.place("memorial", O + Vector2i(0, 9), 0, 0, true)
	crew._die(crew.astronauts[1])
	check(stone.data["instruments"] == [{"item": LUTE, "name": "T1"}] and World.stock(LUTE) == n + 1, "with one it is laid down there")
	check(band.describe(stone) == "The lute of T1 lies here.", "and can be read: " + band.describe(stone))
	reload()
	stone = band.Owners.memorial()
	check(stone.data["instruments"].size() == 1, "kept in a save")
	World.remove(stone, false)
	check(World.stock(LUTE) == n + 2, "taking the memorial down loses nothing")


# ---------------------------------------------------------------- evenings

func t_session() -> void:
	var b := fresh(6)
	for i in 3:
		own(i, ["violin", "drum", "guitar"][i])
	var events := Sim.sys("events")
	events.work_boosts.clear()
	var bond: float = crew.bonds.between(crew.astronauts[0], crew.astronauts[1])
	check(band.sessions.start("evening"), "an evening begins")
	var guests: Array = band.sessions.now["guests"]
	check(guests.size() == 3, "two in five come, and never fewer than three: %d" % guests.size())
	var spots := {}
	for g in guests:
		spots[g["seat"]] = true
	check(spots.size() == guests.size(), "a seat for each")
	Sim.step(2)
	check(guests.all(func(g: Dictionary) -> bool: return g["a"].job["kind"] == "session"), "they are claimed")
	check(until(func() -> bool: return band.sessions.playing(), 30), "it starts once they sit")
	Sim.step(3)
	check(guests.all(func(g: Dictionary) -> bool: return g["here"] and g["a"].pose == "sit"), "sitting")
	var who: Array = band.sessions.players()
	check(who.filter(func(g: Dictionary) -> bool: return g["own"]).size() == 3, "owners play")
	check(who[0]["a"].job_text.begins_with("Playing the "), "their card says so: " + who[0]["a"].job_text)
	check(band.describe(b).contains("Playing now"), "so does the circle")
	check(audio.session_waiting() > 0 and audio.notes_started > 0, "there is music")
	var t0 := Sim.time - 0.3
	check(until(func() -> bool: return not band.sessions.on(), 60), "it ends")
	check(absf(Sim.time - t0 - 2.0 * Sessions.PHRASE_TIME) < 1.5, "after two phrases: %.1f" % (Sim.time - t0))
	check(guests.all(func(g: Dictionary) -> bool: return g["a"].job.is_empty() and g["a"].pose == ""), "everybody is free again")
	var a: Object = crew.astronauts[0]
	check(a.sessions == 1 and a.music > 4.0, "practice: %.2f" % a.music)
	check(moods(a.name, "Played with the band").size() == 1, "players are happier")
	check(crew.bonds.between(crew.astronauts[0], crew.astronauts[1]) > bond + 0.07, "and closer")
	check(events.work_boosts.size() == 1 and is_equal_approx(events.work_boosts[0]["factor"], Sessions.HUM_WORK), "everyone works a little faster")
	check(a.story.any(func(e: Array) -> bool: return e[1].begins_with("First evening with the band")), "a story line")
	Sim.step(20)
	crew.mood.look(a)
	check(a.mood_why.any(func(w: Array) -> bool: return w[0] == "Played with the band"), "the reason is shown: %s" % [a.mood_why])
	check(b.data["played"] == 1, "the circle counts")
	# Once more: refreshed, not stacked.
	band.sessions.start("evening")
	until(func() -> bool: return band.sessions.playing(), 30)
	check(events.work_boosts.size() == 1 and moods(a.name, "Played with the band").size() == 1 and moods("", Sessions.HUMMING).size() == 1, "nothing counts twice")
	band.sessions.finish(false)
	check(audio.session_waiting() == 0, "silence")


func t_claims() -> void:
	fresh(4)
	own(0, "guitar")
	own(1, "drum")
	var a: Object = crew.astronauts[0]
	a.carry = {"ration": 1}
	crew.work._start(a, "stow", [{"do": "give", "b": World.of_class("storage")[0], "items": {"ration": 1}}])
	check(band.sessions.start("called"), "called")
	Sim.step(1)
	check(a.job["kind"] == "stow", "whoever carries something puts it away first")
	check(until(func() -> bool: return a.job.get("kind", "") == "session", 20), "and then comes")
	var g: Dictionary = band.sessions.guest(crew.astronauts[1])
	crew.send_to(crew.astronauts[1], O + Vector2i(-4, 8))
	Sim.step(2)
	check(not band.sessions.now["guests"].has(g) and crew.astronauts[1].job["kind"] == "order", "an order of the player wins")
	check(until(func() -> bool: return band.sessions.playing(), 30), "the others go on")
	band.sessions.finish(false)


func t_needs() -> void:
	fresh(5)
	for i in 3:
		own(i, "guitar")
	band.sessions.start("called")
	until(func() -> bool: return band.sessions.playing(), 30)
	var a: Object = band.sessions.players()[0]["a"]
	a.water = 0.3
	Sim.step(3)
	check(a.job.get("kind", "") == "drink", "the thirsty go to drink: %s" % a.job)
	check(band.sessions.playing() and band.sessions.guest(a).is_empty(), "while the others play on")
	band.sessions.finish(false)
	for x in crew.astronauts:
		x.water = 0.2
	check(not band.sessions.start("called"), "nobody comes thirsty")


func t_collapse() -> void:
	fresh(5)
	own(0, "guitar")
	band.sessions.start("called")
	until(func() -> bool: return band.sessions.playing(), 30)
	var out: Array = crew.astronauts.filter(func(a: Object) -> bool: return band.sessions.guest(a).is_empty())
	out[0].water = 0.0
	Sim.step(3)
	check(out[0].state == "collapsed" and not band.sessions.on(), "a collapse ends the evening")
	check(until(func() -> bool: return out[0].state != "collapsed", 40), "and they are helped")
	check(band.sessions.block() == "" or crew.is_storm(), "after that there can be music again")
	var weather := Sim.sys("weather")
	if weather != null:
		own(0, "guitar")
		weather.force_storm(0.1, 20.0)
		until(func() -> bool: return weather.is_storm(), 60)
		check(not band.sessions.start("called"), "nobody plays in a storm")


func t_removed() -> void:
	var b := fresh(3)
	own(0, "guitar")
	band.sessions.start("called")
	until(func() -> bool: return band.sessions.playing(), 30)
	World.remove(b, true)
	Sim.step(2)
	check(not band.sessions.on() and crew.astronauts.all(func(a: Object) -> bool: return a.job.is_empty()), "without a circle they go back to work")
	check(not band.sessions.start("called"), "and cannot be called")


func t_calling() -> void:
	var b := fresh(3)
	var ids := func() -> Array: return band.actions(b).map(func(x: Dictionary) -> String: return x["id"])
	check(not ids.call().has("band_play") and not band.sessions.start("called"), "clapping alone is no band")
	check(band.describe(b).contains("Nobody owns an instrument yet"), "and the card says why")
	own(0, "guitar")
	check(ids.call().has("band_play"), "with a guitar there is music")
	band.do_action(b, "band_play")
	check(band.sessions.on() and not ids.call().has("band_play"), "called once")
	until(func() -> bool: return not band.sessions.on(), 90)
	check(band.sessions.wait() > 0.0 and not ids.call().has("band_play") and band.describe(b).contains("on request"), "not again at once: " + band.describe(b))
	Sim.time += Sessions.COOLDOWN
	check(ids.call().has("band_play"), "after a while")


func t_evening() -> void:
	fresh(5)
	own(0, "guitar")
	own(1, "drum")
	band.sessions.last_evening = 0
	Sim.time = Sim.DAY * 1.5
	var days: Array = []
	var hear := func(_kind: String) -> void: days.append(band.today())
	band.session_started.connect(hear)
	for i in 5 * 240:
		Sim.step(10)
		for a in crew.astronauts:
			a.awake = minf(a.awake, 0.5 * Sim.DAY)
	band.session_started.disconnect(hear)
	check(days.size() >= 2 and range(1, days.size()).all(func(i: int) -> bool: return days[i] - days[i - 1] >= 2), "every second evening: %s" % [days])
	check(crew.astronauts.all(func(a: Object) -> bool: return a.alive and a.state == "fine"), "and all are well")


func t_learning() -> void:
	fresh(3)
	own(0, "guitar")
	var a: Object = crew.astronauts[0]
	a.music = 0.0
	var at: Array = []
	for i in 14:
		band.sessions.start("evening")
		until(func() -> bool: return band.sessions.playing(), 30)
		band.sessions.finish(false)
		at.append(a.music)
	check(at[6] > 2.4 and at[13] > at[6] and at[13] - at[12] < at[1] - at[0] + 0.001, "quick at first, then slower: %s" % [at])
	check(band.playing_text(a).begins_with("Plays the guitar: ") and band.playing_text(a).ends_with("14 evenings with the band."), band.playing_text(a))


func t_rivals_and_mood() -> void:
	fresh(3)
	for i in 2:
		own(i, "guitar")
	var a: Object = crew.astronauts[0]
	var c: Object = crew.astronauts[1]
	crew.bonds.all[crew.bonds.key(a, c)] = -0.6
	a.traits = ["music_lover"]
	a.changed()
	c.arrived = 1
	band.sessions.start("evening")
	Sim.step(1)
	until(func() -> bool: return band.sessions.playing(), 30)
	var up: Array = band.sessions.line_up().map(func(p: Dictionary) -> int: return p["rival"])
	check(up.count(1) == 1 and up.count(2) == 1, "one of two rivals comes in late: %s" % [up])
	check(absf(crew.bonds.between(a, c) + 0.5) < 0.02, "playing together mends it: %.2f" % crew.bonds.between(a, c))
	check(is_equal_approx(moods(a.name, "Played with the band")[0]["amount"], 0.2), "twice the joy for a music lover")
	check(c.story.any(func(e: Array) -> bool: return e[1].contains("made room for me")), "a newcomer is welcomed")
	band.sessions.finish(false)


func t_silent_part() -> void:
	fresh(5)
	own(0, "violin")
	own(1, "electric_guitar")
	own(2, "drum")
	band.sessions.start("evening")
	until(func() -> bool: return band.sessions.playing(), 30)
	band.sessions.finish(true)
	var lost: Object = crew.astronauts[1]
	check(band.sessions.last_part[lost.name] == "bass", "the bass: %s" % band.sessions.last_part)
	crew._die(lost)
	band.sessions.farewells.clear()
	own(3, "piano")
	crew.astronauts[3].life["favourite"] = "piano"
	crew.astronauts[3].music = 9.0
	for i in 3:
		check(band.sessions.silent.size() == 1, "evening %d without the bass" % i)
		band.sessions.start("evening")
		until(func() -> bool: return band.sessions.playing(), 30)
		check(band.sessions.players().all(func(g: Dictionary) -> bool: return g["part"] != "bass"), "nobody takes it over")
		Sim.step(20)
		band.sessions.finish(true)
	check(band.sessions.silent.is_empty(), "after three evenings life goes on")


func t_farewell() -> void:
	fresh(4)
	own(0, "violin")
	own(1, "drum")
	crew.bonds.all[crew.bonds.key(crew.astronauts[0], crew.astronauts[3])] = 0.9
	crew._die(crew.astronauts[3])
	check(band.sessions.farewells == ["T3"], "they want to say goodbye")
	Sim.time = Sim.DAY * 1.71
	band.sessions.last_evening = 1
	check(until(func() -> bool: return band.sessions.playing(), 40), "on the same evening")
	check(band.sessions.now["kind"] == "farewell" and band.sessions.players().size() == 1 and band.sessions.players()[0]["a"] == crew.astronauts[0], "their friend plays alone")
	check(band.sessions.farewells.is_empty(), "once")
	var t0 := Sim.time
	until(func() -> bool: return not band.sessions.on(), 60)
	check(absf(Sim.time - t0 - 2.0 * Sessions.PHRASE_TIME) < 1.0, "one phrase, slowly: %.1f" % (Sim.time - t0))


func t_shipment() -> void:
	fresh(4)
	own(0, "violin")
	band._on_shipment(0)
	Sim.step(150)
	check(not band.sessions.on(), "not at once")
	check(until(func() -> bool: return band.sessions.playing(), 40), "a little later they celebrate")
	check(band.sessions.now["kind"] == "shipment", "a shipment")
	audio.play_phrase(0)
	check(audio.session_waiting() == 0, "the elevator always goes first")
	band._on_shipment(1)
	Sim.step(2)
	check(not band.sessions.on(), "and the band stops for the next shipment")
	check(until(func() -> bool: return band.sessions.playing(), 60), "sounds still waiting do not keep it from playing again")


func t_orbit() -> void:
	fresh(5)
	var events := Sim.sys("events")
	for i in 4:
		own(i, ["bell", "drum", "guitar", "trumpet"][i])
	crew.astronauts[4].water = 0.3
	var n: int = events.lines.size()
	var play := func() -> void:
		check(band.sessions.start("called"), "they play")
		until(func() -> bool: return not band.sessions.on(), 90)
		Sim.time += Sessions.COOLDOWN
		for a in crew.astronauts:
			a.food = 1.0; a.water = 1.0; a.awake = 0.0
	play.call()
	check(events.lines.slice(n).any(func(l: Dictionary) -> bool: return l["text"].contains("Leave the channel open")), "orbit listens")
	play.call()
	check(band.orbit.record_until > Sim.time, "and asks for a recording")
	var drops: int = events.drops.list.size()
	play.call()
	check(band.orbit.record_until == 0.0 and events.drops.list.size() == drops + 1, "which is worth a capsule")
	play.call()
	check(events.drops.list.size() == drops + 1, "once")


func t_concert() -> void:
	var b := fresh(8, "t_stage")
	var items := ["bell", "drum", "violin", "trumpet", "synthesizer", "guitar", "piano"]
	for i in 7:
		own(i, items[i])
	check(band.sessions.start("called"), "seven are called")
	check(band.sessions.now["kind"] == "concert" and band.sessions.now["guests"].size() == 8, "all five families: a concert for everyone")
	check(until(func() -> bool: return band.sessions.playing(), 40) and band.sessions.players().size() == 7, "seven play")
	check(moods("T0", "Went to the concert").size() == 1, "nobody forgets it")
	check(b.data["played"] == 1, "at the stage")
	band.sessions.finish(true)
	Sim.time += Sessions.COOLDOWN
	check(band.sessions.start("called") and band.sessions.now["kind"] == "called", "one concert in a tier")
	band.sessions.finish(false)


func t_muted() -> void:
	fresh(3)
	own(0, "guitar")
	audio.set_muted(true)
	var n: int = audio.notes_started
	band.sessions.start("called")
	until(func() -> bool: return band.sessions.playing(), 30)
	Sim.step(200)
	check(band.sessions.playing() and audio.notes_started == n, "they play, and nothing is heard")
	audio.set_muted(false)
	Sim.step(100)
	check(audio.notes_started > n, "the next phrase is heard again")
	audio.set_muted(true)
	n = audio.notes_started
	Sim.step(50)
	check(audio.notes_started == n and audio.session_waiting() == 0, "muted in the middle")
	audio.set_muted(false)
	band.sessions.finish(false)
	main.view.set_focus(Vector2(O) + Vector2(100, 100))
	main.view._process(0.0)
	Sim.time += Sessions.COOLDOWN
	n = audio.notes_started
	band.sessions.start("called")
	until(func() -> bool: return band.sessions.playing(), 30)
	Sim.step(50)
	check(band.sessions.playing() and audio.notes_started == n, "nor from far away")
	band.sessions.finish(false)


# ---------------------------------------------------------------- the arrangement

func t_parts() -> void:
	var four := [player("A", "guitar", 5), player("B", "drum", 1), player("C", "violin", 8), player("D", "electric_guitar", 3)]
	check(Arranger.parts(four) == ["chords", "beat", "melody", "bass"], "a part for each: %s" % [Arranger.parts(four)])
	check(Arranger.parts([player("A", "guitar", 5), player("B", "horn", 8)]) == ["melody", "harmony"], "somebody has to have the tune")
	check(Arranger.parts([player("A", "violin", 2), player("B", "violin", 8)]) == ["harmony", "melody"], "the best one leads")
	check(Arranger.parts([player("A", "drum", 2), player("B", "drum", 8)]) == ["", "beat"], "one drummer is enough")
	check(Arranger.parts([player("A", "drum", 2, {"idle": true}), player("B", "drum", 8)]) == ["beat", ""], "the other one plays the next phrase")
	check(Arranger.parts(four, ["bass"]) == ["chords", "beat", "melody", ""] , "a part left open: %s" % [Arranger.parts(four, ["bass"])])
	check(Arranger.parts([player("A", "bell", 2), player("B", "", 0), player("C", "", 0)]) == ["melody", "shine", "shine"], "everyone may clap")
	var bells := [player("A", "bell", 9), player("B", "bell", 9)]
	for n in Arranger.build(bells, Music.EVENING, 1):
		check(n["bar"] % 2 == n["who"], "two bells take turns")


func t_levels() -> void:
	var counts: Array = []
	for skill in [1.0, 5.0, 9.0]:
		var notes: Array = Arranger.build([player("A", "violin", skill), player("B", "electric_guitar", 9.5), player("C", "drum", 9.5)], Music.EVENING, 3)
		counts.append(notes.filter(func(n: Dictionary) -> bool: return n["who"] == 0).size())
	check(counts[0] <= 4 and counts[1] >= 8 and counts[2] >= counts[1], "more notes with practice: %s" % [counts])
	check(Music.level(2.9) == 1 and Music.level(3.0) == 2 and Music.level(7.0) == 3, "levels")
	check([1.0, 3.0, 6.0, 9.0].map(Music.word) == ["first notes", "shaky", "steady", "tight"], "words")
	var a := Arranger.build([player("A", "violin", 1.0)], Music.EVENING, 5)
	check(str(a) == str(Arranger.build([player("A", "violin", 1.0)], Music.EVENING, 5)), "the same seed gives the same notes")
	check(str(a) != str(Arranger.build([player("A", "violin", 1.0)], Music.EVENING, 6)), "another seed others")


func seven(skill: float) -> Array:
	return [player("A", "trumpet", skill), player("B", "horn", skill - 0.1), player("C", "guitar", skill - 0.2), player("D", "electric_guitar", skill - 0.3),
		player("E", "drum", skill - 0.4), player("F", "bell", skill - 0.5), player("G", "tambourine", skill - 0.6)]


func most_at_once(notes: Array) -> int:
	var most := 0
	for n in notes:
		most = maxi(most, notes.filter(func(o: Dictionary) -> bool: return o["t"] <= n["t"] and o["t"] + Arranger.rings(o) > n["t"]).size())
	return most


func t_voices() -> void:
	for skill in [1.0, 5.0, 10.0]:
		for tune in [Music.EVENING, Defs.elevator[0]["phrase"], Defs.elevator[2]["phrase"]]:
			for roll in 5:
				var notes := Arranger.build(seven(skill), tune, roll)
				check(most_at_once(notes) <= Music.VOICES, "%d voices at skill %.0f" % [most_at_once(notes), skill])
				for i in range(1, notes.size()):
					if notes[i]["t"] < notes[i - 1]["t"] - 0.0001:
						check(false, "sorted by time")
				check(notes.any(func(n: Dictionary) -> bool: return n["part"] == "melody"), "the tune is never left out")
	for inst in Arranger.RINGS:
		var s: AudioStream = audio.sample(inst)
		check(s != null and absf(s.get_length() - Arranger.RINGS[inst]) < 0.06, "%s rings %.2f s" % [inst, s.get_length() if s != null else 0.0])


## Mean distance from the beat over some evenings.
func error(p: Dictionary) -> float:
	var sum := 0.0
	var n := 0
	for roll in 40:
		for e in Arranger.build([p], Music.EVENING, roll):
			sum += absf(e["t"] - e["beat"] * Arranger.BEAT)
			n += 1
	return sum / n


func t_timing() -> void:
	var bad := error(player("A", "violin", 0.5))
	var good := error(player("A", "violin", 10.0))
	check(bad > good * 5.0 and bad < 0.12, "from %.0f to %.0f ms off" % [bad * 1000, good * 1000])
	var last := INF
	for s in 11:
		var now := Arranger.spread(player("A", "violin", s))
		check(now < last, "a little better with every level")
		last = now
	check(error(player("A", "violin", 1.0, {"friend": true})) < error(player("A", "violin", 1.0)) * 0.75, "friends keep together")
	check(error(player("A", "violin", 8.0, {"rival": 2})) > error(player("A", "violin", 8.0)) + 0.05, "rivals do not")
	check(error(player("A", "drum", 1.0)) < error(player("A", "violin", 1.0)) * 0.7, "the drum holds")
	for roll in 60:
		for n in Arranger.build(seven(0.6), Music.EVENING, roll):
			check(absf(n["t"] - n["beat"] * Arranger.BEAT) <= Music.SPREAD_TOP + 0.001, "never far off")
	var wrong := func(skill: float) -> int:
		var n := 0
		for roll in 40:
			n += Arranger.build([player("A", "violin", skill)], Music.EVENING, roll).filter(func(e: Dictionary) -> bool: return e.has("slip")).size()
		return n
	check(wrong.call(0.0) > 0 and wrong.call(6.0) == 0, "wrong notes go away")


## Every note fits the key, and those that carry the harmony fit the chord of their bar.
func t_harmony() -> void:
	for skill in [1.5, 5.0, 10.0]:
		for i in band.tunes() + [0, 2, 3, 5, 6]:
			var tune: Array = Music.EVENING if i < 0 else Defs.elevator[i]["phrase"]
			for n in Arranger.build(seven(skill), tune, 7):
				if n["midi"] == 0 or n["part"] == "beat":
					continue
				check(Music.SCALE.has(n["midi"] % 12), "in C major")
				if n["part"] in ["bass", "chords", "harmony", "shine"] and not n.has("slip"):
					check(Music.CHORDS[n["bar"]].any(func(c: int) -> bool: return c % 12 == n["midi"] % 12), "%s in bar %d plays the chord" % [n["part"], n["bar"]])
	for i in 7:
		check(Arranger.under(76, 0) == 72 and Arranger.under(72, 1) == 69, "a third below or more")
	for item in Instruments.TABLE:
		check(not Arranger.first_notes(item).is_empty(), "%s has first notes" % item)


func t_tunes() -> void:
	var b := fresh(1)
	check(band.tunes() == [-1], "the evening tune is there from the start")
	Sim.sys("progress").section = 3
	check(band.tunes() == [-1, 0, 2], "shipments bring theirs: %s" % [band.tunes()])
	check(band.describe(b).contains("Tune: all in turn."), "all of them, as long as none is chosen")
	check(range(3).map(func(i: int) -> int: return band.songs.choose(band.IN_TURN, i)) == [-1, 0, 2], "one after the other")
	for text in ["Evening tune", "Bells of the first shipment", "Strings of the third shipment", "all in turn"]:
		band.do_action(b, "band_tune")
		check(band.describe(b).contains("Tune: %s." % text), "the next one: " + text)
	band.do_action(b, "band_tune")
	check(range(3).all(func(i: int) -> bool: return band.songs.choose(int(b.data["tune"]), i) == -1), "only the chosen one")
	Sim.sys("progress").section = 0
	for t in [Music.EVENING] + Music.FROM_SHIPMENTS.keys().map(func(i: int) -> Array: return Defs.elevator[i]["phrase"]):
		var beats := 0.0
		for e in t:
			beats += float(e[1])
		check(is_equal_approx(beats, 16.0), "four bars")


func t_names() -> void:
	var b := fresh(3)
	var seen := {}
	for i in 24:
		band.do_action(b, "band_name")
		seen[b.data["name"]] = true
		check(not (b.data["name"].contains("Five") or b.data["name"].contains("Quartet")), "nobody counts players there are not")
	check(seen.size() >= 20, "%d names" % seen.size())
	for i in 3:
		own(i, "guitar")
	var tries := 0
	while not String(b.data["name"]).ends_with("Trio") and tries < 60:
		band.do_action(b, "band_name")
		tries += 1
	check(String(b.data["name"]).ends_with("Trio"), "three can be a trio")
	band.check_name(b, 2)
	check(String(b.data["name"]).ends_with(" Band"), "until one leaves: " + b.data["name"])


## Bars, chords and notes of two bands as text; clashes and empty bars are looked for here.
func t_written() -> void:
	var four := [player("Ada", "violin", 8.0), player("Bo", "guitar", 5.0), player("Cy", "drum", 4.0), player("Dee", "bell", 2.0)]
	for who in [four, seven(8.0)]:
		var notes := Arranger.build(who, Music.EVENING, 11)
		if main.args.has("written"):
			print("  C | A minor | F | G\n", Arranger.written(who, notes), "\n  at most %d at once" % most_at_once(notes))
		for bar in 4:
			for part in ["melody", "beat"]:
				check(notes.any(func(n: Dictionary) -> bool: return n["bar"] == bar and n["part"] == part), "%s in bar %d" % [part, bar])
		for n in notes:
			# On the first beat of a bar the tune rests on the chord; half steps against long notes are rare and short.
			for o in notes:
				if n["part"] == "melody" and o["midi"] > 0 and o["part"] in ["chords", "harmony", "bass"] and o["bar"] == n["bar"] \
						and absi(n["midi"] - o["midi"]) == 1 and absf(o["beat"] - n["beat"]) < 0.4:
					check(false, "%s and %s rub in bar %d" % [n, o, n["bar"]])
