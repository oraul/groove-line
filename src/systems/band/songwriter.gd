extends RefCounted
## Makes a song of the player into the same kind of notes as the arranger writes, for the same players. Only what the
## player wrote is played: nobody adds a second voice, and who has no line sways until it is their turn.

const Music := preload("res://src/data/band_music.gd")
const Instruments := preload("res://src/data/instruments.gd")
const Arranger := preload("res://src/systems/band/arranger.gd")


static func stretch(song: Dictionary) -> float:
	return Music.TEMPOS[song["tempo"]][1]


## Seconds the song lasts once.
static func seconds(song: Dictionary) -> float:
	return int(song["steps"]) * Music.STEP_BEATS * Arranger.BEAT * stretch(song)


## The notes of a line that are inside the song.
static func notes_of(song: Dictionary, line: String) -> Array:
	return song["lines"][line].filter(func(n: Array) -> bool: return n[0] < song["steps"])


static func lines_of(song: Dictionary) -> Array:
	return Music.LINES.keys().filter(func(line: String) -> bool: return not notes_of(song, line).is_empty())


## The note of a row of the grid, before it is moved into the range of an instrument.
static func midi_of(scale: String, line: String, row: int) -> int:
	if line == "drum":
		return Music.DRUMS[row][2]
	var s: Dictionary = Music.SCALES[scale]
	var steps: Array = s["steps"]
	return int(s["root" if line == "melody" else "low"]) + row / steps.size() * 12 + int(steps[row % steps.size()])


## Who plays which of `lines`, as the parts of the arranger. `empty`: parts left open for someone who is missed.
static func cast(players: Array, lines: Array, empty: Array = []) -> Array:
	var used: Array = lines.map(func(l: String) -> String: return Music.PART_OF[l])
	var open: Array = used.filter(func(p: String) -> bool: return not empty.has(p))
	# With nothing else left to play, the song matters more than the gap.
	if open.is_empty():
		open = used
	var closed: Array = Arranger.ORDER.filter(func(p: String) -> bool: return not open.has(p))
	var out := Arranger.parts(players, closed)
	for i in players.size():
		if not open.has(out[i]):
			out[i] = ""
	# Whoever was moved to the melody may have left a line that someone else can play.
	for part in open:
		if not out.has(part):
			for i in Arranger._best_first(players):
				if out[i] == "" and Instruments.of(players[i]["item"])["parts"].has(part):
					out[i] = part
					break
	return out


## One phrase of a song for the band, as from Arranger.build.
static func build(players: Array, song: Dictionary, roll: int, empty: Array = []) -> Array:
	var who := cast(players, lines_of(song), empty)
	var out: Array = []
	for i in players.size():
		if who[i] != "":
			for turn in Music.LONG / int(song["steps"]):
				_line(out, players[i]["item"], i, Music.PART_OF.find_key(who[i]), song, turn * int(song["steps"]))
	return Arranger.perform(out, players, roll, stretch(song), false)


## The song once, exactly as written. `items`: line -> the instrument it is heard on.
static func plain(song: Dictionary, items: Dictionary) -> Array:
	var out: Array = []
	var players: Array = []
	for line in lines_of(song):
		_line(out, items[line], players.size(), line, song, 0)
		players.append({"item": items[line]})
	return Arranger.perform(out, players, 0, stretch(song), false, true)


## A single note of the grid, to be heard at once.
static func one(song: Dictionary, line: String, row: int, item: String) -> Array:
	var alone: Dictionary = song.merged({"lines": {"melody": [], "bass": [], "drum": []}.merged({line: [[0, row]]}, true)}, true)
	return plain(alone, {line: item})


static func _line(out: Array, item: String, who: int, line: String, song: Dictionary, from: int) -> void:
	var it := Instruments.of(item)
	var part: String = Music.PART_OF[line]
	var notes := notes_of(song, line)
	var shift := 0
	if line == "melody":
		# By the whole grid, not by the notes there are, so that a new note never moves the others.
		shift = Arranger.octave([[midi_of(song["scale"], line, 0), 1], [midi_of(song["scale"], line, Music.MELODY_ROWS - 1), 1]], it)
	for i in notes.size():
		var step: int = notes[i][0]
		var row: int = notes[i][1]
		var beat := (from + step) * Music.STEP_BEATS
		var bar := int(beat / 4.0)
		if line == "drum":
			Arranger._note(out, who, Music.DRUMS[row][1], part, bar, beat - bar * 4.0, midi_of("", line, row), 0.5)
			continue
		var ring := Music.RING_STEPS
		for n in notes:
			if n[0] != step:
				ring = mini(ring, posmod(n[0] - step, int(song["steps"])))
		var note := Arranger._note(out, who, it["inst"], part, bar, beat - bar * 4.0, midi_of(song["scale"], line, row) + shift, ring * Music.STEP_BEATS)
		# Of notes together the highest is the tune; the others go first when it gets too much.
		if i + 1 < notes.size() and notes[i + 1][0] == step:
			note["rank"] = "second"
