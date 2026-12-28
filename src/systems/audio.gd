extends Node
## Sound: short effects, the elevator's music, the sound of the place on the screen (audio/beds.gd) and the
## soft notes of working machines (audio/patter.gd).
##
## Everything is a small sample played through ordinary AudioStreamPlayers, because the web build has no
## threads to make sound on the fly. On the web nothing is played before the first touch: the browser
## holds sound back until then, and would let go of everything at once.
##
## The music has its own clock, so it keeps its speed when the game is paused or sped up.

const Score := preload("res://src/systems/audio/score.gd")
const Beds := preload("res://src/systems/audio/beds.gd")
const Patter := preload("res://src/systems/audio/patter.gd")
const DIR := "res://assets/audio/"
const CONFIG := "user://audio.cfg"
## db: loudness; gap: seconds before the same sound may play again; vary: random change of pitch.
const SFX := {
	"place": {"db": -11.0, "gap": 0.09, "vary": 0.05},
	"build_done": {"db": -15.0, "gap": 0.35, "vary": 0.02},
	"remove": {"db": -13.0, "gap": 0.09, "vary": 0.05},
	"tap": {"db": -17.0, "gap": 0.05, "vary": 0.03},
	"error": {"db": -13.0, "gap": 0.25, "vary": 0.0},
	"milestone": {"db": -10.0, "gap": 1.0, "vary": 0.0},
	"alert": {"db": -13.0, "gap": 4.0, "vary": 0.0},
	"collapse": {"db": -9.0, "gap": 1.0, "vary": 0.0},
	"arrive": {"db": -11.0, "gap": 2.0, "vary": 0.0},
	"scan": {"db": -15.0, "gap": 1.0, "vary": 0.0},
	"ship": {"db": -11.0, "gap": 2.0, "vary": 0.0},
	"launch": {"db": -9.0, "gap": 2.0, "vary": 0.0},
	"cheer": {"db": -19.0, "gap": 2.0, "vary": 0.05},
	"storm": {"db": -13.0, "gap": 1.5, "vary": 0.12},
	"thunder": {"db": -10.0, "gap": 1.0, "vary": 0.15},
	"meteor": {"db": -8.0, "gap": 0.5, "vary": 0.1},
	"radio": {"db": -18.0, "gap": 1.0, "vary": 0.0},
	"discover": {"db": -12.0, "gap": 1.0, "vary": 0.0},
	"event": {"db": -12.0, "gap": 1.0, "vary": 0.0},
}
const MUSIC_VOICES := 16
const SFX_VOICES := 6
## The music waits for the lift-off sound.
const LEAD_IN := 0.7
## Seconds a note takes to die away once its time is up.
const RELEASE := 0.12


class Voice extends RefCounted:
	var player: AudioStreamPlayer
	## Seconds until the note is let go; below zero it is fading. Meaningless when not busy.
	var left: float = 0.0
	var db: float = 0.0
	var busy: bool = false


## Counters for tests and tuning.
var notes_started: int = 0
var sfx_started: int = 0
## Notes that had to cut off another one that was still meant to sound.
var notes_stolen: int = 0
## The last effect that was started.
var last_sfx: String = ""
## Elevator entry whose music was started last, or -1.
var phrase: int = -1
## Tests set this to move the music with Sim.step instead of with real time.
var by_tick: bool = false
var config_path: String = CONFIG
## How loud the crew's band is from here, 0..1. The band system keeps it up to date while it plays.
var session_near: float = 1.0
## Working machines on the screen play soft notes. Change it through set_factory_music, which stores it.
var factory_music: bool = true
var beds := Beds.new(self)
var patter := Patter.new(self)

var _streams: Dictionary = {}
var _voices: Array[Voice] = []
var _sfx_voices: Array[Voice] = []
var _factory_voices: Array[Voice] = []
var _queue: Array = []
var _next: int = 0
var _clock: float = 0.0
## What the crew's band plays, beside the elevator's music and always behind it.
var _session: Array = []
var _session_next: int = 0
var _session_clock: float = 0.0
## Goes on while the game is paused: the player listens to a song they are writing.
var _session_paused_too: bool = false
var _muted: bool = false
## False until the browser allows sound.
var _awake: bool = true
## Without a screen (tests) everything runs but the players are not started: a sample still playing when
## the program quits is reported as a leak.
var _deaf: bool = false
## Seconds since the start, for the gaps between effects.
var _now: float = 0.0
var _last: Dictionary = {}
## Set while a world is being made or read in, so its buildings stay silent.
var _quiet: bool = true
## Ids of blueprints, to notice when one is finished.
var _blueprints: Dictionary = {}
var _down: int = 0
var _dead: int = 0


func _ready() -> void:
	_awake = not OS.has_feature("web")
	_deaf = DisplayServer.get_name() == "headless"
	for key in SFX:
		_load("sfx_" + key)
	for key in Score.INSTRUMENTS:
		_load(key)
	for k in Beds.LAYERS:
		if not _streams.has(Beds.LAYERS[k]["sample"]):
			_load(Beds.LAYERS[k]["sample"])
	_load("block")
	for i in MUSIC_VOICES:
		_voices.append(_make_voice())
	for i in SFX_VOICES:
		_sfx_voices.append(_make_voice())
	for i in Patter.VOICES:
		_factory_voices.append(_make_voice())
	beds.prepare()
	var cfg := ConfigFile.new()
	if cfg.load(config_path) == OK:
		_muted = bool(cfg.get_value("audio", "muted", false))
		factory_music = bool(cfg.get_value("audio", "factory_music", true))

	World.world_reset.connect(_on_reset)
	World.world_loaded.connect(_on_loaded)
	World.building_added.connect(_on_added)
	World.building_changed.connect(_on_changed)
	World.building_removed.connect(_on_removed)
	World.alert.connect(_on_alert)
	# These are loaded before this system, when they exist at all.
	_listen("progress", "milestone_bought", func(_id: String) -> void: sfx("milestone"))
	_listen("progress", "section_built", func(_i: int) -> void: sfx("milestone"))
	_listen("progress", "shipment_sent", func(_i: int) -> void: sfx("ship"))
	_listen("progress", "cabin_sent", func(_i: int, _part: int, _parts: int) -> void: sfx("ship"))
	_listen("progress", "small_sent", func(_item: String, _n: int) -> void: sfx("ship"))
	_listen("progress", "game_won", _on_won)
	_listen("crew", "astronaut_arrived", func(_a: Object) -> void: sfx("arrive"))
	_listen("crew", "astronaut_died", func(_a: Object) -> void: sfx("collapse"))
	_listen("explore", "deposits_found", _on_found)


func _load(key: String) -> void:
	var path := DIR + key + ".wav"
	if ResourceLoader.exists(path):
		_streams[key] = load(path)
	else:
		push_warning("Missing sound: " + path)


func _make_voice() -> Voice:
	var v := Voice.new()
	v.player = AudioStreamPlayer.new()
	add_child(v.player)
	return v


func _listen(sys_name: String, signal_name: String, to: Callable) -> void:
	var s := Sim.sys(sys_name)
	if s != null and s.has_signal(signal_name):
		s.connect(signal_name, to)


# ---------------------------------------------------------------- what others call

## Plays a short effect; see SFX for the names. Too many at once are dropped.
func sfx(sound: String) -> void:
	var s := stream_for(sound)
	if s == null or _muted or not _awake or _quiet:
		return
	var def: Dictionary = SFX[sound]
	if _now - float(_last.get(sound, -100.0)) < float(def["gap"]):
		return
	for v in _sfx_voices:
		if v.busy:
			continue
		_last[sound] = _now
		var vary := float(def["vary"])
		_start(v, s, float(def["db"]), randf_range(1.0 - vary, 1.0 + vary), INF)
		sfx_started += 1
		last_sfx = sound
		return


## The sample behind an effect, or null.
func stream_for(sound: String) -> AudioStream:
	return _streams.get("sfx_" + sound) if SFX.has(sound) else null


## Plays the music for an elevator shipment, or for load `part` of `parts`. It replaces whatever music was playing.
func play_phrase(section: int, part: int = 0, parts: int = 1) -> void:
	stop_music()
	if _muted or not _awake:
		return
	_queue = Score.part_of(section, Defs.elevator, part, parts)
	_next = 0
	_clock = -LEAD_IN
	phrase = section


## A few notes of one instrument, for a small cabin. They wait for music that is under way.
func play_own(item: String) -> void:
	_add_notes(Score.alone(item), LEAD_IN)


## Four notes for the first item of its kind, and for an instrument the tower's answer. `machine` is the recipe
## group that made it. They wait for music that is under way.
func play_first(item: String, machine: String = "") -> void:
	var other: String = Patter.SOUND.get(machine, Patter.PARTS)["inst"]
	_add_notes(Score.flourish(item, other if Score.INSTRUMENTS.has(other) and int(Score.INSTRUMENTS[other]["base"]) > 0 else "pluck"), 0.25)


func _add_notes(list: Array, lead: float) -> void:
	if _muted or not _awake or list.is_empty():
		return
	if notes_waiting() == 0:
		_queue = list
		_next = 0
		_clock = -lead
		return
	var after := 0.0
	for n in _queue:
		after = maxf(after, n["t"] + n["len"])
	for n in list:
		n["t"] += after
		_queue.append(n)


## Plays one phrase of the crew's band: notes as from Score.build, sorted. The elevator goes first. False when
## nothing will be heard. `at`: seconds into the phrase to start from. `paused_too`: also while the game is paused.
func play_session(notes: Array, at: float = -0.15, paused_too: bool = false) -> bool:
	if _muted or not _awake or notes_waiting() > 0:
		return false
	_session = notes
	_session_next = 0
	_session_clock = at
	_session_paused_too = paused_too
	return true


## The band stops; notes that have begun ring out.
func stop_session() -> void:
	_session = []
	_session_next = 0


func session_waiting() -> int:
	return _session.size() - _session_next


func stop_music() -> void:
	stop_session()
	_queue = []
	_next = 0
	for v in _voices:
		v.left = minf(v.left, 0.0)


## Notes still to come.
func notes_waiting() -> int:
	return _queue.size() - _next


func set_muted(on: bool) -> void:
	_muted = on
	if on:
		stop_music()
		for v in _voices + _sfx_voices + _factory_voices:
			v.player.stop()
			v.busy = false
		beds.stop()
		patter.clear()
	_store()


func set_factory_music(on: bool) -> void:
	factory_music = on
	patter.clear()
	_store()


func _store() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "muted", _muted)
	cfg.set_value("audio", "factory_music", factory_music)
	if cfg.save(config_path) != OK:
		push_warning("The sound setting could not be stored.")


func is_muted() -> bool:
	return _muted


# ---------------------------------------------------------------- playing

func _exit_tree() -> void:
	for v in _voices + _sfx_voices + _factory_voices:
		v.player.stop()
	beds.stop()


func _input(event: InputEvent) -> void:
	if not _awake and event.is_pressed():
		_awake = true


func tick(dt: float) -> void:
	_settle()
	if by_tick:
		_advance(dt)


func _process(delta: float) -> void:
	_settle()
	if not by_tick:
		# After a long hang the music goes on where it was instead of catching up.
		_advance(minf(delta, 0.1))


func _advance(dt: float) -> void:
	_now += dt
	for v in _voices:
		_age(v, dt)
	for v in _sfx_voices:
		_age(v, dt)
	_places(dt)
	_advance_session(dt)
	if _next >= _queue.size():
		return
	_clock += dt
	while _next < _queue.size() and float(_queue[_next]["t"]) <= _clock:
		_play_note(_queue[_next])
		_next += 1


func _advance_session(dt: float) -> void:
	if session_waiting() <= 0:
		return
	if Sim.speed == 0 and not _session_paused_too:
		stop_session()
		return
	_session_clock += dt
	while _session_next < _session.size() and float(_session[_session_next]["t"]) <= _session_clock:
		var n: Dictionary = _session[_session_next]
		_session_next += 1
		if session_near > 0.02:
			_play_note(n.merged({"db": float(n["db"]) + linear_to_db(session_near)}, true))


func _age(v: Voice, dt: float) -> void:
	if not v.busy:
		return
	v.left -= dt
	if v.left <= -RELEASE:
		v.player.stop()
		v.busy = false
	elif v.left < 0.0:
		v.player.volume_db = v.db + linear_to_db(1.0 + v.left / RELEASE)


func _play_note(n: Dictionary) -> void:
	var s: AudioStream = _streams.get(n["inst"])
	if s == null:
		return
	var base := int(Score.INSTRUMENTS[n["inst"]]["base"])
	var pitch := pow(2.0, (int(n["midi"]) - base) / 12.0) if base > 0 else 1.0
	# A free voice, else the one closest to its end.
	var pick := _voices[0]
	for v in _voices:
		if not v.busy:
			pick = v
			break
		if v.left < pick.left:
			pick = v
	if pick.busy and pick.left > 0.0:
		notes_stolen += 1
	_start(pick, s, float(n["db"]), pitch, float(n["len"]))
	notes_started += 1


func _start(v: Voice, s: AudioStream, db: float, pitch: float, seconds: float) -> void:
	v.busy = true
	v.db = db
	# The voice is free again when the sample runs out, even if the note is meant to be longer.
	v.left = minf(seconds, s.get_length() / pitch)
	v.player.stream = s
	v.player.volume_db = db
	v.player.pitch_scale = pitch
	if not _deaf:
		v.player.play()


## The place on the screen, and the machines at work there.
func _places(dt: float) -> void:
	if _muted or not _awake or Sim.main == null:
		return
	var view: WorldView = Sim.main.view
	beds.advance(dt, view)
	for v in _factory_voices:
		_age(v, dt)
	if view == null or not factory_music:
		return
	if notes_waiting() > 0:
		patter.follow(_clock)
	elif session_waiting() > 0:
		patter.follow(_session_clock)
	else:
		patter.advance(dt, beds.machines, Beds.closeness(view))


## One note of a machine; `sound` is an entry of Patter.SOUND.
func factory_note(sound: Dictionary, midi: int, louder: float) -> void:
	var s := sample(sound["inst"])
	if s == null:
		return
	for v in _factory_voices:
		if not v.busy:
			var base := 72 if sound["inst"] == "block" else int(Score.INSTRUMENTS[sound["inst"]]["base"])
			_start(v, s, float(sound["db"]) + louder + randf_range(-2.0, 1.0), pow(2.0, (midi - base) / 12.0), sound["len"])
			return


## A loaded sample by the name of its file, or null.
func sample(key: String) -> AudioStream:
	return _streams.get(key)


## Starts a player, unless nobody could hear it.
func start(p: AudioStreamPlayer) -> void:
	if not _deaf:
		p.play()


# ---------------------------------------------------------------- the world

## Making or reading a world happens within one frame; after it, sounds are allowed again.
func _settle() -> void:
	if _quiet:
		_quiet = false
		_count_crew()


func _on_reset() -> void:
	_quiet = true
	_blueprints.clear()
	_down = 0
	_dead = 0
	phrase = -1
	stop_music()
	patter.clear()
	beds.machines = []


func _on_loaded() -> void:
	_quiet = true
	for id in World.buildings:
		if not World.buildings[id].built:
			_blueprints[id] = true


func _on_added(b: Building) -> void:
	if not b.built:
		_blueprints[b.id] = true
	if _near(b.cell):
		sfx("place")


func _on_changed(b: Building) -> void:
	if b.built and _blueprints.erase(b.id) and _near(b.cell):
		# A building placed ready-made has only just made its placing sound.
		if _now - float(_last.get("place", -100.0)) > 0.05:
			sfx("build_done")


func _on_removed(b: Building) -> void:
	_blueprints.erase(b.id)
	if _near(b.cell):
		sfx("remove")


func _near(cell: Vector2i) -> bool:
	return Sim.main != null and Sim.main.view != null and Sim.main.view.is_cell_visible(Vector2(cell))


func _on_alert(kind: String, _text: String, _cell: Vector2i) -> void:
	match kind:
		"crew":
			var down := _down
			var dead := _dead
			_count_crew()
			if _dead > dead:
				return  # astronaut_died makes the sound
			sfx("collapse" if _down > down else "alert")
		"good":
			_count_crew()
		"stock", "line", "power":
			sfx("alert")


func _count_crew() -> void:
	_down = 0
	_dead = 0
	var crew := Sim.sys("crew")
	if crew == null:
		return
	for a in crew.astronauts:
		if not a.alive:
			_dead += 1
		elif a.state == "collapsed":
			_down += 1


func _on_found(_item: String, _cells: Array) -> void:
	sfx("scan")


func _on_won() -> void:
	# Normally the piece has played by now; after loading a game that was won but not told, it has not.
	if phrase != Score.FINAL:
		play_phrase(Score.FINAL)


# ---------------------------------------------------------------- saving

func save_state() -> Dictionary:
	return {"muted": _muted}


## The choice stored on this device is always the newer one; a save only decides where there is none.
func load_state(d: Dictionary) -> void:
	if not FileAccess.file_exists(config_path) and bool(d.get("muted", false)) != _muted:
		set_muted(bool(d.get("muted", false)))
