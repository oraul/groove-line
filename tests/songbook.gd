extends RefCounted
## The songs the player writes: the book, what is locked, the notes the band gets from a song, and the workshop on the screen.

const Music := preload("res://src/data/band_music.gd")
const Arranger := preload("res://src/systems/band/arranger.gd")
const Songwriter := preload("res://src/systems/band/songwriter.gd")
const Songbook := preload("res://src/systems/band/songbook.gd")
const Parts := preload("res://src/systems/band/parts.gd")
const Instruments := preload("res://src/data/instruments.gd")
const CONFIG := "user://songbook_test.cfg"
const O := Vector2i(150, 150)
const EVERYTHING := {"song_slot": 3, "longer_songs": 1, "scale_minor": 1, "scale_blues": 1, "scale_bright": 1, "line_bass": 1, "line_drum": 1}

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
	audio.config_path = CONFIG
	audio.by_tick = true
	audio.set_muted(false)
	Sim.running = false
	Defs.add_building("t_hub", {"class": "hub", "size": Vector2i(2, 2), "capacity": 0})
	Defs.add_building("t_store", {"class": "storage", "size": Vector2i(1, 1), "capacity": 4000})
	Defs.add_building("t_circle", {"class": "music_spot", "size": Vector2i(2, 2), "height": "low", "params": {"players": 4, "radius": 6}})
	for t in ["parts", "locked", "writing", "slots", "saving", "scales", "tempos", "long", "ringing", "who_plays", "silent_lines", "choosing",
			"evening", "deleted", "preview", "no_other_music"]:
		var before := fails
		Parts.pretend = EVERYTHING.duplicate()
		call("t_" + t)
		if fails > before:
			printerr("  in ", t)
	for t in ["page", "locked_page", "touch"]:
		var before := fails
		Parts.pretend = EVERYTHING.duplicate()
		await call("t_" + t)
		if fails > before:
			printerr("  in ", t)
	Parts.pretend = null
	DirAccess.remove_absolute(CONFIG)
	return fails == 0


# ---------------------------------------------------------------- helpers

## An empty colony with a circle and people who own these instruments ("" for none).
func fresh(items: Array = []) -> Building:
	World.reset(1)
	World.seen.fill(1)
	Sim.time = Sim.DAY * 0.1
	crew.auto_choose = false
	World.place("t_hub", O, 0, 0, true)
	World.place("t_store", O + Vector2i(-3, 0), 0, 0, true)
	World.stock_add("ration", 200)
	World.stock_add("drinking_water", 200)
	for i in items.size():
		var a: Object = crew.spawn(O + Vector2i(i, 4), "T%d" % i)
		a.awake = 0.0
		a.traits = []
		a.changed()
		a.music = 10.0
		if items[i] != "":
			a.life["favourite"] = items[i]
			a.owns = {"item": items[i], "day": 1}
	var b := World.place("t_circle", O + Vector2i(5, 4), 0, 0, true)
	main.view.set_focus(b.centre())
	main.view._process(0.0)
	band.sessions.last_evening = 1000
	return b


func player(who: String, item: String, skill: float = 10.0) -> Dictionary:
	return {"name": who, "item": item, "skill": skill, "friend": false, "rival": 0}


## A song with these notes: {line: [[step, row], ...]}
func song_of(lines: Dictionary, scale: String = "sunny", tempo: int = 1, long: bool = false) -> Dictionary:
	var song: Dictionary = band.songs.create()
	check(not song.is_empty(), "there is a slot")
	check(band.songs.set_scale(song, scale), scale)
	band.songs.set_tempo(song, tempo)
	band.songs.set_long(song, long)
	for line in lines:
		for n in lines[line]:
			check(band.songs.set_note(song, line, n[0], n[1], true) == "", "%s %s" % [line, n])
	return song


func until(cond: Callable, seconds: float) -> bool:
	for i in int(seconds * 10):
		if cond.call():
			return true
		Sim.step(1)
	return cond.call()


func pitches(notes: Array) -> Array:
	return notes.map(func(n: Dictionary) -> int: return n["midi"])


# ---------------------------------------------------------------- the book

func t_parts() -> void:
	Parts.pretend = null
	if Sim.sys("tickets") == null:
		check(Parts.owned("line_bass") == 0 and Parts.slots() == 2, "without tickets there is only the beginning")
	Parts.pretend = {}
	check(Parts.has("sunny") and Parts.has("melody") and not Parts.has("bass") and not Parts.has("wistful") and not Parts.long_songs(), "nothing bought")
	Parts.pretend = {"song_slot": 2, "line_bass": 1}
	check(Parts.slots() == 4 and Parts.has("bass") and not Parts.has("drum"), "some bought")


func t_locked() -> void:
	fresh()
	Parts.pretend = {}
	var songs: Songbook = band.songs
	var song := songs.create()
	check(songs.set_note(song, "melody", 0, 0, true) == "", "the tune is free")
	for line in ["bass", "drum"]:
		check(songs.set_note(song, line, 0, 0, true) != "" and song["lines"][line].is_empty(), "%s is locked" % line)
	for scale in ["wistful", "blues", "bright", "nonsense"]:
		check(not songs.set_scale(song, scale) and song["scale"] == "sunny", "%s is locked" % scale)
	check(not songs.set_long(song, true) and song["steps"] == 16, "so are long songs")
	check(songs.set_note(song, "melody", 16, 0, true) != "" and song["lines"]["melody"].size() == 1, "and the steps in them")


func t_writing() -> void:
	fresh()
	var songs: Songbook = band.songs
	var song := songs.create()
	check(Songwriter.lines_of(song).is_empty() and not songs.all().has(song["id"]), "an empty song is not played")
	for n in [[4, 2], [0, 10], [4, 0]]:
		songs.set_note(song, "melody", n[0], n[1], true)
	check(song["lines"]["melody"] == [[0, 10], [4, 0], [4, 2]], "in order: %s" % [song["lines"]["melody"]])
	songs.set_note(song, "melody", 4, 0, true)
	check(song["lines"]["melody"].size() == 3, "nothing is there twice")
	songs.set_note(song, "melody", 4, 0, false)
	check(not Songbook.has_note(song, "melody", 4, 0) and Songbook.has_note(song, "melody", 4, 2), "one is taken out")
	songs.set_note(song, "melody", 4, 0, true)
	songs.set_note(song, "melody", 4, 5, true)
	check(songs.set_note(song, "melody", 4, 7, true) != "" and song["lines"]["melody"].size() == 4, "three at once are enough")
	for n in [[-1, 0], [0, 11], [0, -1], [99, 0]]:
		check(songs.set_note(song, "melody", n[0], n[1], true) != "", "outside of the grid: %s" % [n])
	songs.set_note(song, "bass", 3, 1, true)
	songs.set_note(song, "bass", 3, 4, true)
	check(song["lines"]["bass"] == [[3, 4]], "one bass note at a time")
	check(songs.rename(song, "  My [b]\"song\"\n one that is far too long ") and song["name"] == "My bsong  one that is", "a clean name: '%s'" % song["name"])
	check(not songs.rename(song, "  ") and song["name"] != "", "never none")
	var names := {}
	for i in 56:
		names[Music.song_name(i)] = true
	check(names.size() == 56 and names.keys().all(func(n: String) -> bool: return n.length() <= Songbook.NAME_LENGTH), "%d names" % names.size())


func t_slots() -> void:
	fresh()
	Parts.pretend = {}
	var songs: Songbook = band.songs
	var a := songs.create()
	var b := songs.create()
	check(not a.is_empty() and a["id"] != b["id"], "two songs")
	check(songs.create().is_empty() and songs.list.size() == 2, "and not a third")
	Parts.pretend = {"song_slot": 1}
	check(not songs.create().is_empty() and songs.create().is_empty(), "a ticket makes room for one")
	songs.remove(b["id"])
	var c := songs.create()
	check(songs.find(b["id"]).is_empty() and c["id"] > b["id"], "the number of a deleted song is not used again")


func t_saving() -> void:
	var b := fresh(["violin"])
	var song := song_of({"melody": [[0, 0], [31, 10]], "bass": [[2, 6]], "drum": [[0, 0], [0, 3]]}, "blues", 2, true)
	band.songs.rename(song, "Kept")
	var other := song_of({"melody": [[1, 1]]})
	band.songs.remove(other["id"])
	b.data["tune"] = song["id"]
	var before := str(song)
	var d: Variant = JSON.parse_string(JSON.stringify(World.save_dict()))
	World.reset(2)
	check(band.songs.list.is_empty(), "a new colony has an empty book")
	check(World.load_dict(d), "it loads")
	check(band.songs.list.size() == 1 and str(band.songs.list[0]) == before, "the song is the same: %s" % [band.songs.list])
	check(band.songs.next_id == other["id"] + 1, "and so is the count")
	var spot: Building = band.best_spot()
	check(band.describe(spot).contains("Tune: Kept."), "the circle still plays it: " + band.describe(spot))
	d["systems"]["band"].erase("songs")
	check(World.load_dict(d) and band.songs.list.is_empty() and band.describe(band.best_spot()).contains("Tune: Evening tune."), "a save from before the songbook")


# ---------------------------------------------------------------- from a song to notes

func t_scales() -> void:
	fresh()
	var steps: Array = range(11).map(func(i: int) -> Array: return [i, i])
	var want := {"sunny": [60, 62, 64, 67, 69, 72, 74, 76, 79, 81, 84], "wistful": [57, 59, 60, 62, 64, 67, 69, 71, 72, 74, 76],
		"blues": [57, 60, 62, 63, 64, 67, 69, 72, 74, 75, 76], "bright": [65, 67, 69, 71, 72, 76, 77, 79, 81, 83, 84]}
	check(Music.SCALES.keys() == want.keys(), "every scale is checked here")
	for scale in want:
		var song := song_of({"melody": steps, "bass": [[0, 0], [15, 6]]}, scale)
		var notes := Songwriter.build([player("A", "xylophone"), player("B", "electric_piano")], song, 3)
		var tune: Array = notes.filter(func(n: Dictionary) -> bool: return n["part"] == "melody" and n["beat"] < 8.0)
		tune.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p["beat"] < q["beat"])
		# The xylophone begins at 65: whole octaves up where the scale begins lower.
		var up: int = tune[0]["midi"] - want[scale][0]
		check(up % 12 == 0 and pitches(tune) == want[scale].map(func(n: int) -> int: return n + up), "%s: %s" % [scale, pitches(tune)])
		var low := pitches(notes.filter(func(n: Dictionary) -> bool: return n["part"] == "bass"))
		check(low.min() == Music.SCALES[scale]["low"] and low.max() <= 62 and low.max() > low.min() + 11, "the bass: %s" % [low])
		check(notes.all(func(n: Dictionary) -> bool: return n["inst"] == ("xylophone" if n["part"] == "melody" else "epiano")), "each on its own instrument")
		band.songs.remove(song["id"])
	# Beginners are late or miss a note, but never play a wrong one.
	var own := song_of({"melody": steps})
	for roll in 40:
		for n in Songwriter.build([player("A", "trumpet", 0.0)], own, roll):
			if not want["sunny"].has(n["midi"]):
				check(false, "%d is not in the song" % n["midi"])
	for item in Instruments.TABLE:
		var it: Dictionary = Instruments.TABLE[item]
		if it["parts"].has("melody"):
			for n in Songwriter.plain(own, {"melody": item}):
				check(n["midi"] >= int(it.get("low", 0)) - 5 and n["midi"] <= int(it.get("high", 127)) + 5, "%s can play %d" % [item, n["midi"]])


func t_tempos() -> void:
	fresh()
	for tempo in 3:
		var song := song_of({"melody": [[0, 0], [3, 2], [15, 4]], "drum": [[4, 0], [6, 1], [8, 2], [10, 3]]}, "sunny", tempo)
		var slow: float = [1.25, 1.0, 0.8][tempo]
		var step := Arranger.BEAT * 0.5 * slow
		check(is_equal_approx(Songwriter.seconds(song), 16 * step), "it lasts %.2f s" % Songwriter.seconds(song))
		var plain := Songwriter.plain(song, band.songs.items_for(song))
		check(plain.map(func(n: Dictionary) -> int: return roundi(n["t"] / step * 100.0)) == [0, 300, 400, 600, 800, 1000, 1500], "written: %s" % [plain])
		check(plain.filter(func(n: Dictionary) -> bool: return n["part"] == "beat").map(func(n: Dictionary) -> Array: return [n["inst"], n["midi"]])
			== [["kick", 0], ["tom", 43], ["tom", 52], ["snare", 0]], "the four drums")
		# A short song is played twice in a phrase, close to the beat by someone who can.
		var notes := Songwriter.build([player("A", "violin"), player("B", "drum")], song, 1)
		check(notes.size() == 14, "twice seven notes: %d" % notes.size())
		for n in notes:
			check(absf(n["t"] - n["beat"] * Arranger.BEAT * slow) < 0.05, "on time: %s" % n)
		check(notes.filter(func(n: Dictionary) -> bool: return n["part"] == "melody").map(func(n: Dictionary) -> float: return n["beat"] * 2.0)
			== [0.0, 3.0, 15.0, 16.0, 19.0, 31.0], "the tune, twice")
		for i in range(1, notes.size()):
			check(notes[i]["t"] >= notes[i - 1]["t"], "sorted")
		band.songs.remove(song["id"])


func t_long() -> void:
	fresh()
	var song := song_of({"melody": [[0, 0], [20, 3]]}, "sunny", 1, true)
	var who := [player("A", "violin")]
	check(Songwriter.build(who, song, 1).map(func(n: Dictionary) -> float: return n["beat"]) == [0.0, 10.0], "a long song fills the phrase")
	band.songs.set_long(song, false)
	check(Songwriter.build(who, song, 1).map(func(n: Dictionary) -> float: return n["beat"]) == [0.0, 8.0], "short again: only the first half, twice")
	band.songs.set_long(song, true)
	check(Songbook.has_note(song, "melody", 20, 3), "the second half was not lost")


func t_ringing() -> void:
	fresh()
	var song := song_of({"melody": [[0, 0], [0, 4], [2, 1], [8, 2], [15, 3]]})
	var steps := Songwriter.plain(song, {"melody": "violin"}).map(func(n: Dictionary) -> int: return roundi(n["len"] / Arranger.BEAT * 2.0))
	check(steps == [2, 2, 4, 4, 1], "until the next note, or two beats: %s" % [steps])
	# As much at once as fits into the grid.
	var full := song_of({}, "sunny", 2, true)
	for s in 32:
		for r in 3:
			band.songs.set_note(full, "melody", s, r * 3, true)
		band.songs.set_note(full, "bass", s, s % 7, true)
		for r in 4:
			band.songs.set_note(full, "drum", s, r, true)
	var notes := Songwriter.build([player("A", "violin"), player("B", "synthesizer"), player("C", "drum")], full, 1)
	for n in notes:
		var now := notes.filter(func(o: Dictionary) -> bool: return o["t"] <= n["t"] and o["t"] + Arranger.rings(o) > n["t"]).size()
		check(now <= Music.VOICES, "%d voices" % now)


func t_who_plays() -> void:
	var all := ["melody", "bass", "drum"]
	var cast := func(items: Array, lines: Array, empty: Array = []) -> Array:
		return Songwriter.cast(items.map(func(i: String) -> Dictionary: return player("P" + i, i)), lines, empty)
	check(cast.call(["violin", "electric_guitar", "drum", "bell"], all) == ["melody", "bass", "beat", ""], "one for each line")
	check(cast.call(["guitar", "horn"], all) == ["melody", "bass"], "the horn takes over when the guitar is needed for the tune")
	check(cast.call(["violin", "", "tambourine"], all) == ["melody", "", ""], "nobody adds what is not written")
	check(cast.call(["drum", "violin"], ["melody"]) == ["", "melody"], "only the lines there are")
	check(cast.call(["violin", "synthesizer"], all, ["bass"]) == ["melody", ""], "a line left open for someone who died")
	check(cast.call(["violin"], ["melody"], ["melody"]) == ["melody"], "unless it is all there is")
	var turns := [player("A", "violin", 9.0), player("B", "violin", 3.0).merged({"idle": true})]
	check(Songwriter.cast(turns, ["melody"]) == ["", "melody"], "who had nothing to do is next")


func t_silent_lines() -> void:
	fresh()
	var song := song_of({"melody": [[0, 0]], "bass": [[0, 0]], "drum": [[0, 0]]})
	var parts := func(items: Array) -> Array:
		var seen := {}
		for n in Songwriter.build(items.map(func(i: String) -> Dictionary: return player("P" + i, i)), song, 1):
			seen[n["part"]] = true
		var out := seen.keys()
		out.sort()
		return out
	check(parts.call(["violin", "piano", "drum"]) == ["bass", "beat", "melody"], "all three")
	check(parts.call(["violin", "piano"]) == ["bass", "melody"], "no drum, no beat")
	check(parts.call(["violin", "drum", ""]) == ["beat", "melody"], "no bass")
	check(parts.call(["drum"]) == ["beat"], "no tune")
	check(parts.call(["cymbal", ""]).is_empty(), "nothing at all")


# ---------------------------------------------------------------- the band and the workshop's sound

func t_choosing() -> void:
	var b := fresh(["violin"])
	var songs: Songbook = band.songs
	check(songs.all() == [-1], "only the evening tune")
	var a := song_of({"melody": [[0, 0]]})
	songs.create()
	check(songs.all() == [-1, a["id"]], "a song counts once it has a note")
	check(songs.choose(band.IN_TURN, 0) == a["id"], "a new one comes first")
	songs.played(a["id"])
	check(range(4).map(func(i: int) -> int: return songs.choose(band.IN_TURN, i)) == [-1, a["id"], -1, a["id"]], "then all in turn")
	check(songs.choose(-1, 1) == -1 and songs.choose(a["id"], 0) == a["id"] and songs.choose(999, 0) == -1, "or the one that was chosen")
	for text in ["Evening tune", a["name"], "all in turn"]:
		band.do_action(b, "band_tune")
		check(band.describe(b).contains("Tune: %s." % text), "on the card: " + text)


func t_evening() -> void:
	fresh(["violin", "drum", "", ""])
	var song := song_of({"melody": [[0, 0], [4, 2], [8, 4]], "bass": [[0, 0]], "drum": [[0, 0], [8, 3]]}, "sunny", 2)
	band.songs.rename(song, "Test Song")
	check(band.sessions.start("called"), "they come")
	check(until(func() -> bool: return band.sessions.playing(), 30) and band.sessions.now["tune"] == song["id"], "and play the new song")
	check(song["played"] == 1, "which is not new any more")
	var got: Array = audio._session
	check(not got.is_empty() and got.all(func(n: Dictionary) -> bool: return n["part"] in ["melody", "beat"]), "the tune and the beat reach the audio, no bass")
	check(got.filter(func(n: Dictionary) -> bool: return n["part"] == "melody").map(func(n: Dictionary) -> int: return n["midi"]) == [60, 64, 69, 60, 64, 69], "with its notes: %s" % [pitches(got)])
	check(is_equal_approx(band.sessions.now["next"] - band.sessions.now["from"], Arranger.PHRASE * Arranger.BEAT * 0.8), "a fast phrase is shorter")
	check(band.describe(band.best_spot()).contains("Tune: Test Song."), "the card says what")
	check(Sim.sys("events").lines.any(func(l: Dictionary) -> bool: return l["text"].contains("played \"Test Song\":")), "so does the journal")
	var n: int = audio.notes_started
	check(until(func() -> bool: return not band.sessions.on(), 60) and audio.notes_started > n, "to the end")


func t_deleted() -> void:
	var b := fresh(["violin", "drum", "guitar"])
	var song := song_of({"melody": [[0, 0], [4, 2]]})
	b.data["tune"] = song["id"]
	var free := func() -> bool: return crew.astronauts.all(func(a: Object) -> bool: return a.job.get("kind", "") != "session" and a.pose == "")
	band.sessions.start("called")
	until(func() -> bool: return band.sessions.playing(), 30)
	check(band.sessions.now["tune"] == song["id"] and audio.session_waiting() > 0, "the band plays it")
	band.songs.remove(song["id"])
	check(not band.sessions.on() and audio.session_waiting() == 0 and free.call(), "deleted: the evening is over and everybody free")
	check(not b.data.has("tune"), "the circle forgets it")
	Sim.step(50)
	# On the way to the circle: they play something else.
	Sim.time += band.sessions.COOLDOWN
	song = song_of({"melody": [[0, 0]]})
	check(band.sessions.start("called") and band.sessions.now["tune"] == song["id"], "another one")
	band.songs.remove(song["id"])
	check(until(func() -> bool: return band.sessions.playing(), 30) and band.sessions.now["tune"] == -1, "gone before it began: the evening tune")
	band.sessions.finish(false)
	# Emptied in the middle.
	Sim.time += band.sessions.COOLDOWN
	song = song_of({"melody": [[0, 0]]})
	band.sessions.start("called")
	until(func() -> bool: return band.sessions.playing(), 30)
	band.songs.set_note(song, "melody", 0, 0, false)
	check(until(func() -> bool: return band.sessions.now.get("phrase", 0) == 1, 20) and audio._session.size() > 4, "an emptied song leaves the evening tune")
	check(until(func() -> bool: return not band.sessions.on(), 60), "to the end")


func t_preview() -> void:
	fresh(["guitar"])
	Sim.set_speed(0)
	var song := song_of({"melody": [[0, 0], [8, 2]], "drum": [[4, 0]]})
	var items: Dictionary = band.songs.items_for(song)
	check(items == {"melody": "guitar", "bass": "electric_piano", "drum": "drum"}, "their own instruments, others stand in: %s" % items)
	check(band.songs.player_of(song, "melody")["name"] == "T0" and band.songs.player_of(song, "drum").is_empty(), "who can play it")
	var n: int = audio.notes_started
	check(band.preview.start(Songwriter.plain(song, items), Songwriter.seconds(song)), "it starts")
	var go := func(seconds: float) -> void:
		for i in roundi(seconds * 50):
			band.preview.advance(0.02)
			audio._advance(0.02)
	go.call(Songwriter.seconds(song) + 0.1)
	check(audio.notes_started == n + 3, "once round in a paused game: %d" % (audio.notes_started - n))
	go.call(Songwriter.seconds(song) * 2.0)
	check(audio.notes_started == n + 9, "and round again: %d" % (audio.notes_started - n))
	# A note put in ahead of the play line is heard in the same round, one behind it is not.
	go.call(0.2)
	n = audio.notes_started
	band.songs.set_note(song, "melody", 6, 1, true)
	band.songs.set_note(song, "melody", 1, 1, true)
	band.preview.clock = Arranger.BEAT
	band.preview.change(Songwriter.plain(song, items), Songwriter.seconds(song))
	go.call(Songwriter.seconds(song) - Arranger.BEAT - 0.3)
	check(audio.notes_started == n + 3, "changed while it plays: %d" % (audio.notes_started - n))
	band.preview.stop()
	check(audio.session_waiting() == 0, "stopped")
	audio.set_muted(true)
	check(not band.preview.start(Songwriter.plain(song, items), 1.0) and band.preview.block().contains("sound is off"), "says why when the sound is off")
	audio.set_muted(false)
	Sim.set_speed(1)


## What the band plays itself still stops in a paused game.
func t_no_other_music() -> void:
	fresh(["violin", "drum"])
	band.sessions.start("called")
	until(func() -> bool: return band.sessions.playing(), 30)
	Sim.set_speed(0)
	audio._advance(0.1)
	check(audio.session_waiting() == 0, "silence")
	Sim.set_speed(1)
	band.sessions.finish(false)


# ---------------------------------------------------------------- on the screen

func frames(n: int = 3) -> void:
	for i in n:
		await main.get_tree().process_frame


func words(n: Node) -> String:
	var s := ""
	if n is Label or n is Button:
		s += n.text + " "
	for c in n.get_children():
		s += words(c)
	return s


func page() -> Control:
	return main.hud.dialog._panel.get_child(0).get_child(0)


## Every button can be hit with a thumb, stays inside of the panel and lies on no other one.
func look_at_buttons(what: String) -> void:
	await frames()
	var all: Array = page().find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree())
	check(not all.is_empty(), "%s has buttons" % what)
	var screen := Rect2(Vector2.ZERO, main.hud.size)
	check(screen.encloses(main.hud.dialog._panel.get_global_rect()), "%s fits on the screen: %s in %s" % [what, main.hud.dialog._panel.get_global_rect(), screen])
	for b: Button in all:
		var r := b.get_global_rect()
		check(r.size.x >= 87.9 and r.size.y >= 87.9, "%s: '%s' is %s" % [what, words(b), r.size])
		for o: Button in all:
			check(o == b or not r.grow(-1.0).intersects(o.get_global_rect().grow(-1.0)), "%s: '%s' lies on '%s'" % [what, words(b), words(o)])


func t_page() -> void:
	var b := fresh(["violin"])
	var hud: Control = main.hud
	hud.close_dialog()
	hud.select_building(b)
	await frames()
	check(words(hud.card).contains("Songbook"), "a button on the card of the circle")
	hud.show_songbook()
	check(Sim.speed == 0, "the game waits")
	await look_at_buttons("the empty list")
	check(words(page()).contains("Evening tune") and words(page()).contains("New song"), "the list: " + words(page()))
	page().listen(-1)
	check(band.preview.playing and page().listening == -1, "a tune of the game")
	page().listen(-1)
	check(not band.preview.playing, "tapped again it stops")
	page().new_song()
	await look_at_buttons("the workshop")
	var shop: Control = page().workshop
	shop.toggle_play()
	check(not band.preview.playing and words(shop).contains("Tap the grid first"), "nothing to play yet")
	for n in [[0, 0], [4, 2], [8, 4]]:
		shop.tap(n[0], n[1])
	shop.tap(4, 2)
	var song: Dictionary = shop.song
	check(song["lines"]["melody"] == [[0, 0], [8, 4]], "tapped in and out: %s" % [song["lines"]["melody"]])
	shop.show_line("drum")
	shop.tap(0, 0)
	shop.choose_scale("blues")
	shop.choose_tempo(2)
	shop.choose_long(true)
	check(song["scale"] == "blues" and song["tempo"] == 2 and song["steps"] == 32 and song["lines"]["drum"] == [[0, 0]], "all of it lands in the song")
	await look_at_buttons("the long workshop")
	check(shop.grid.size.x > shop._scroll.size.x * 1.9, "a long song is scrolled")
	shop.toggle_play()
	check(band.preview.playing, "it plays")
	await frames(20)
	check(shop.grid._head.visible or band.preview.clock < 0.0, "with a play line")
	page().ask_name(song["id"], true)
	check(not band.preview.playing, "silence on the next page")
	await look_at_buttons("the name")
	var was: String = page()._entry.text
	page()._suggest()
	check(page()._entry.text != was, "another name")
	page()._entry.text = "Mine"
	page().get_child(3).pressed.emit()
	await frames()
	check(song["name"] == "Mine" and page().mode == "song", "renamed")
	page().save()
	await look_at_buttons("the list")
	check(words(page()).contains("Mine"), "it is in the list")
	page().new_song()
	hud.close_dialog()
	await frames()
	check(band.songs.list.size() == 1 and Sim.speed == 1, "an empty song takes no slot, and the game goes on")
	hud.show_songbook(song["id"])
	check(page().mode == "song", "opened at once")
	page().ask_delete(song["id"])
	check(band.songs.list.size() == 1, "nothing is deleted before the question")
	await look_at_buttons("the question")
	page().get_child(3).pressed.emit()
	await frames()
	check(band.songs.list.is_empty() and page().mode == "list", "deleted")
	hud.show_menu()
	await frames()
	check(words(hud.dialog).contains("Songbook"), "an entry in the menu")
	hud.close_dialog()


func t_locked_page() -> void:
	fresh()
	Parts.pretend = {}
	var hud: Control = main.hud
	hud.show_songbook()
	page().new_song()
	await look_at_buttons("the locked workshop")
	var shop: Control = page().workshop
	shop.show_line("bass")
	shop.tap(0, 0)
	shop.choose_scale("wistful")
	check(words(shop).contains("Get it with tickets") and words(shop).contains("Wistful: get it with tickets."), "it says how to get them: " + words(shop))
	shop.choose_long(true)
	check(shop.song["lines"]["bass"].is_empty() and shop.song["scale"] == "sunny" and shop.song["steps"] == 16, "and none of it works")
	shop.show_line("melody")
	shop.tap(0, 0)
	page().show_list()
	page().new_song()
	page().workshop.tap(0, 0)
	page().show_list()
	page().new_song()
	check(band.songs.list.size() == 2 and page().mode == "list" and words(page()).contains("get a slot with tickets"), "no third song")
	hud.close_dialog()


## A finger on the grid: a tap puts a note where it is, a drag puts none.
func t_touch() -> void:
	fresh()
	var hud: Control = main.hud
	hud.show_songbook()
	page().new_song()
	await frames()
	var grid: Control = page().workshop.grid
	var finger := func(from: Vector2, to: Vector2) -> void:
		for down in [true, false]:
			var e := InputEventScreenTouch.new()
			e.position = hud.get_viewport().get_screen_transform() * (from if down else to)
			e.pressed = down
			Input.parse_input_event(e)
			Input.flush_buffered_events()
	var at: Vector2 = grid.global_position + grid.rect_of(5, 7).get_center()
	finger.call(at, at)
	await frames()
	check(page().workshop.song["lines"]["melody"] == [[5, 7]], "where it was tapped: %s" % [page().workshop.song["lines"]["melody"]])
	finger.call(at + Vector2(80, 0), at + Vector2(200, 0))
	await frames()
	check(page().workshop.song["lines"]["melody"].size() == 1, "a drag is not a tap")
	finger.call(at, at)
	await frames()
	check(page().workshop.song["lines"]["melody"].is_empty(), "and out again")
	hud.close_dialog()
