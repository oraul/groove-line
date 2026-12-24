extends VBoxContainer
## Where water or food comes from as a row of pictures: every link with its number and a coloured bar, and under it
## one sentence that says all is well or what to do first. Tap a link to see that building on the map, or to build it
## when it is missing. The facts come from systems/crew/chain.gd.

const Kit := preload("res://src/ui/kit.gd")
const TAP := Kit.TAP
const COLORS := {"ok": Kit.GOOD, "low": Kit.ACCENT, "bad": Kit.BAD, "off": Kit.FAINT}
const ICONS := {"bottle": Kit.BLUE, "cup": Kit.BLUE, "bowl": Kit.ACCENT}

## Letters that fit on two lines beside "Show me".
const LONG := 58

var hud: Control
var _title: String
var _icon: String
var _row: HBoxContainer
var _say: VBoxContainer
var _last: Dictionary = {}


func _init(h: Control, title: String, icon: String) -> void:
	hud = h
	_title = title
	_icon = icon
	add_theme_constant_override("separation", 4)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row = Kit.row(0)
	add_child(_row)
	_say = Kit.column(0)
	add_child(_say)


func show_chain(c: Dictionary) -> void:
	_last = c
	Kit.sync(_row, c["links"], func() -> void:
		for i in c["links"].size():
			if i > 0:
				_row.add_child(_Step.new(c["links"][i]["state"] == "bad" or c["links"][i - 1]["state"] == "bad"))
			_row.add_child(_link(c["links"][i])))
	Kit.sync(_say, [c["text"], c["state"], c["missing"]], func() -> void: _say.add_child(_sentence(c)))


func _link(l: Dictionary) -> Button:
	var col := Kit.column(0)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	var pic: Control
	if l.has("piece"):
		pic = Kit.Icon.Piece.new(Defs.buildings.get(l["piece"], {}), Vector2(66, 50))
	elif l.has("item"):
		pic = ItemIcon.new(l["item"], 42)
	else:
		pic = Kit.Icon.new(l["icon"], 42, ICONS.get(l["icon"], Kit.TEXT))
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pic.custom_minimum_size.y = 50
	if l["state"] == "off":
		pic.modulate = Color(1, 1, 1, 0.4)
	col.add_child(pic)
	var called := Kit.label(l["short"], 21, Kit.DIM)
	called.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	called.clip_text = true
	col.add_child(called)
	var text: String = l["count"]
	var n := Kit.label("Build" if l["build"] != "" and l["state"] in ["bad", "low"] and World.is_unlocked(l["build"]) else ("Later" if l["state"] == "off" else text), Kit.SMALL,
		COLORS[l["state"]] if l["state"] != "ok" else Kit.TEXT)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.clip_text = true
	col.add_child(n)
	var bar := ColorRect.new()
	bar.color = COLORS[l["state"]]
	bar.custom_minimum_size = Vector2(0, 5)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(bar)
	var b := Kit.card_button(col, _follow.bind(l), Vector2(TAP, 126))
	col.offset_left = 3; col.offset_right = -3
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.name = l["id"]
	return b


func _sentence(c: Dictionary) -> Control:
	var line := Kit.row(10)
	line.add_child(Kit.Icon.new(_icon, 34, ICONS.get(_icon, Kit.TEXT)))
	var text := Kit.label("%s: %s" % [_title, c["text"].left(1).to_lower() + c["text"].substr(1) if c["state"] == "ok" else c["text"]], 25,
		COLORS[c["state"]] if c["state"] != "ok" else Kit.DIM, true)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(text)
	var to := trouble()
	if c["state"] == "ok" or to.is_empty():
		line.custom_minimum_size.y = 44
		return line
	line.add_child(Kit.label("Show me", 25, Kit.ACCENT))
	line.add_child(Kit.Icon.new("right", 30, Kit.ACCENT))
	return Kit.card_button(line, _follow.bind(to), Vector2(0, TAP if text.text.length() <= LONG else TAP + 32.0))


## The link the sentence is about, or {}.
func trouble() -> Dictionary:
	for how in ["bad", "low"]:
		for l in _last["links"]:
			if l["state"] == how and (l["cell"] != null or (l["build"] != "" and World.is_unlocked(l["build"]))):
				return l
	return {}


func _follow(l: Dictionary) -> void:
	if l["build"] != "":
		hud.show_piece(l["build"])
	elif l["cell"] != null:
		var b: Building = World.buildings.get(l["b"])
		hud.close_sheet()
		if b != null:
			hud.select_building(b)
		hud.go_to(l["cell"])


## The arrow between two links; red where the chain is broken.
class _Step extends Control:
	var _cut: bool

	func _init(cut: bool) -> void:
		_cut = cut
		custom_minimum_size = Vector2(16, 0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var m := size * 0.5
		if _cut:
			for i in [-1.0, 1.0]:
				draw_line(m + Vector2(-5, -5 * i), m + Vector2(5, 5 * i), Kit.BAD, 3.5, true)
		else:
			draw_polyline(PackedVector2Array([m + Vector2(-4, -8), m + Vector2(4, 0), m + Vector2(-4, 8)]), Kit.DIM, 3.5, true)
