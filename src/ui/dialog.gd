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
	["blocked", "Its output is full"],
	["starved", "Waits for this item"],
	["question", "Choose what it makes"],
	["bolt", "No power, so it is slow"],
]
const HELP := [
	["finger", "Drag to look around, pinch to zoom, tap anything to see its card."],
	["build", "Place plans in Build and the crew does the work. For a belt, tap both ends."],
	["right", "Goods go in at blue marks and come out at orange ones."],
	["goals", "Start milestones in Goals. The crew carries their parts to the hub."],
	["stock", "Build stores close to the work. Tap one to choose what goes in."],
	["bottle", "The crew needs water, food and beds. Crew shows what is missing."],
	["bolt", "After the milestone Power, machines need a cable from a power plant."],
	["scan", "Scan finds ore near an astronaut. Send one into the dark land to see more of it."],
	["note", "A crusher turns spare goods into tickets. A music circle plays the songs you write."],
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


func _points(col: Control, list: Array, px: int = Kit.BODY) -> void:
	for p in list:
		var line := Kit.row(18)
		line.add_child(p[0] if p[0] is Control else Kit.Icon.new(p[0], 46, Kit.ACCENT))
		var l := Kit.label(p[1], px, Kit.TEXT, true)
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
	# On a small screen the list scrolls and the button stays.
	var list := Kit.column(14)
	_points(list, HELP, 26)
	_heading(list, "Signs above buildings", 28)
	for i in range(0, SIGNS.size(), 2):
		var pair := Kit.row(12)
		for s in SIGNS.slice(i, i + 2):
			var half := Kit.column(0)
			half.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_points(half, [[Sign.new(s[0]), s[1]]], 26)
			pair.add_child(half)
		list.add_child(pair)
	var scroll := Kit.scroller(list)
	scroll.custom_minimum_size.y = minf(980.0, hud.size.y * 0.765) if hud != null else 980.0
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
