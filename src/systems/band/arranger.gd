extends RefCounted
## Writes down what the crew's band plays: who takes which part, and every note of one phrase.
##
## A player is {name, item ("" claps), skill (0..10), friend: bool, rival: 0 | 1 | 2, idle: bool}. `idle`: there was
## no part left for them in the last phrase, so this time they choose first. `friend`: a friend plays
## along. `rival`: 1 for the first, 2 for the second of two rivals, who comes in late. The same players, tune
## and seed always give the same notes, and nothing here touches the dice of the simulation.

const Score := preload("res://src/systems/audio/score.gd")
const Music := preload("res://src/data/band_music.gd")
const Instruments := preload("res://src/data/instruments.gd")

const BEAT := Score.BEAT
const PHRASE := Score.PHRASE
## Dropped first when too much sounds at once.
const ORDER := ["shine", "second", "harmony", "chords", "beat", "bass", "melody"]


## The part of each player, in the order of `players` ("" for one who only sways). The best choose first.
## `empty`: parts left open on purpose, for someone who is missed.
static func parts(players: Array, empty: Array = []) -> Array:
	var out: Array = []
	out.resize(players.size())
	out.fill("")
	var by_skill := _best_first(players)
	var taken := {}
	for p in empty:
		taken[p] = true
	for i in by_skill:
		for part in Instruments.of(players[i]["item"])["parts"]:
			# Any number of hands may clap.
			if not taken.has(part) or players[i]["item"] == "":
				taken[part] = true
				out[i] = part
				break
	if not taken.has("melody"):
		for i in by_skill:
			if Instruments.of(players[i]["item"])["parts"].has("melody"):
				out[i] = "melody"
				break
	return out


static func _best_first(players: Array) -> Array:
	var order: Array = range(players.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		if players[a].get("idle", false) != players[b].get("idle", false):
			return players[a].get("idle", false)
		var d: float = players[a]["skill"] - players[b]["skill"]
		return a < b if is_zero_approx(d) else d > 0.0)
	return order


## Two bells and nothing else that carries a tune take turns, bar by bar.
static func _taking_turns(players: Array, who: Array) -> Array:
	var bells: Array = range(players.size()).filter(func(i: int) -> bool: return Instruments.of(players[i]["item"])["inst"] == "bell")
	var others := range(players.size()).any(func(i: int) -> bool: return who[i] != "" and players[i]["item"] != "" and not bells.has(i))
	return bells if bells.size() == 2 and not others else []


## All notes of one phrase, sorted by time: {t, inst, midi, db, len} as in audio/score.gd, and besides {who: index of
## the player, part, bar, beat: where the note belongs}. `stretch`: 2 for half the speed.
static func build(players: Array, tune: Array, roll: int, empty: Array = [], stretch: float = 1.0, plain: bool = false) -> Array:
	var who := parts(players, empty)
	var turns := _taking_turns(players, who)
	var out: Array = []
	for i in players.size():
		if turns.has(i):
			_melody(out, players[i], i, tune, plain, turns.find(i))
		elif who[i] != "":
			_part(out, players[i], i, who[i], tune, plain)
	return perform(out, players, roll, stretch)


## Gives the written notes their times, by how well each player plays, and leaves out what is too much at once.
## `slips` false: they may be late and miss a note, but never play a wrong one. `exact`: just as written.
static func perform(out: Array, players: Array, roll: int, stretch: float, slips: bool = true, exact: bool = false) -> Array:
	var soft := Music.MANY_DB if players.size() >= Music.MANY else 0.0
	var played: Array = []
	for i in players.size():
		var mine := out.filter(func(n: Dictionary) -> bool: return n["who"] == i)
		played.append_array(mine if exact else _perform(mine, players[i], roll, slips))
	for n in played:
		n["db"] += soft
		n["t"] = maxf(-0.15, n["t"] + n["beat"] * BEAT * stretch)
		n["len"] *= stretch
	played.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["who"] < b["who"] if is_equal_approx(a["t"], b["t"]) else a["t"] < b["t"])
	return _thin(played)


static func _part(out: Array, p: Dictionary, i: int, part: String, tune: Array, plain: bool) -> void:
	var it := Instruments.of(p["item"])
	var lv := 1 if plain else Music.level(p["skill"])
	match part:
		"melody": _melody(out, p, i, tune, plain)
		"harmony": _harmony(out, p, i, tune, lv)
		"bass", "chords":
			var bars: Array = (Music.BASS if part == "bass" else Music.STRUM)[lv - 1]
			# Broken chords sit an octave higher, clear of the bass.
			var up := 12 if part == "chords" and lv == 3 else 0
			for bar in 4:
				var second := false
				for e in bars:
					var n := _note(out, i, it["inst"], part, bar, e[0], Music.CHORDS[bar][e[1]] + up, e[2])
					if part == "chords" and lv < 3 and second:
						n["rank"] = "second"
					second = not second
		"beat":
			for bar in 4:
				for e in Music.BEAT[lv - 1]:
					_note(out, i, e[1], part, bar, e[0], 48 if e[1] == "tom" else 0, 0.5)
		"shine": _shine(out, p, i, it, lv)


static func _shine(out: Array, p: Dictionary, i: int, it: Dictionary, lv: int) -> void:
	if p["item"] == "":
		for bar in 4:
			for e in Music.SHAKE[lv - 1]:
				_note(out, i, it["inst"], "shine", bar, e[0], 0, 0.5)["db"] += Music.CLAP_DB
	elif it["inst"] == "cymbal":
		for b in Music.CRASH[lv - 1]:
			_note(out, i, "cymbal", "shine", b / 4, b % 4, 0, 2.0)
	elif it["inst"] == "bell":
		for bar in 4:
			for b in Music.RING[lv - 1]:
				_note(out, i, "bell", "shine", bar, b, Music.CHORDS[bar][2] + 24, 1.0)
	else:
		for bar in 4:
			for e in Music.SHAKE[lv - 1]:
				_note(out, i, it["inst"], "shine", bar, e[0], 0, 0.5)["db"] += e[1]


## `turn` 0 or 1 plays only every other bar.
static func _melody(out: Array, p: Dictionary, i: int, tune: Array, plain: bool, turn: int = -1) -> void:
	var it := Instruments.of(p["item"])
	var lv := 1 if plain else Music.level(p["skill"])
	var shift := octave(tune, it)
	var beat := 0.0
	var bar_done := -1
	for e in tune:
		var bar := int(beat / 4.0)
		var length := float(e[1])
		if bar > 3:
			break
		if turn < 0 or bar % 2 == turn:
			var at := beat - bar * 4.0
			var midi := int(e[0]) + shift
			if lv == 1:
				if bar != bar_done:
					_note(out, i, it["inst"], "melody", bar, at, midi, 4.0 - at)
			elif lv == 3 and length >= 2.0:
				_note(out, i, it["inst"], "melody", bar, at, midi, length - 0.5)
				_note(out, i, it["inst"], "melody", bar, at + length - 0.5, step(midi, 1), 0.5)
			else:
				_note(out, i, it["inst"], "melody", bar, at, midi, length)
		bar_done = bar
		beat += length


static func _harmony(out: Array, p: Dictionary, i: int, tune: Array, lv: int) -> void:
	var it := Instruments.of(p["item"])
	var shift := octave(tune, it)
	var beat := 0.0
	var bar_done := -1
	for e in tune:
		var bar := int(beat / 4.0)
		if bar > 3:
			break
		if lv > 1 or bar != bar_done:
			var length: float = e[1] if lv > 1 else 4.0 - (beat - bar * 4.0)
			_note(out, i, it["inst"], "harmony", bar, beat - bar * 4.0, under(int(e[0]) + shift, bar), length)
		bar_done = bar
		beat += float(e[1])


## Whole octaves that bring a tune into the range of an instrument, the same for all of its notes.
static func octave(tune: Array, it: Dictionary) -> int:
	var lo := 999
	var hi := 0
	for e in tune:
		lo = mini(lo, int(e[0]))
		hi = maxi(hi, int(e[0]))
	var best := 0
	var worst := 1 << 20
	for s in [0, -12, 12, -24, 24]:
		var out_of_range := maxi(0, hi + s - int(it.get("high", 127))) + maxi(0, int(it.get("low", 0)) - lo - s)
		if out_of_range < worst:
			best = s
			worst = out_of_range
	return best


## The nearest note of the bar's chord that is at least a minor third below.
static func under(midi: int, bar: int) -> int:
	var chord: Array = Music.CHORDS[bar].map(func(n: int) -> int: return n % 12)
	for n in range(midi - 3, midi - 15, -1):
		if chord.has(posmod(n, 12)):
			return n
	return midi - 12


## Up or down the C major scale.
static func step(midi: int, by: int) -> int:
	var n := midi + signi(by)
	while not Music.SCALE.has(posmod(n, 12)):
		n += signi(by)
	return n


static func _note(out: Array, who: int, inst: String, part: String, bar: int, beat: float, midi: int, beats: float) -> Dictionary:
	var n := {"t": 0.0, "inst": inst, "midi": midi, "db": float(Score.INSTRUMENTS[inst]["db"]) + float(Music.LOUD[part]),
		"len": beats * BEAT, "who": who, "part": part, "rank": part, "bar": bar, "beat": bar * 4.0 + beat}
	out.append(n)
	return n


# ---------------------------------------------------------------- how well they play it

static func spread(p: Dictionary) -> float:
	var s := lerpf(Music.SPREAD[0], Music.SPREAD[1], clampf(p["skill"] / 10.0, 0.0, 1.0))
	return s * (Music.FRIENDS if p.get("friend", false) else 1.0)


## Late, early, missing and wrong notes, from dice of their own.
static func _perform(notes: Array, p: Dictionary, roll: int, slips: bool) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([roll, p["name"]])
	# People are late in a way of their own, every evening the same.
	var habit := RandomNumberGenerator.new()
	habit.seed = hash(p["name"])
	var wide := spread(p)
	var late := habit.randf_range(0.0, 0.5) * wide
	var s: float = p["skill"]
	var miss := maxf(0.0, Music.MISSED[0] * (1.0 - s / Music.MISSED[1]))
	var wrong := maxf(0.0, Music.WRONG[0] * (1.0 - s / Music.WRONG[1]))
	var out: Array = []
	for n in notes:
		var off := clampf(rng.randfn(0.0, wide), -Music.SPREAD_TOP, Music.SPREAD_TOP) + late
		var skip := rng.randf() < miss
		var slip := rng.randf() < wrong
		var way := 1 if rng.randf() < 0.5 else -1
		if n["part"] == "beat":
			# Without a steady beat it would sound broken instead of charming.
			off *= 0.5
			skip = false
		if skip and not out.is_empty():
			continue
		if slips and slip and int(n["midi"]) > 0 and n["part"] != "beat":
			n["midi"] = step(n["midi"], way)
			n["slip"] = true
		n["t"] = clampf(off, -Music.SPREAD_TOP, Music.SPREAD_TOP)
		if int(p.get("rival", 0)) > 0:
			n["db"] += Music.RIVAL_LOUD
			if int(p["rival"]) == 2:
				n["t"] += Music.RIVAL_LATE
		out.append(n)
	return out


## Seconds a note is really heard: the sample may be shorter than the note.
const RINGS := {"bell": 1.2, "brass": 1.5, "cymbal": 0.45, "epiano": 0.9, "kick": 0.24, "pluck": 0.85, "snare": 0.2, "synth": 1.0,
	"tambourine": 0.18, "tom": 0.45, "violin": 1.1, "xylophone": 0.42, "harp": 1.0,
	"reed": 0.9, "sax": 0.9, "organ": 1.3}


static func rings(n: Dictionary) -> float:
	var base := int(Score.INSTRUMENTS[n["inst"]]["base"])
	var pitch := pow(2.0, (int(n["midi"]) - base) / 12.0) if base > 0 else 1.0
	return minf(n["len"], float(RINGS[n["inst"]]) / pitch)


## Leaves out the least important notes wherever more than VOICES would sound together.
static func _thin(notes: Array) -> Array:
	var out: Array = []
	var sounding: Array = []
	for n in notes:
		sounding = sounding.filter(func(o: Dictionary) -> bool: return o["t"] + rings(o) > n["t"])
		sounding.append(n)
		out.append(n)
		if sounding.size() > Music.VOICES:
			var least: Dictionary = n
			for o in sounding:
				if ORDER.find(o["rank"]) < ORDER.find(least["rank"]):
					least = o
			sounding.erase(least)
			out.erase(least)
	return out


## Four soft notes for someone who holds their instrument for the first time.
static func first_notes(item: String) -> Array:
	var it := Instruments.of(item)
	var out: Array = []
	var line: Array = [[72, 0.0], [76, 0.5], [79, 1.0], [84, 1.5]]
	var shift := octave([[72, 1], [84, 1]], it)
	for e in line:
		var inst: String = it["inst"]
		var midi := int(e[0]) + shift
		if it["parts"][0] == "beat":
			midi = 48 + int(e[1] * 4.0)
		out.append({"t": e[1] * BEAT, "inst": inst, "midi": midi, "db": float(Score.INSTRUMENTS[inst]["db"]) - 4.0, "len": BEAT})
	return out


## The notes as text, a line per player, for checking what cannot be heard here.
static func written(players: Array, notes: Array) -> String:
	var lines: Array = []
	for i in players.size():
		var bars := ["", "", "", ""]
		var part := ""
		for n in notes:
			if n["who"] == i:
				part = n["part"]
				bars[n["bar"]] += " %s@%s" % [n["inst"] if n["midi"] == 0 or part == "beat" else pitch_name(n["midi"]), str(n["beat"] - n["bar"] * 4.0)]
		lines.append("%s, %s, skill %.0f, %s:%s" % [players[i]["name"], players[i]["item"] if players[i]["item"] != "" else "claps",
			players[i]["skill"], part, " |".join(bars)])
	return "\n".join(lines)


static func pitch_name(midi: int) -> String:
	return ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"][midi % 12] + str(midi / 12 - 1)
