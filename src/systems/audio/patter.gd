extends RefCounted
## The music of the factory: a machine on the screen that finishes a piece plays one soft note.
##
## The notes wait for the next sixteenth of the beat the elevator music uses, and all belong to the C major
## pentatonic scale, so whatever the machines do together sounds like one slow, loose tune. Each class of
## machine has its own sound and each kind of machine and recipe its own pitch. At most two notes start
## together and only a handful in a second. While the elevator plays, the factory is silent.

const Score := preload("res://src/systems/audio/score.gd")

const STEP := Score.BEAT / 4.0
const TOGETHER := 2
## Notes a second in the long run, and how many may come in one rush.
const RATE := 4.0
const RUSH := 5.0
## A note that had to wait longer than this is dropped.
const STALE := 0.45
const VOICES := 6

const METAL := {"inst": "tom", "notes": [48, 52, 55], "db": -27.0, "len": 0.3}
const PARTS := {"inst": "pluck", "notes": [60, 64, 67, 69, 72], "db": -29.0, "len": 0.35}
const WATER := {"inst": "epiano", "notes": [60, 64, 67, 72], "db": -31.0, "len": 0.4}
const TICK := {"inst": "block", "notes": [72, 76, 79, 67], "db": -31.0, "len": 0.2}
## By recipe group, else by class.
const SOUND := {
	"smelter": METAL, "foundry": METAL, "miner": TICK, "machine": PARTS,
	"purifier": WATER, "kitchen": WATER, "crop_dome": WATER, "greenhouse": WATER, "refinery": WATER,
	"bell_foundry": {"inst": "bell", "notes": [79, 84, 88], "db": -32.0, "len": 0.6},
	"drum_workshop": {"inst": "tom", "notes": [55, 57, 60], "db": -26.0, "len": 0.3},
	"luthier_bench": {"inst": "pluck", "notes": [76, 79, 81], "db": -29.0, "len": 0.5},
	"brass_workshop": {"inst": "brass", "notes": [67, 72, 76], "db": -34.0, "len": 0.22},
	"electronics_studio": {"inst": "synth", "notes": [60, 67, 72], "db": -36.0, "len": 0.25},
}

## Counters for tests.
var played: int = 0
var last_midi: int = 0

var _audio: Node
var _progress: Dictionary = {}     # building id -> progress seen last
var _waiting: Array = []           # [sound, midi, seconds waited]
var _grid: float = 0.0
var _credit: float = RUSH


func _init(owner: Node) -> void:
	_audio = owner


func clear() -> void:
	_waiting = []
	_progress.clear()


static func sound_of(b: Building) -> Dictionary:
	return SOUND.get(b.def.get("machine", ""), SOUND.get(b.def["class"], {}))


static func note_of(b: Building, sound: Dictionary) -> int:
	var notes: Array = sound["notes"]
	return notes[absi(hash(b.def_id + b.recipe + String(b.data.get("item", "")))) % notes.size()]


## `list` holds the working machines on the screen, `near` how loud the factory is from here (0..1).
func advance(dt: float, list: Array, near: float) -> void:
	_grid += dt
	_credit = minf(RUSH, _credit + RATE * dt)
	for w in _waiting:
		w[2] += dt
	var seen := {}
	for b: Building in list:
		var now := float(b.data.get("prog", 0.0))
		if now < float(_progress.get(b.id, now)):
			_done(b)
		seen[b.id] = now
	_progress = seen
	if _grid < STEP:
		return
	_grid = fposmod(_grid, STEP)
	_waiting = _waiting.filter(func(w: Array) -> bool: return w[2] <= STALE)
	var n := 0
	while n < TOGETHER and not _waiting.is_empty() and _credit >= 1.0:
		var w: Array = _waiting.pop_front()
		# Two of the same sound at once would only be louder.
		_waiting = _waiting.filter(func(o: Array) -> bool: return o[0] != w[0])
		_credit -= 1.0
		n += 1
		played += 1
		last_midi = w[1]
		_audio.factory_note(w[0], w[1], linear_to_db(near) - (0.0 if n == 1 else 3.0))


## Keeps the grid in step with the elevator music, whose clock is given.
func follow(clock: float) -> void:
	_grid = fposmod(clock, STEP)
	_waiting = []


func _done(b: Building) -> void:
	var sound := sound_of(b)
	if not sound.is_empty() and _waiting.size() < 8:
		_waiting.append([sound, note_of(b, sound), 0.0])
