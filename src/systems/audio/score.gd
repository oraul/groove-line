extends RefCounted
## Turns the elevator phrases into a list of notes to play.
##
## Every phrase is 16 beats long over the same chords (C, A minor, F, G, four beats each), so any of them
## can sound together. The families follow the order of the elevator sections.

const Instruments := preload("res://src/data/instruments.gd")

const BEAT := 60.0 / 104.0
const PHRASE := 16.0
const FAMILIES := 5
const REHEARSAL := 5
const FINAL := 6
## How much quieter earlier sections are under a new one, in dB.
const UNDER := -7.0

## Samples in assets/audio. `base` is the note the sample holds (0: played as it is), `db` its place in the mix.
const INSTRUMENTS := {
	"bell": {"base": 79, "db": -13.0},
	"cymbal": {"base": 0, "db": -21.0},
	"tom": {"base": 48, "db": -9.0},
	"kick": {"base": 0, "db": -10.0},
	"snare": {"base": 0, "db": -19.0},
	"tambourine": {"base": 0, "db": -23.0},
	"pluck": {"base": 69, "db": -11.0},
	"violin": {"base": 76, "db": -18.0},
	"brass": {"base": 67, "db": -15.0},
	"epiano": {"base": 60, "db": -12.0},
	"synth": {"base": 60, "db": -20.0},
	"xylophone": {"base": 76, "db": -15.0},
	"harp": {"base": 72, "db": -13.0},
	"reed": {"base": 67, "db": -21.0},
	"sax": {"base": 67, "db": -17.0},
	"organ": {"base": 60, "db": -20.0},
}

## Which samples play when the first of an item is made, where it is not the one in instruments.gd. A second name is a
## sample without a pitch that joins in.
const VOICE_OF := {
	"cymbal": "bell cymbal", "tambourine": "tom tambourine", "drum_kit": "tom cymbal", "marching_set": "brass snare",
	"percussion_section": "bell cymbal", "strings_section": "violin", "brass_section": "brass", "electric_section": "synth",
}
## Beats after which the tower answers with a note of the instrument.
const ANSWER := 3.0


## Four rising notes, the last one held, in the voice of an item; then the tower answers with one long note, if it is
## an instrument. `other` is the voice of an item that has none of its own. Same form as build().
static func flourish(item: String, other: String = "pluck") -> Array:
	var out: Array = []
	var voices: PackedStringArray = String(VOICE_OF.get(item, Instruments.TABLE.get(item, {}).get("inst", other))).split(" ")
	var base := int(INSTRUMENTS[voices[0]]["base"])
	var root := base - base % 12
	for i in 4:
		var beats := 0.5 if i < 3 else 2.0
		_note(out, voices[0], root + [0, 4, 7, 12][i], i * 0.5, beats, 0.0)
		if voices.size() > 1 and (i == 0 or i == 3):
			_note(out, voices[1], 0, i * 0.5, beats, -2.0)
	for n in alone(item, true):
		n["t"] += ANSWER * BEAT
		out.append(n)
	return out


## Chords of the four bars as broken chords for the harp.
const HARP := [[60, 64, 67, 72], [69, 72, 76, 81], [65, 69, 72, 77], [67, 71, 74, 79]]


## One load of a shipment. The last load plays everything, the ones before it a piece each, one after the other.
static func part_of(index: int, elevator: Array, part: int, parts: int) -> Array:
	var all := build(index, elevator)
	if part >= parts - 1:
		return all
	var span := PHRASE * (2.0 if index == FINAL else 1.0) * BEAT / (parts - 1)
	var from := span * part - 0.001
	var out: Array = []
	for n in all:
		if n["t"] >= from and n["t"] < from + span:
			var own: Dictionary = n.duplicate()
			own["t"] = maxf(0.0, n["t"] - span * part)
			out.append(own)
	return out


## The few notes an instrument plays alone, or only the first of them, held.
static func alone(item: String, one: bool = false) -> Array:
	var out: Array = []
	var about: Dictionary = Instruments.TABLE.get(item, {})
	if about.is_empty():
		return out
	if one:
		_note(out, about["inst"], int(about["play"][0][0]), 0.0, 4.0, 2.0)
	else:
		_line(out, about["inst"], about["play"], 0.0, 1.0)
	return out


## Notes for a shipment, sorted by time: { t: seconds, inst: String, midi: int, db: float, len: seconds }.
## `elevator` is Defs.elevator.
static func build(index: int, elevator: Array) -> Array:
	var out: Array = []
	if index < 0 or index >= elevator.size():
		return out
	if index < FAMILIES:
		for f in index:
			_family(out, f, _phrase(elevator, f), 0.0, UNDER)
		_family(out, index, _phrase(elevator, index), 0.0, 0.0)
	elif index == REHEARSAL:
		_line(out, "bell", _phrase(elevator, 0), 0.0, -8.0)
		_line(out, "tom", _phrase(elevator, 1), 0.0, -8.0)
		_line(out, "violin", _phrase(elevator, REHEARSAL), 0.0, 1.0)
		_line(out, "brass", _phrase(elevator, 3), 0.0, -9.0)
		_line(out, "epiano", _phrase(elevator, 4), 0.0, -7.0)
	else:
		_final(out, elevator, _phrase(elevator, index))
		# So many players at once need some room.
		for n in out:
			n["db"] -= 2.5
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["t"] < b["t"])
	return out


## Everybody, twice. Strings carry the tune first, then brass and bells, and it closes on a C major chord.
static func _final(out: Array, elevator: Array, tune: Array) -> void:
	for turn in 2:
		var at := turn * PHRASE
		for f in FAMILIES:
			# Whoever has the tune leaves their own phrase out.
			if f == 2 + turn:
				continue
			_family(out, f, _phrase(elevator, f), at, -5.0)
		if turn == 0:
			_line(out, "violin", tune, at, 2.0)
			_line(out, "pluck", tune, at, -3.0, -12)
		else:
			_line(out, "brass", tune, at, 0.0, -12)
			_line(out, "bell", tune, at, -4.0)
			for beat in range(1, 15, 2):
				_note(out, "snare", 0, at + beat, 0.5, -2.0)
	# A drum roll into the last chord.
	for i in 8:
		_note(out, "snare", 0, PHRASE * 2.0 - 2.0 + i * 0.25, 0.25, -9.0 + i)
	var end := PHRASE * 2.0
	for n in [["kick", 0, 2.0], ["cymbal", 0, 4.0], ["tom", 48, 1.0], ["synth", 48, 3.0], ["synth", 55, 1.0], ["epiano", 60, 0.0],
			["epiano", 64, -1.0], ["brass", 67, 0.0], ["brass", 72, -1.0], ["violin", 76, 1.0], ["pluck", 72, 0.0], ["bell", 84, 0.0]]:
		_note(out, n[0], n[1], end, 4.0, n[2] - 3.0)


## A family's phrase with its accompaniment.
static func _family(out: Array, f: int, phrase: Array, at: float, db: float) -> void:
	match f:
		0:
			_line(out, "bell", phrase, at, db)
			_note(out, "cymbal", 0, at, 2.0, db)
			_note(out, "cymbal", 0, at + 8.0, 2.0, db - 3.0)
		1:
			_line(out, "tom", phrase, at, db)
			for beat in 16:
				if beat % 4 == 0 or beat % 8 == 6:
					_note(out, "kick", 0, at + beat, 1.0, db)
				if beat % 2 == 1:
					_note(out, "tambourine", 0, at + beat, 0.5, db)
				_note(out, "tambourine", 0, at + beat + 0.5, 0.5, db - 6.0)
		2:
			_line(out, "pluck", phrase, at, db)
			_line(out, "violin", phrase, at, db - 2.0)
			for bar in HARP.size():
				for i in 4:
					_note(out, "harp", HARP[bar][i], at + bar * 4.0 + i, 2.0, db - 6.0)
		3:
			_line(out, "brass", phrase, at, db)
			_line(out, "sax", phrase, at, db - 4.0)
			_bars(out, "reed", phrase, at, db - 3.0)
		4:
			_line(out, "epiano", phrase, at, db)
			_line(out, "xylophone", phrase, at, db - 4.0, 12)
			_bars(out, "organ", phrase, at, db - 4.0)
			# A held synth note under the first note of every bar.
			_bars(out, "synth", phrase, at, db)


## The note that begins each bar, held for the whole of it.
static func _bars(out: Array, inst: String, phrase: Array, at: float, db: float) -> void:
	var beat := 0.0
	for n in phrase:
		if is_zero_approx(fmod(beat, 4.0)):
			_note(out, inst, int(n[0]), at + beat, 4.0, db)
		beat += float(n[1])


static func _line(out: Array, inst: String, phrase: Array, at: float, db: float, shift: int = 0) -> void:
	var beat := at
	for n in phrase:
		_note(out, inst, int(n[0]) + shift, beat, float(n[1]), db)
		beat += float(n[1])


static func _note(out: Array, inst: String, midi: int, beat: float, beats: float, db: float) -> void:
	out.append({"t": beat * BEAT, "inst": inst, "midi": midi, "db": float(INSTRUMENTS[inst]["db"]) + db, "len": beats * BEAT})


static func _phrase(elevator: Array, i: int) -> Array:
	return elevator[i].get("phrase", []) if i < elevator.size() else []
