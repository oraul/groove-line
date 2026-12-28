extends RefCounted
## The songs the player writes, and which one the band plays next. A song is plain data and saved with the band:
##   {id, name, scale: key of Music.SCALES, tempo: index into Music.TEMPOS, steps: 16 | 32, played,
##    lines: {"melody" | "bass" | "drum": [[step, row], ...] in order}}
## Rows count from the bottom of the grid. Change a song only through the functions here: they refuse what is locked.

const Music := preload("res://src/data/band_music.gd")
const Parts := preload("res://src/systems/band/parts.gd")
const Songwriter := preload("res://src/systems/band/songwriter.gd")
const Owners := preload("res://src/systems/band/owners.gd")
## Far above the numbers of the tunes that come with the game. An id is never used twice.
const FIRST_ID := 100
const NAME_LENGTH := 22

var band: Node
var list: Array = []
var next_id: int = FIRST_ID


func _init(owner: Node) -> void:
	band = owner


func clear() -> void:
	list.clear()
	next_id = FIRST_ID


## The song with this id, or {}.
func find(id: int) -> Dictionary:
	for s in list:
		if s["id"] == id:
			return s
	return {}


# ---------------------------------------------------------------- making and losing songs

func can_add() -> bool:
	return list.size() < Parts.slots()


## A new empty song, or {} when every slot is taken.
func create() -> Dictionary:
	if not can_add():
		return {}
	var song := {"id": next_id, "name": Music.song_name(World.seed_value % 40 + next_id - FIRST_ID), "scale": "sunny", "tempo": 1,
		"steps": Music.SHORT, "played": 0, "lines": {"melody": [], "bass": [], "drum": []}}
	next_id += 1
	list.append(song)
	return song


## Takes a song out of the book. If the band is playing it, the evening ends with it.
func remove(id: int) -> void:
	var song := find(id)
	if song.is_empty():
		return
	list.erase(song)
	for b: Building in band.spots.values():
		if int(b.data.get("tune", band.IN_TURN)) == id:
			b.data.erase("tune")
	var sessions: Object = band.sessions
	if sessions.on() and int(sessions.now["tune"]) == id:
		if sessions.playing():
			sessions.finish(true)
		else:
			sessions.now["tune"] = choose(band.IN_TURN, sessions.number)


## False when nothing is left of the name.
func rename(song: Dictionary, text: String) -> bool:
	var clean := ""
	for c in text:
		clean += "" if c in "[]{}\"" else (" " if c.unicode_at(0) < 32 else c)
	clean = clean.strip_edges().left(NAME_LENGTH).strip_edges()
	if clean == "":
		return false
	song["name"] = clean
	return true


# ---------------------------------------------------------------- writing

static func rows(line: String) -> int:
	return Music.MELODY_ROWS if line == "melody" else (Music.BASS_ROWS if line == "bass" else Music.DRUMS.size())


static func has_note(song: Dictionary, line: String, step: int, row: int) -> bool:
	return song["lines"][line].has([step, row])


## Puts a note into the grid or takes it out. Returns why not, or "".
func set_note(song: Dictionary, line: String, step: int, row: int, on: bool) -> String:
	if not Parts.has(line):
		return "Get the %s line with tickets." % String(Music.LINES[line]).to_lower()
	if step < 0 or step >= int(song["steps"]) or row < 0 or row >= rows(line):
		return "There is no room for it there."
	var notes: Array = song["lines"][line]
	if has_note(song, line, step, row) == on:
		return ""
	if not on:
		notes.erase([step, row])
		return ""
	var beside := notes.filter(func(n: Array) -> bool: return n[0] == step)
	if line == "bass":
		# One bass note at a time: the new one takes the place of the other.
		for n in beside:
			notes.erase(n)
	elif line == "melody" and beside.size() >= Music.TOGETHER:
		return "%d notes at once are enough." % Music.TOGETHER
	notes.append([step, row])
	notes.sort()
	return ""


func set_scale(song: Dictionary, scale: String) -> bool:
	if not Music.SCALES.has(scale) or not Parts.has(scale):
		return false
	song["scale"] = scale
	return true


func set_tempo(song: Dictionary, tempo: int) -> void:
	song["tempo"] = clampi(tempo, 0, Music.TEMPOS.size() - 1)


## Notes in the second half of a song made short again are kept, but not played.
func set_long(song: Dictionary, on: bool) -> bool:
	if on and not Parts.long_songs():
		return false
	song["steps"] = Music.LONG if on else Music.SHORT
	return true


# ---------------------------------------------------------------- what the band plays

## Everything the band can play: the tunes of the game and the songs with at least one note.
func all() -> Array:
	return band.tunes() + list.filter(func(s: Dictionary) -> bool: return not Songwriter.lines_of(s).is_empty()).map(
		func(s: Dictionary) -> int: return s["id"])


## What to play at a circle where `wish` is chosen. In turn, but a song nobody has heard yet comes first.
func choose(wish: int, number: int) -> int:
	var can := all()
	if can.has(wish):
		return wish
	for id in can:
		if id >= FIRST_ID and int(find(id)["played"]) == 0:
			return id
	return can[number % can.size()]


func played(id: int) -> void:
	var song := find(id)
	if not song.is_empty():
		song["played"] += 1


## Who of the crew could play a line of a song when all come: {name, item}, or {}.
func player_of(song: Dictionary, line: String) -> Dictionary:
	var crew: Object = band.crew()
	if crew == null:
		return {}
	var who: Array = crew.astronauts.filter(func(a: Object) -> bool: return a.alive and Owners.item_of(a) != "").map(
		func(a: Object) -> Dictionary: return {"name": a.name, "item": Owners.item_of(a), "skill": a.music})
	var lines := Songwriter.lines_of(song)
	if not lines.has(line):
		lines.append(line)
	var i := Songwriter.cast(who, lines).find(Music.PART_OF[line])
	return who[i] if i >= 0 else {}


## The instrument each line is heard on in the workshop.
func items_for(song: Dictionary) -> Dictionary:
	var out := {}
	for line in Music.LINES:
		out[line] = player_of(song, line).get("item", Music.STAND_IN[line])
	return out


# ---------------------------------------------------------------- saving

func save() -> Dictionary:
	return {"next": next_id, "list": list.duplicate(true)}


func restore(d: Dictionary) -> void:
	clear()
	for s in d.get("list", []):
		var lines := {}
		for line in Music.LINES:
			lines[line] = []
			for n in s["lines"].get(line, []):
				if int(n[0]) >= 0 and int(n[0]) < Music.LONG and int(n[1]) >= 0 and int(n[1]) < rows(line):
					lines[line].append([int(n[0]), int(n[1])])
		list.append({"id": int(s["id"]), "name": String(s["name"]), "scale": s["scale"] if Music.SCALES.has(s["scale"]) else "sunny",
			"tempo": clampi(int(s["tempo"]), 0, Music.TEMPOS.size() - 1), "steps": Music.LONG if int(s["steps"]) > Music.SHORT else Music.SHORT,
			"played": int(s.get("played", 0)), "lines": lines})
		next_id = maxi(next_id, int(s["id"]) + 1)
	next_id = maxi(next_id, int(d.get("next", FIRST_ID)))
