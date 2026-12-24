extends "res://src/ui/sheet.gd"
## Discoveries, the instruments made so far and the log of the colony, on three tabs.

const StoryIcon := preload("res://src/ui/story/story_icon.gd")
const Picture := preload("res://src/ui/story/picture.gd")
const Instruments := preload("res://src/ui/story/instruments_page.gd")
const LOOK := {
	"event": ["event", Color("f2a63c")], "radio": ["radio", Color("7cc0f0")], "crew": ["crew", Color("f0b7a0")],
	"tower": ["tower", Color("f2a63c")], "find": ["find", Color("9fe0d0")], "stock": ["stock", Color("f2a63c")],
	"good": ["good", Color("86d684")], "info": ["info", Color("cfc8c4")],
}
## Rows built at once; the rest of the log follows on request.
const LOG_SHOWN := 60

var tab: String = "finds"
var layer: Control
var _tabs: HBoxContainer
var _list: VBoxContainer
var _scroll: ScrollContainer
var _all: bool = false


func _init(h: Control, story: Control, open_tab: String = "finds") -> void:
	super(h, "Journal")
	layer = story
	tab = open_tab
	_tabs = Kit.row(8)
	body.add_child(_tabs)
	_list = Kit.column(10)
	_scroll = Kit.scroller(_list)
	body.add_child(_scroll)


func show_tab(what: String) -> void:
	tab = what
	_scroll.scroll_vertical = 0
	refresh()


func refresh() -> void:
	Kit.sync(_tabs, tab, func() -> void:
		for t in [["finds", "Discoveries"], ["instruments", "Instruments"], ["log", "Log"]]:
			var b := Kit.button(t[1], show_tab.bind(t[0]), "Chosen" if t[0] == tab else "")
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_tabs.add_child(b))
	if tab == "finds":
		_finds()
	elif tab == "instruments":
		Instruments.fill(_list)
	else:
		_log()


func _finds() -> void:
	var finds := Sim.sys("finds")
	var known: Array = finds.journal() if finds != null else []
	var key: Array = ["finds"]
	for s in known:
		key.append([s["id"], s["state"], s["title"], finds.visitor(s["id"])])
	Kit.sync(_list, key, func() -> void:
		if known.is_empty():
			empty_note(_list, "Nothing yet. Walk into the shadow and see what is there.")
		for s in known:
			_site_row(finds, s))


func _site_row(finds: Object, s: Dictionary) -> void:
	var line := Kit.row(16)
	line.add_child(Picture.new(s, Vector2(150, 100)))
	var words := Kit.column(2)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := Kit.label(s["title"], 28)
	title.clip_text = true
	words.add_child(title)
	var note := Kit.label(state_line(finds, s), 24, Kit.DIM if s["state"] == "done" else Kit.ACCENT, true)
	note.max_lines_visible = 2
	note.custom_minimum_size.y = 62
	words.add_child(note)
	line.add_child(words)
	line.add_child(StoryIcon.new("right", 36, Kit.DIM))
	_list.add_child(Kit.card_button(line, layer.go_to_site.bind(s["id"]), Vector2(0, 122)))


static func state_line(finds: Object, s: Dictionary) -> String:
	var who: String = finds.visitor(s["id"])
	if who != "":
		return "%s is on the way." % who
	if s["state"] == "spotted":
		return "Not visited yet. %d steps %s of the hub." % [finds.steps_to(Vector2(World.start_cell), s), finds.direction(World.start_cell, s["cell"])]
	return s["line"]


func _log() -> void:
	var events := Sim.sys("events")
	var lines: Array = events.lines if events != null else []
	var last: Variant = lines[-1]["t"] if not lines.is_empty() else -1
	Kit.sync(_list, ["log", lines.size(), last, _all], func() -> void:
		if lines.is_empty():
			empty_note(_list, "Nothing has happened yet.")
		var day := -1
		var n := 0
		for i in range(lines.size() - 1, -1, -1):
			if n >= LOG_SHOWN and not _all:
				_list.add_child(Kit.button("Show older", func() -> void:
					_all = true
					refresh()))
				break
			n += 1
			var l: Dictionary = lines[i]
			var d := int(float(l["t"]) / Sim.DAY) + 1
			if d != day:
				day = d
				_list.add_child(Kit.label("Day %d" % d, 26, Kit.ACCENT))
			_list.add_child(_log_row(l)))


func _log_row(l: Dictionary) -> Control:
	var look: Array = LOOK.get(l["kind"], LOOK["info"])
	var line := Kit.row(14)
	var icon := StoryIcon.new(look[0], 34, look[1])
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	line.add_child(icon)
	line.add_child(Kit.label(l["text"], 25, Kit.TEXT, true))
	var at := Kit.label(clock(float(l["t"])), 22, Kit.FAINT)
	at.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	line.add_child(at)
	return line


## Minutes and seconds into that day, as the colony counts them.
static func clock(t: float) -> String:
	var m := int(fmod(t, Sim.DAY) / Sim.DAY * 24.0 * 60.0)
	return "%02d:%02d" % [m / 60, m % 60]
