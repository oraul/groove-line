extends RefCounted
## Plays a song round and round while the player writes it or listens to it in the songbook. The notes go the same way as
## those of the band; the page that shows it calls advance() every frame. The game is paused meanwhile.

## The next round is handed over this long before it begins, like the phrases of the band.
const LEAD := 0.15

var band: Node
var playing: bool = false
## Seconds into the round.
var clock: float = 0.0
var length: float = 1.0
var _notes: Array = []


func _init(owner: Node) -> void:
	band = owner


## Why nothing can be heard just now, or "".
func block() -> String:
	var audio := Sim.sys("audio")
	if audio == null or audio.is_muted():
		return "The sound is off. Turn it on in the menu."
	if audio.notes_waiting() > 0:
		return "The elevator music has to end first."
	return ""


## `seconds`: how long one round is. False when nothing would be heard.
func start(notes: Array, seconds: float) -> bool:
	if block() != "":
		return false
	_notes = notes
	length = seconds
	clock = -LEAD
	playing = _send(notes)
	return playing


## Other notes from here on, without starting over.
func change(notes: Array, seconds: float) -> void:
	if playing:
		clock *= seconds / length
		_notes = notes
		length = seconds
		_send(notes.filter(func(n: Dictionary) -> bool: return n["t"] > clock))


func stop() -> void:
	if playing:
		playing = false
		band.hush()


func advance(dt: float) -> void:
	if not playing:
		return
	clock += minf(dt, 0.1)
	if clock >= length - LEAD:
		clock -= length
		if not _send(_notes):
			playing = false


## A note or two at once, while the song is not playing.
func touch(notes: Array) -> void:
	if not playing and block() == "":
		var audio := Sim.sys("audio")
		audio.session_near = 1.0
		audio.play_session(notes, 0.0, true)


func _send(notes: Array) -> bool:
	var audio := Sim.sys("audio")
	audio.session_near = 1.0
	return audio.play_session(notes, clock, true)
