extends RefCounted
## The show when a shipment goes up: the camera eases to the elevator, the cabin leaves with a rumble, notes
## rise from the tower in time with the music, and the camera goes back to where the player had it.
##
## It is presentation only and runs on real time: the simulation neither waits for it nor knows about it.
## The cabins themselves are drawn by the tower, which knows the same lift-off times.

const Pictures := preload("res://src/systems/fx/pictures.gd")
const Tower := preload("res://src/systems/progress/tower.gd")
const Score := preload("res://src/systems/audio/score.gd")
const Audio := preload("res://src/systems/audio.gd")

enum { IDLE, SHOW, BACK }

const EASE := 1.4
const HOME := 1.2
const QUICK := 0.5
## A camera further away than this (in cells) cuts to the tower behind a dark veil instead of flying there.
const FAR := 30.0
const VEIL := 0.35
const TITLES := ["First shipment", "Second shipment", "Third shipment", "Fourth shipment", "Fifth shipment", "Rehearsal", "The final shipment"]
const LINES := ["Bells, chimes and cymbals", "Drums and tambourines", "Guitars, violins, banjos, pianos and harps", "Trumpets, French horns and saxophones",
	"Electric guitars, synthesizers and organs", "One player from every family", "The full orchestra goes up"]
const FAMILY_OF := {"bell": 0, "cymbal": 0, "tom": 1, "kick": 1, "snare": 1, "tambourine": 1, "pluck": 2, "violin": 2, "brass": 3, "epiano": 4, "synth": 4,
	"xylophone": 0, "harp": 2, "reed": 3, "sax": 3, "organ": 4}
## Seconds the banner of a quiet show stays.
const BRIEF := 2.6

var fx: Node
var state: int = IDLE
var index: int = -1
## Seconds since the shipment was sent, or since the way back began.
var t: float = 0.0
var length: float = 0.0
## 0..1: how dark the veil is.
var veil: float = 0.0
## Notes shown so far.
var notes_shown: int = 0

var _notes: Array = []
var _next: int = 0
var _launches: Array = []
var _gone: int = 0
var _burst_at: float = 0.0
var _said: float = -1.0
## The player's camera.
var _focus := Vector2.ZERO
var _zoom: float = 1.0
var _moves: bool = false
var _back_from := Vector2.ZERO
var _back_zoom: float = 1.0
var _back_time: float = HOME
var _foot := Vector2.ZERO


func _init(owner: Node) -> void:
	fx = owner


func active() -> bool:
	return state != IDLE


## True while the show holds the camera and the player's touches.
func holds_camera() -> bool:
	return state != IDLE and _moves


## The whole show, for the load that completes a shipment.
func start(which: int, tower: Building) -> void:
	_begin(which, tower, Score.build(which, Defs.elevator), Tower.launches(which), not fx.reduce_motion,
		TITLES[which] if which < TITLES.size() else "Shipment sent", LINES[which] if which < LINES.size() else "", Tower.colour_of(which))


## A cabin that leaves while the player goes on: notes rise from the tower and the crew looks up, but the camera
## stays where it is.
func start_quiet(notes: Array, tower: Building, title: String, line: String, colour: Color) -> void:
	if state == IDLE:
		_begin(-1, tower, notes, [Tower.CHARGE], false, title, line, colour)


func _begin(which: int, tower: Building, notes: Array, launches: Array, moves: bool, title: String, line: String, colour: Color) -> void:
	var view: WorldView = fx.view()
	# A quiet show leaves the camera to the player, so the place to go back to is where it is now.
	if state == IDLE or not _moves:
		_focus = view.focus
		_zoom = view.zoom
	index = which
	state = SHOW
	t = 0.0
	_moves = moves
	_foot = tower.centre()
	_notes = notes
	_next = 0
	notes_shown = 0
	_launches = launches
	_gone = 0
	_said = -1.0
	var last: float = 0.0
	for n in _notes:
		last = maxf(last, n["t"])
	length = maxf(Audio.LEAD_IN + last + (3.2 if which == Score.FINAL else 1.4), float(_launches.back()) + Tower.RIDE + 0.4)
	_burst_at = Audio.LEAD_IN + Score.PHRASE * Score.BEAT
	fx.stage_show(title, line, colour, length - 0.8 if which >= 0 else BRIEF, _moves)


## The player wants to get on: the camera goes home at once, the music plays on.
func skip() -> void:
	if state == SHOW and _moves:
		_go_back(QUICK)


## Stops at once with the player's camera in place.
func abort() -> void:
	if state == IDLE:
		return
	if _moves:
		var view: WorldView = fx.view()
		view.set_focus(_focus)
		view.set_zoom(_zoom)
	_finish()


func _finish() -> void:
	state = IDLE
	veil = 0.0
	_notes = []
	fx.stop_shake()
	fx.stage_hide()


func _go_back(seconds: float) -> void:
	if not _moves:
		_finish()
		return
	var view: WorldView = fx.view()
	state = BACK
	t = 0.0
	_back_time = seconds
	_back_from = view.focus
	_back_zoom = view.zoom
	fx.stop_shake()
	fx.stage_hide()


func advance(dt: float) -> void:
	if state == IDLE:
		return
	var view: WorldView = fx.view()
	t += dt
	if state == BACK:
		if _move(view, _back_from, _back_zoom, _focus, _zoom, _back_time):
			view.set_focus(_focus)
			view.set_zoom(_zoom)
			_finish()
		return
	if _moves:
		var tall: float = fx.tower_height() + 150.0
		var screen := view.get_viewport_rect().size.y
		var z := clampf(screen * 0.56 / tall, 0.5, 1.0)
		# The foot of the tower stands low on the screen; after lift-off the view follows the cabin a little.
		var up := (0.15 + 0.1 * smoothstep(0.0, 1.0, (t - Tower.CHARGE) / 3.5)) * screen / z
		_move(view, _focus, _zoom, _foot + Iso.to_cell(Vector2(0, -up), view.rot), z, EASE)
	_events(view)
	if t >= length:
		_go_back(HOME)


## Eases the camera between two places; returns true once it has arrived.
func _move(view: WorldView, from: Vector2, z0: float, to: Vector2, z1: float, seconds: float) -> bool:
	if from.distance_to(to) > FAR:
		veil = 1.0 - clampf((t - VEIL) / VEIL, 0.0, 1.0) if t > VEIL else t / VEIL
		view.set_focus(to if t > VEIL else from)
		view.set_zoom(z1 if t > VEIL else z0)
		return t >= VEIL * 2.0
	veil = 0.0
	var k := smoothstep(0.0, 1.0, t / seconds)
	view.set_focus(from.lerp(to, k))
	view.set_zoom(exp(lerpf(log(z0), log(z1), k)))
	return t >= seconds


func _events(view: WorldView) -> void:
	var final := index == Score.FINAL
	if _said < 0.0 and t > 0.5:
		_said = t
		fx.crowd(_foot, length - 1.0, final)
	while _gone < _launches.size() and t >= float(_launches[_gone]) - 0.25:
		if index < 0:
			fx.launched_quietly(_foot)
		else:
			fx.launched(_foot, _gone == 0, final)
		_gone += 1
	while _next < _notes.size() and float(_notes[_next]["t"]) <= t - Audio.LEAD_IN:
		_rise(view, _notes[_next])
		_next += 1
	if final and t >= _burst_at and t < length - 1.0:
		var last := t >= length - 3.6
		_burst_at += Score.BEAT * (0.5 if last else 2.0)
		_firework(view)
		if last:
			_firework(view)


## A note leaves the tower for each note that sounds. Shakers and the like play too many to show them all.
func _rise(view: WorldView, n: Dictionary) -> void:
	var family: int = FAMILY_OF.get(n["inst"], 0)
	if n["inst"] in ["tambourine", "snare"] or (n["inst"] == "violin" and index == 2):
		return
	notes_shown += 1
	var big := 1.0 / view.zoom
	var up: float = minf(fx.tower_height(), 620.0) * randf_range(0.25, 0.95)
	var side := -1.0 if notes_shown % 2 == 0 else 1.0
	var at := view.cell_pos(_foot) + Vector2(side * randf_range(46.0, 78.0), -up)
	var size := randf_range(40.0, 52.0) * big
	fx.pool.add(Pictures.PAIR if notes_shown % 3 == 0 else Pictures.NOTE, at, Vector2(side * randf_range(18, 42), randf_range(-95, -70)) * big,
		randf_range(2.6, 3.4), Vector2(size * 0.7, size), Tower.FAMILY[family], Vector2(0, 0.12), true)


func _firework(view: WorldView) -> void:
	var screen := view.get_viewport_rect().size / view.zoom
	var mid := view.cell_pos(view.focus)
	var side := -1.0 if int(_burst_at * 10.0) % 2 == 0 else 1.0
	fx.firework(mid + Vector2(side * randf_range(0.12, 0.36) * screen.x, -randf_range(0.12, 0.36) * screen.y), Tower.FAMILY[randi() % Tower.FAMILY.size()])
