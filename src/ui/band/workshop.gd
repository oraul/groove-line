extends VBoxContainer
## The workshop of one song: a grid for the tune, the bass and the drum, a button to hear it, and how it sounds.

const Kit := preload("res://src/ui/kit.gd")
const NoteGrid := preload("res://src/ui/band/note_grid.gd")
const Songbook := preload("res://src/systems/band/songbook.gd")
const Songwriter := preload("res://src/systems/band/songwriter.gd")
const Arranger := preload("res://src/systems/band/arranger.gd")
const Instruments := preload("res://src/data/instruments.gd")
const Parts := preload("res://src/systems/band/parts.gd")
const Music := preload("res://src/data/band_music.gd")
const WIDTH := 676.0
## Height of everything but the grid, and the least and most of the grid.
const REST := 700.0
const GRID := [330.0, 506.0]
## Seconds without a touch after which a long song scrolls along with the play line.
const FOLLOW := 3.0

var page: Control
var songs: Songbook
var preview: Object
var song: Dictionary
var line: String = "melody"
var grid: NoteGrid
var _high: float
var _hint: Label
var _say: Label
var _scroll: ScrollContainer
var _tabs: HBoxContainer
var _play: HBoxContainer
var _scales: HBoxContainer
var _bottom: HBoxContainer
var _idle: float = FOLLOW
## The half of a long song that is in view.
var _half: int = 0
var _items: Dictionary = {}


func _init(p: Control, s: Dictionary, screen: float) -> void:
	page = p
	songs = page.band.songs
	preview = page.band.preview
	song = s
	_high = clampf(screen - REST, GRID[0], GRID[1])
	_items = songs.items_for(song)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)
	var head := Kit.row(8)
	head.add_child(Kit.icon_button("left", page.show_list))
	var words := Kit.row(8)
	var title := Kit.label(song["name"], 32)
	title.clip_text = true
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.add_child(title)
	words.add_child(Kit.Icon.new("pencil", 34, Kit.DIM))
	var rename := Kit.card_button(words, page.ask_name.bind(song["id"], true), Vector2(0, Kit.TAP))
	rename.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(rename)
	head.add_child(Kit.icon_button("remove", page.ask_delete.bind(song["id"], true)))
	add_child(head)
	_tabs = Kit.row(8)
	add_child(_tabs)
	_hint = Kit.label("", 24, Kit.DIM, true)
	_hint.custom_minimum_size.y = 66
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_hint)
	_scroll = Kit.scroller(Control.new(), true)
	_scroll.custom_minimum_size = Vector2(WIDTH, _high)
	add_child(_scroll)
	_play = Kit.row(8)
	_scales = Kit.row(8)
	_bottom = Kit.row(8)
	for r in [_play, _scales, _bottom]:
		add_child(r)
	_say = Kit.label("", 24, Kit.ACCENT, true)
	_say.custom_minimum_size.y = 32
	add_child(_say)
	_tell("")
	_make_grid()
	refresh()


# ---------------------------------------------------------------- what the player does

func show_line(which: String) -> void:
	line = which
	_tell("")
	_make_grid()
	refresh()


func tap(step: int, row: int) -> void:
	_idle = 0.0
	var on := not Songbook.has_note(song, line, step, row)
	var why := songs.set_note(song, line, step, row, on)
	_tell(why)
	if why != "":
		return
	grid.queue_redraw()
	if on:
		preview.touch(Songwriter.one(song, line, row, _items[line]))
	_changed()


func toggle_play() -> void:
	if preview.playing:
		preview.stop()
	elif Songwriter.lines_of(song).is_empty():
		_tell("Tap the grid first to put in some notes.")
	else:
		_idle = FOLLOW
		_tell(preview.block())
		preview.start(Songwriter.plain(song, _items), Songwriter.seconds(song))
	refresh()


func choose_tempo(i: int) -> void:
	songs.set_tempo(song, i)
	_changed()
	refresh()


func choose_scale(id: String) -> void:
	if songs.set_scale(song, id):
		_tell("")
		grid.queue_redraw()
		_changed()
	else:
		_tell("%s: %s." % [Music.SCALES[id]["name"], _with_tickets()])
	refresh()


func choose_long(on: bool) -> void:
	if songs.set_long(song, on):
		_tell("")
		_make_grid()
		_changed()
	else:
		_tell("Songs twice as long: %s." % _with_tickets())
	refresh()


## Scrolls to the first (0) or second (1) half of a long song.
func show_half(half: int) -> void:
	if int(song["steps"]) <= Music.SHORT:
		return
	_idle = 0.0
	_scroll.scroll_horizontal = int(WIDTH) * half
	_tell("This is the first half of the song." if half == 0 else "This is the second half of the song.")


static func _with_tickets() -> String:
	return "get it with tickets"


## Tells the ear at once what the eye sees.
func _changed() -> void:
	if Songwriter.lines_of(song).is_empty():
		preview.stop()
		refresh()
	preview.change(Songwriter.plain(song, _items), Songwriter.seconds(song))


## A short word under the buttons; without one it says what the grey ones are.
func _tell(text: String) -> void:
	var grey := not Parts.long_songs() or Parts.NEEDS.keys().any(func(k: String) -> bool: return not Parts.has(k))
	_say.text = text if text != "" else ("Grey: get it with tickets." if grey else "")
	_say.add_theme_color_override("font_color", Kit.ACCENT if text != "" else Kit.DIM)


# ---------------------------------------------------------------- how it looks

## Called every frame: the play line, and which half is in view.
func follow(delta: float) -> void:
	_idle += delta
	var on: bool = preview.playing
	grid.show_step(preview.clock / Songwriter.seconds(song) * int(song["steps"]) if on and preview.clock >= 0.0 else -1.0)
	if on and int(song["steps"]) > Music.SHORT and _idle > FOLLOW:
		_scroll.scroll_horizontal = 0 if preview.clock < preview.length * 0.5 else int(WIDTH)
	var half := 1 if _scroll.scroll_horizontal > WIDTH * 0.5 else 0
	if half != _half:
		_half = half
		refresh()


func _make_grid() -> void:
	var was := _scroll.scroll_horizontal
	Kit.clear(_scroll)
	grid = NoteGrid.new(song, line, WIDTH, _high, not Parts.has(line))
	grid.tapped.connect(tap)
	_scroll.add_child(grid)
	_scroll.set_deferred("scroll_horizontal", was)
	if grid.locked:
		var l := Kit.label("%s line\n%s" % [Music.LINES[line], page.TICKETS], 36)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size = Vector2(WIDTH, _high)
		grid.add_child(l)


func refresh() -> void:
	Kit.clear(_tabs)
	for l in Music.LINES:
		_tabs.add_child(page.choice(Music.LINES[l], l == line, not Parts.has(l), show_line.bind(l)))
	_hint.text = _hint_text()
	Kit.clear(_play)
	var b: Button = Kit.icon_button("stop" if preview.playing else "play", toggle_play, "", "Primary", Vector2(170, Kit.TAP))
	_play.add_child(b)
	for i in Music.TEMPOS.size():
		_play.add_child(page.choice(Music.TEMPOS[i][0], i == int(song["tempo"]), false, choose_tempo.bind(i)))
	Kit.clear(_scales)
	for id in Music.SCALES:
		_scales.add_child(page.choice(Music.SCALES[id]["name"], id == song["scale"], not Parts.has(id), choose_scale.bind(id)))
	Kit.clear(_bottom)
	var long := int(song["steps"]) > Music.SHORT
	_bottom.add_child(page.choice("Short", not long, false, choose_long.bind(false)))
	_bottom.add_child(page.choice("Long", long, not long and not Parts.long_songs(), choose_long.bind(true)))
	if long:
		for half in 2:
			_bottom.add_child(page.choice(str(half + 1), half == _half, false, show_half.bind(half)))
			_bottom.get_child(-1).size_flags_horizontal = Control.SIZE_FILL
	var keep := Kit.button("Save", page.save, "Primary")
	keep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bottom.add_child(keep)


func _hint_text() -> String:
	if grid.locked:
		return ""
	var who := songs.player_of(song, line)
	var item: String = _items[line]
	if who.is_empty():
		return "Nobody in the band can play this line yet. Here you hear %s." % Instruments.with_a(item)
	return "%s can play this line on the %s.%s" % [who["name"], Instruments.word(item), "" if line == "drum" else " Lighter rows feel like home."]
