extends Node
## Sound: short effects, the elevator's music and a quiet wind.
##
## Everything is a small sample played through ordinary AudioStreamPlayers, because the web build has no
## threads to make sound on the fly. On the web nothing is played before the first touch: the browser
## holds sound back until then, and would let go of everything at once.
##
## The music has its own clock, so it keeps its speed when the game is paused or sped up.

const Score := preload("res://src/systems/audio/score.gd")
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
}
const MUSIC_VOICES := 16
const SFX_VOICES := 4
## The music waits for the lift-off sound.
const LEAD_IN := 0.7
## Seconds a note takes to die away once its time is up.
const RELEASE := 0.12
const WIND_DB := -32.0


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

var _streams: Dictionary = {}
var _voices: Array[Voice] = []
var _sfx_voices: Array[Voice] = []
var _wind: Array[AudioStreamPlayer] = []
var _wind_turn: int = 0
## Seconds until the next breath of wind.
var _wind_in: float = 0.0
var _wind_level: float = 0.0
var _queue: Array = []
var _next: int = 0
var _clock: float = 0.0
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
	_load("wind")
	for i in MUSIC_VOICES:
		_voices.append(_make_voice())
	for i in SFX_VOICES:
		_sfx_voices.append(_make_voice())
	for i in 3:
		var p := AudioStreamPlayer.new()
		p.stream = _streams.get("wind")
		add_child(p)
		_wind.append(p)
	var cfg := ConfigFile.new()
	if cfg.load(config_path) == OK:
		_muted = bool(cfg.get_value("audio", "muted", false))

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


## Plays the music for an elevator shipment. It replaces whatever music was playing.
func play_phrase(section: int) -> void:
	stop_music()
	if _muted or not _awake:
		return
	_queue = Score.build(section, Defs.elevator)
	_next = 0
	_clock = -LEAD_IN
	phrase = section


func stop_music() -> void:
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
		for v in _voices + _sfx_voices:
			v.player.stop()
			v.busy = false
		_stop_wind()
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "muted", on)
	if cfg.save(config_path) != OK:
		push_warning("The sound setting could not be stored.")


func is_muted() -> bool:
	return _muted


# ---------------------------------------------------------------- playing

func _exit_tree() -> void:
	for v in _voices + _sfx_voices:
		v.player.stop()
	_stop_wind()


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
	_blow(delta)


func _advance(dt: float) -> void:
	_now += dt
	for v in _voices:
		_age(v, dt)
	for v in _sfx_voices:
		_age(v, dt)
	if _next >= _queue.size():
		return
	_clock += dt
	while _next < _queue.size() and float(_queue[_next]["t"]) <= _clock:
		_play_note(_queue[_next])
		_next += 1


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


## Breaths of wind laid over each other, each a little different. A looped sample would not do: the web
## build restarts one from the page, which leaves a small gap.
func _blow(delta: float) -> void:
	if _muted or not _awake or _streams.get("wind") == null:
		return
	_wind_level = minf(1.0, _wind_level + delta / 6.0)
	_wind_in -= delta
	if _wind_in > 0.0:
		return
	var p := _wind[_wind_turn]
	_wind_turn = (_wind_turn + 1) % _wind.size()
	p.pitch_scale = randf_range(0.8, 1.0)
	p.volume_db = WIND_DB + randf_range(-3.0, 3.0) + linear_to_db(maxf(_wind_level, 0.05))
	if not _deaf:
		p.play()
	_wind_in = p.stream.get_length() / p.pitch_scale * 0.5


func _stop_wind() -> void:
	for p in _wind:
		p.stop()
	_wind_in = 0.0
	_wind_level = 0.0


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
	stop_music()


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
	if phrase != Score.FINAL or notes_waiting() == 0:
		play_phrase(Score.FINAL)


# ---------------------------------------------------------------- saving

func save_state() -> Dictionary:
	return {"muted": _muted}


## The choice stored on this device is always the newer one; a save only decides where there is none.
func load_state(d: Dictionary) -> void:
	if not FileAccess.file_exists(config_path) and bool(d.get("muted", false)) != _muted:
		set_muted(bool(d.get("muted", false)))
