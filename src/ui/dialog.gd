extends Control
## Full-screen dialogs: welcome, menu, how to play, the songbook, starting over and the ending. The game is paused
## while one is open.

const Kit := preload("res://src/ui/kit.gd")
const SongbookPage := preload("res://src/ui/band/songbook_page.gd")
const Marks := preload("res://src/systems/production/marks.gd")

const WELCOME := [
	["home", "You have two astronauts, a hub to live in and a few supplies."],
	["build", "Lay out storage, dig ore, smelt it and build machines. The crew does the work."],
	["tower", "Raise the space elevator and ship music up it."],
]
## The signs above buildings: [painter in Marks, what it means].
const SIGNS := [
	["blocked", "Red, stacked bars: stopped, because its output is full. Take the goods away or use them up."],
	["starved", "Amber, with an item: it waits for that item."],
	["question", "Blue question mark: tap it and choose what to make."],
	["bolt", "A bolt: no power, so it runs slowly."],
]
const HELP := [
	["finger", "Drag to move the map. Pinch to zoom. Tap to look at something."],
	["build", "Build: pick a piece, drag its outline, turn it, then confirm. Green fits, red does not."],
	["line", "Belts, pipes and cables: tap the start, tap the end, then confirm the route."],
	["right", "Blue marks are where goods go into a machine, orange where they come out."],
	["build", "On the card of a building, Move takes it somewhere else with all that is in it, and Copy places another one set up the same way."],
	["area", "Floors fill the area between two taps."],
	["single", "With a tool in hand, use two fingers to move the map."],
	["crew", "The crew finds work on its own. Tap an astronaut to check on them or send them somewhere."],
	["stock", "Goods go into the storage you build. The hub takes only the parts for a milestone. Stores near the work save long walks. Stock lists it all."],
	["stock", "Production, at the top of Stock, shows what is made and used each minute. Red means more is used than made."],
	["bottle", "Water goes from a pump through pipes to a still, which fills bottles. The crew brings them to the canteen."],
	["cup", "Astronauts walk into the canteen to eat and drink. Until there is one they help themselves from the hub and from storage."],
	["bed", "They sleep in a habitat. Little heads above a roof show who is inside."],
	["hat", "Roles: tap an astronaut and choose what they do first, such as building or carrying. They still help with everything else."],
	["pack", "Gear: make carry frames, tool belts and boots in machines. The crew puts them on at the gear locker. Tap an astronaut to choose who wears what."],
	["finger", "Tap Help on the card of a miner or machine to make it run faster for a moment."],
	["scan", "Scan finds deposits near an astronaut. Miners must stand on one."],
	["note", "Songbook, in the menu and on the card of a music circle: write songs of your own. The band plays them."],
	["goals", "Start a milestone in Goals and the crew brings its parts to the hub."],
	["pause", "You can place blueprints while the game is paused."],
]

## One of the signs that stand above buildings on the map.
class Sign extends Control:
	var kind: String

	func _init(k: String) -> void:
		kind = k
		custom_minimum_size = Vector2(46, 56)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var p := size * 0.5 - Vector2(0, 4)
		match kind:
			"blocked": Marks.blocked(self, p, 1.2, 1.0)
			"starved": Marks.starved(self, p, 1.2, "iron_ingot", 1.0)
			"question": Marks.question(self, p, 1.2, 1.0)
			"bolt": Marks.bolt(self, p, 1.6, 1.0)


var hud: Control
var current: String = ""
var _panel: PanelContainer
var _speed_before: int = 1


func _init(h: Control) -> void:
	hud = h
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.03, 0.62)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", Kit.box(Kit.PANEL, 30, 30))
	_panel.custom_minimum_size.x = 640
	middle.add_child(_panel)


func close() -> void:
	if current == "":
		return
	current = ""
	visible = false
	Kit.clear(_panel)
	Sim.set_speed(_speed_before)


func _open(what: String) -> VBoxContainer:
	if current == "":
		_speed_before = Sim.speed
		Sim.set_speed(0)
	current = what
	visible = true
	Kit.clear(_panel)
	# The songbook needs all the width there is.
	var wide := what == "songbook"
	_panel.add_theme_stylebox_override("panel", Kit.box(Color(Kit.PANEL, 1.0) if wide else Kit.PANEL, 30, SongbookPage.PAD if wide else 30))
	_panel.custom_minimum_size.x = SongbookPage.WIDTH + 2.0 * SongbookPage.PAD if wide else 640.0
	var col := Kit.column(16)
	_panel.add_child(col)
	return col


func _heading(col: Control, text: String, px: int = 38) -> void:
	var l := Kit.label(text, px, Kit.TEXT, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)


func _gap(col: Control, px: float) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = px
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(c)


func _points(col: Control, list: Array) -> void:
	for p in list:
		var line := Kit.row(18)
		line.add_child(p[0] if p[0] is Control else Kit.Icon.new(p[0], 46, Kit.ACCENT))
		var l := Kit.label(p[1], Kit.BODY, Kit.TEXT, true)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_child(l)
		col.add_child(line)


func welcome() -> void:
	var col := _open("welcome")
	_heading(col, "Groove Line", 52)
	_gap(col, 4)
	_points(col, WELCOME)
	_gap(col, 8)
	col.add_child(Kit.button("Start", _start, "Primary"))


func _start() -> void:
	_speed_before = 1
	close()


func menu() -> void:
	var col := _open("menu")
	_heading(col, "Paused")
	_gap(col, 4)
	col.add_child(Kit.button("Resume", close, "Primary"))
	col.add_child(Kit.button("Save now", _save))
	var both := Kit.row(16)
	both.add_child(Kit.button("How to play", help))
	if Sim.sys("band") != null:
		both.add_child(Kit.button("Songbook", songbook))
	for b in both.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(both)
	var fx := Sim.sys("fx")
	var audio := Sim.sys("audio")
	var crew := Sim.sys("crew")
	_switch(col, "Sound", not hud.muted, _sound)
	if audio != null and audio.has_method("set_factory_music"):
		_switch(col, "Factory music", audio.factory_music, func() -> void: audio.set_factory_music(not audio.factory_music))
	if fx != null:
		_switch(col, "Reduce motion", fx.reduce_motion, func() -> void: fx.set_reduce_motion(not fx.reduce_motion))
		_switch(col, "Save battery", fx.save_battery, func() -> void: fx.set_save_battery(not fx.save_battery))
	if crew != null and crew.get("bubbles") != null:
		_switch(col, "Speech bubbles", crew.bubbles, func() -> void: crew.bubbles = not crew.bubbles)
	col.add_child(Kit.button("New colony", _ask_new.bind(1)))


## The list of tunes and songs, or the workshop of one song of the player.
func songbook(song: int = -1) -> void:
	_open("songbook").add_child(SongbookPage.new(hud, song))


func _save() -> void:
	var done: bool = hud.main != null and hud.main.save_game()
	close()
	hud.notify("Saved." if done else "Could not save on this device.")


func _sound() -> void:
	hud.set_muted(not hud.muted)


## A setting that is on or off, as a button that says which.
func _switch(col: Control, text: String, on: bool, action: Callable) -> void:
	var b := Kit.button("%s: %s" % [text, "on" if on else "off"], func() -> void:
		action.call()
		menu())
	b.set_meta("switch", text)
	col.add_child(b)


func _ask_new(step: int) -> void:
	var col := _open("new_colony")
	_heading(col, "Start a new colony?" if step == 1 else "Are you sure?")
	var l := Kit.label("This colony and everything in it will be lost." if step == 1 else "There is no way to get this colony back.", Kit.BODY, Kit.DIM, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)
	_gap(col, 8)
	# The second question swaps the buttons so two quick taps cannot start over by accident.
	var keep := Kit.button("Keep this colony", menu, "Primary")
	var go := Kit.button("New colony" if step == 1 else "Start over", _ask_new.bind(2) if step == 1 else _new_colony, "Danger")
	for b in ([keep, go] if step == 1 else [go, keep]):
		col.add_child(b)


func _new_colony() -> void:
	_speed_before = 1
	close()
	hud.new_colony()


func help() -> void:
	var col := _open("help")
	_heading(col, "How to play")
	# Too much for one screen: the list scrolls, the button stays.
	var list := Kit.column(14)
	_points(list, HELP)
	_heading(list, "Signs above buildings", 30)
	_points(list, SIGNS.map(func(s: Array) -> Array: return [Sign.new(s[0]), s[1]]))
	var scroll := Kit.scroller(list)
	scroll.custom_minimum_size.y = minf(960.0, hud.size.y * 0.75) if hud != null else 960.0
	col.add_child(scroll)
	_gap(col, 4)
	col.add_child(Kit.button("Back", menu, "Primary"))


func won() -> void:
	var col := _open("won")
	var stars := Kit.row(18)
	stars.alignment = BoxContainer.ALIGNMENT_CENTER
	for px in [44, 72, 44]:
		stars.add_child(Kit.Icon.new("good", px, Kit.ACCENT))
	col.add_child(stars)
	_heading(col, "The orchestra is in orbit", 40)
	var l := Kit.label("Every shipment has gone up and the whole piece is playing. Your colony made it, with %s in %s." % [
		Kit.count(World.buildings.size(), "building"), Kit.count(int(Sim.time / Sim.DAY) + 1, "day")], Kit.BODY, Kit.DIM, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)
	_gap(col, 8)
	col.add_child(Kit.button("Keep playing", close, "Primary"))
