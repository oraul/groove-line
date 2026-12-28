extends VBoxContainer
## The songbook inside its dialog: the list of everything the band can play, and the workshop of one song of the player.
## The game is paused meanwhile. Every change is kept in the song at once; Save also writes the game to the device.

const Kit := preload("res://src/ui/kit.gd")
const Workshop := preload("res://src/ui/band/workshop.gd")
const Songbook := preload("res://src/systems/band/songbook.gd")
const Songwriter := preload("res://src/systems/band/songwriter.gd")
const Arranger := preload("res://src/systems/band/arranger.gd")
const Parts := preload("res://src/systems/band/parts.gd")
const Music := preload("res://src/data/band_music.gd")
const TICKETS := "Get it with tickets"
const WIDTH := 676.0
const PAD := 14

var hud: Control
var band: Node
## "list", "song", "name" or "delete".
var mode: String = ""
var workshop: Workshop
## The tune that is playing in the list, or IN_TURN for none.
var listening: int = -2
var _name: String = ""
var _entry: LineEdit
var _list: Control
var _say: Label


func _init(h: Control, song: int = -1) -> void:
	hud = h
	band = Sim.sys("band")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	if band.songs.find(song).is_empty():
		show_list()
	else:
		open(song)


func _exit_tree() -> void:
	band.preview.stop()
	_drop_empty()


func _process(delta: float) -> void:
	band.preview.advance(delta)
	if mode == "song":
		workshop.follow(delta)


func _start(what: String) -> void:
	band.preview.stop()
	listening = band.IN_TURN
	mode = what
	workshop = null
	Kit.clear(self)


## A song without a single note is not worth a slot.
func _drop_empty() -> void:
	for s in band.songs.list.duplicate():
		if s["lines"].values().all(func(l: Array) -> bool: return l.is_empty()):
			band.songs.remove(s["id"])


# ---------------------------------------------------------------- the list

func show_list() -> void:
	_start("list")
	_drop_empty()
	var head := Kit.row()
	var title := Kit.label("Songbook", 36)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(title)
	head.add_child(Kit.icon_button("close", hud.close_dialog, "", "Bare"))
	add_child(head)
	var songs: Songbook = band.songs
	_list = Kit.column(8)
	_fill_list()
	var scroll := Kit.scroller(_list)
	scroll.custom_minimum_size.y = minf(760.0, _height() - 460.0)
	add_child(scroll)
	_say = Kit.label("The band plays all of these in turn, new songs first. To hear one song only, choose it with Next tune on the card of a music circle.",
		24, Kit.DIM, true)
	add_child(_say)
	if songs.can_add():
		add_child(Kit.button("New song", new_song, "Primary"))
	else:
		add_child(choice("New song: get a slot with tickets", false, true, _tell_slots))


func _fill_list() -> void:
	Kit.clear(_list)
	var songs: Songbook = band.songs
	_list.add_child(Kit.label("Your songs, %d of %d" % [songs.list.size(), maxi(songs.list.size(), Parts.slots())], 26, Kit.DIM))
	if songs.list.is_empty():
		_list.add_child(Kit.label("None yet. Tap New song and write one.", Kit.BODY, Kit.TEXT, true))
	for s in songs.list:
		var line := Kit.row(8)
		line.add_child(_play_button(s["id"]))
		var words := Kit.column(0)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		for t in [[s["name"], 28, Kit.TEXT], ["%s, %s" % [Music.SCALES[s["scale"]]["name"], String(Music.TEMPOS[s["tempo"]][0]).to_lower()], 24, Kit.DIM]]:
			var l := Kit.label(t[0], t[1], t[2])
			l.clip_text = true
			words.add_child(l)
		var b := Kit.card_button(words, open.bind(s["id"]), Vector2(0, Kit.TAP))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(b)
		line.add_child(Kit.icon_button("pencil", ask_name.bind(s["id"])))
		line.add_child(Kit.icon_button("remove", ask_delete.bind(s["id"])))
		_list.add_child(line)
	_list.add_child(Kit.label("Tunes the band knows", 26, Kit.DIM))
	for i in band.tunes():
		var line := Kit.row(14)
		line.add_child(_play_button(i))
		line.add_child(Kit.label(band.tune_name(i), 28, Kit.TEXT, true))
		line.get_child(1).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_list.add_child(line)
	_list.add_child(Kit.label("Some shipments of the elevator bring another tune.", 24, Kit.DIM, true))


func _play_button(id: int) -> Button:
	return Kit.icon_button("stop" if id == listening else "play", listen.bind(id), "", "Chosen" if id == listening else "")


## Plays a tune or song of the list, or stops it.
func listen(id: int) -> void:
	var was := listening
	band.preview.stop()
	listening = band.IN_TURN
	if id != was:
		var song: Dictionary = band.songs.find(id)
		var ok: bool
		if song.is_empty():
			ok = band.preview.start(Arranger.build(_tune_players(), band.tune(id), 1), Arranger.PHRASE * Arranger.BEAT)
		else:
			ok = band.preview.start(Songwriter.plain(song, band.songs.items_for(song)), Songwriter.seconds(song))
		if ok:
			listening = id
		else:
			_say.text = band.preview.block()
	_fill_list()


## Someone good for each line, so that a tune can be heard before there is a band.
func _tune_players() -> Array:
	return ["violin", "guitar", "drum"].map(func(item: String) -> Dictionary: return {"name": item, "item": item, "skill": 6.0})


func new_song() -> void:
	var song: Dictionary = band.songs.create()
	if not song.is_empty():
		open(song["id"])


func _tell_slots() -> void:
	_say.text = "Get room for more songs with tickets, or delete one."


# ---------------------------------------------------------------- one song

func open(id: int) -> void:
	_start("song")
	workshop = Workshop.new(self, band.songs.find(id), _height())
	add_child(workshop)


func save() -> void:
	hud._save_now()
	show_list()


## Asks for the name of a song. `back`: return to its workshop.
func ask_name(id: int, back: bool = false) -> void:
	_start("name")
	var song: Dictionary = band.songs.find(id)
	_name = song["name"]
	var done := func() -> void:
		if back:
			open(id)
		else:
			show_list()
	_heading("Name of the song")
	_entry = null
	if OS.has_feature("web"):
		# The page has no keyboard of its own on a phone, so the browser asks.
		add_child(Kit.card_button(_centred(_name), _ask_browser, Vector2(0, Kit.TAP), "Chosen"))
	else:
		_entry = LineEdit.new()
		_entry.text = _name
		_entry.max_length = Songbook.NAME_LENGTH
		_entry.custom_minimum_size.y = Kit.TAP
		_entry.alignment = HORIZONTAL_ALIGNMENT_CENTER
		_entry.add_theme_font_size_override("font_size", 32)
		for state in ["normal", "focus"]:
			var field := Kit.box(Kit.CARD, 18, 10)
			field.set_border_width_all(3)
			field.border_color = Kit.ACCENT
			_entry.add_theme_stylebox_override(state, field)
		add_child(_entry)
	add_child(Kit.button("Suggest a name", _suggest))
	add_child(Kit.button("Use this name", func() -> void:
		if band.songs.rename(song, _entry.text if _entry != null else _name):
			done.call(), "Primary"))
	add_child(Kit.button("Cancel", done))


func _suggest() -> void:
	for i in 56:
		if Music.song_name(i) == _name:
			_show_name(Music.song_name(i + 1))
			return
	_show_name(Music.song_name(band.songs.next_id))


func _ask_browser() -> void:
	var text: Variant = JavaScriptBridge.eval("window.prompt(%s, %s)" % [JSON.stringify("Name of the song"), JSON.stringify(_name)], true)
	if text is String and text.strip_edges() != "":
		_show_name(text.left(Songbook.NAME_LENGTH))


func _show_name(text: String) -> void:
	_name = text
	if _entry != null:
		_entry.text = text
	else:
		var b := get_child(1)
		b.get_child(0).text = text


func ask_delete(id: int, back: bool = false) -> void:
	_start("delete")
	_heading("Delete \"%s\"?" % band.songs.find(id)["name"])
	add_child(_centred("The song will be gone for good.", Kit.DIM))
	add_child(Kit.button("Keep it", open.bind(id) if back else show_list, "Primary"))
	add_child(Kit.button("Delete", func() -> void:
		band.songs.remove(id)
		show_list(), "Danger"))


# ---------------------------------------------------------------- small helpers

func _height() -> float:
	return hud.size.y if hud.size.y > 100.0 else 1280.0


func _heading(text: String) -> void:
	var l := _centred(text)
	l.add_theme_font_size_override("font_size", 36)
	l.custom_minimum_size.y = 90
	add_child(l)


static func _centred(text: String, color: Color = Kit.TEXT) -> Label:
	var l := Kit.label(text, Kit.BODY, color, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


## One of several things to choose from. What is locked is grey, but can be tapped to learn why.
static func choice(text: String, chosen: bool, locked: bool, action: Callable) -> Button:
	var b: Button
	if locked:
		var line := Kit.row(4)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_child(Kit.Icon.new("lock", 28, Kit.FAINT))
		line.add_child(Kit.label(text, Kit.SMALL, Kit.FAINT))
		b = Kit.card_button(line, action, Vector2(Kit.TAP, Kit.TAP))
		var back := Kit.box(Color(Kit.BUTTON, 0.4), 18, 10)
		if chosen:
			back.set_border_width_all(3)
			back.border_color = Kit.FAINT
		for state in ["normal", "hover"]:
			b.add_theme_stylebox_override(state, back)
		b.set_meta("locked", true)
	else:
		b = Kit.button(text, action, "Chosen" if chosen else "")
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b
