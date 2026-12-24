extends RefCounted
## The sound of a place: quiet layers that come and go with what is on the screen.
##
## Two kinds. A "breath" is a sample that swells and fades; copies of it are laid over each other half a
## length apart, which gives an even sound without a loop (the web build restarts loops from the page, which
## leaves a gap). A "speck" is a short sound dropped at random moments, more often the higher the level.

const LAYERS := {
	"wind": {"sample": "wind", "db": -32.0, "low": 0.8, "high": 1.0},
	"hum": {"sample": "hum", "db": -35.0, "low": 1.0, "high": 1.0},
	"canyon": {"sample": "canyon", "db": -31.0, "low": 0.82, "high": 1.08},
	"clatter": {"sample": "clatter", "db": -37.0, "low": 0.8, "high": 1.25, "rate": 8.0},
	"bubble": {"sample": "bubble", "db": -33.0, "low": 0.55, "high": 1.5, "rate": 2.2},
	"ice": {"sample": "ice", "db": -37.0, "steps": [0, 4, 7, 12, -5], "rate": 0.8},
	"crystal": {"sample": "bell", "db": -39.0, "steps": [5, 9, 12, 14, 17], "rate": 0.9},
	"night": {"sample": "cricket", "db": -41.0, "steps": [0, -3, 2], "rate": 1.8},
}
## Which layer belongs to which biome; the red plains have the wind alone.
const BIOME := {1: "canyon", 2: "bubble", 3: "ice", 4: "crystal"}
const EVERY := 0.35
const FADE := 0.4
const SPECKS := 5
## So many of them on the screen make the layer as loud as it gets.
const FULL_MACHINES := 14.0
const FULL_BELTS := 50.0

## Layer -> 0..1: how loud it is now, and where it is heading.
var level: Dictionary = {}
var target: Dictionary = {}
## Counted at the last look around.
var machines: Array = []
var belts: int = 0
## Counters for tests.
var breaths_started: int = 0
var specks_started: int = 0

var _audio: Node
var _breaths: Dictionary = {}      # layer -> {players, turn, wait}
var _specks: Array[AudioStreamPlayer] = []
var _speck_turn: int = 0
var _since: float = EVERY


func _init(owner: Node) -> void:
	_audio = owner
	for k in LAYERS:
		level[k] = 0.0
		target[k] = 0.0
	target["wind"] = 1.0


## Makes the players; called once the samples are loaded.
func prepare() -> void:
	for k in LAYERS:
		if LAYERS[k].has("rate"):
			continue
		var players: Array = []
		for i in 3:
			players.append(_player())
			players[i].stream = _audio.sample(LAYERS[k]["sample"])
		_breaths[k] = {"players": players, "turn": 0, "wait": 0.0}
	for i in SPECKS:
		_specks.append(_player())


func _player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	_audio.add_child(p)
	return p


func stop() -> void:
	for k in _breaths:
		for p in _breaths[k]["players"]:
			p.stop()
		_breaths[k]["wait"] = 0.0
	for p in _specks:
		p.stop()
	for k in level:
		level[k] = 0.0


## Looks at the screen and decides what should be heard.
func survey(view: WorldView) -> void:
	machines = []
	belts = 0
	for b: Building in view.visible_buildings:
		var d := b.data
		if b.def["class"] == "belt":
			var items: Array = d.get("items", [])
			if not items.is_empty() and float(items[0][3]) > 0.0:
				belts += 1
		elif d.get("working", false) or d.get("running", false):
			if view.is_cell_visible(b.centre()):
				machines.append(b)
	var near := closeness(view)
	var awake := 1.0 if Sim.speed > 0 else 0.0
	target["hum"] = pow(minf(machines.size() / FULL_MACHINES, 1.0), 0.6) * near * awake
	target["clatter"] = minf(belts / FULL_BELTS, 1.0) * near * awake
	var share := biomes(view)
	for i in BIOME:
		target[BIOME[i]] = float(share.get(i, 0.0))
	target["wind"] = 1.0 - 0.45 * float(target["hum"]) - 0.6 * float(target["canyon"])
	var weather := Sim.sys("weather")
	target["night"] = near if weather != null and weather.has_method("is_night") and weather.is_night() else 0.0


## 1 from close by, less from far above.
static func closeness(view: WorldView) -> float:
	return clampf(remap(view.zoom, 0.28, 0.75, 0.25, 1.0), 0.25, 1.0)


## How much of the middle of the screen each biome takes up, from a few samples of known land.
static func biomes(view: WorldView) -> Dictionary:
	var out := {}
	var reach := view.get_viewport_rect().size * 0.32 / view.zoom
	var mid := view.cell_pos(view.focus)
	for y in [-1, 0, 1]:
		for x in [-1, 0, 1]:
			var c := Iso.pick(mid + reach * Vector2(x, y), view.rot)
			if World.in_bounds(c) and World.is_seen(c):
				var i := World.biome_at(c)
				out[i] = float(out.get(i, 0.0)) + 1.0 / 9.0
	return out


func advance(dt: float, view: WorldView) -> void:
	_since += dt
	if view != null and _since >= EVERY:
		_since = 0.0
		survey(view)
	for k in LAYERS:
		var now := move_toward(float(level[k]), float(target[k]), dt * FADE)
		level[k] = now
		if LAYERS[k].has("rate"):
			if now > 0.02 and randf() < now * float(LAYERS[k]["rate"]) * dt:
				_speck(LAYERS[k], now)
		else:
			_breathe(k, now, dt)


func _breathe(k: String, now: float, dt: float) -> void:
	var b: Dictionary = _breaths[k]
	b["wait"] -= dt
	if b["wait"] > 0.0 or now < 0.02:
		return
	var p: AudioStreamPlayer = b["players"][b["turn"]]
	if p.stream == null:
		return
	b["turn"] = (b["turn"] + 1) % b["players"].size()
	p.pitch_scale = randf_range(LAYERS[k]["low"], LAYERS[k]["high"])
	p.volume_db = float(LAYERS[k]["db"]) + randf_range(-2.0, 2.0) + linear_to_db(maxf(now, 0.05))
	b["wait"] = p.stream.get_length() / p.pitch_scale * 0.5
	breaths_started += 1
	_audio.start(p)


func _speck(def: Dictionary, now: float) -> void:
	var p := _specks[_speck_turn]
	_speck_turn = (_speck_turn + 1) % SPECKS
	p.stream = _audio.sample(def["sample"])
	if p.stream == null:
		return
	p.pitch_scale = pow(2.0, float(def["steps"].pick_random()) / 12.0) if def.has("steps") else randf_range(def["low"], def["high"])
	p.volume_db = float(def["db"]) + randf_range(-5.0, 2.0) + linear_to_db(maxf(now, 0.2))
	specks_started += 1
	_audio.start(p)
