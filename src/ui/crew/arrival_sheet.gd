extends "res://src/ui/sheet.gd"
## Two astronauts who would like to join, side by side. Choosing one lets them land and sends the other away.
## Closing the sheet keeps both waiting; the crew sheet opens it again.

const Parts := preload("res://src/ui/crew/parts.gd")
const FavouriteRow := preload("res://src/ui/band/favourite_row.gd")
const Portrait := preload("res://src/ui/crew/portrait.gd")
const HatIcon := preload("res://src/ui/crew/hat_icon.gd")
const Roles := preload("res://src/systems/crew/roles.gd")
const Traits := preload("res://src/data/traits.gd")

## Two astronauts take more room than other sheets have: the top is just below the line with the weather, and
## the guide's card makes way for it.
const TOP := 126.0

var _cost: HFlowContainer
var _note: Label
var _pair: HBoxContainer
var _buttons: HBoxContainer


func _init(h: Control) -> void:
	super(h, "Who should join?")
	var title: Control = head.get_child(0)
	head.remove_child(title)
	var words := Kit.column(0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(title)
	words.add_child(Kit.label("Pick the one whose strengths you need.", 26, Kit.DIM, true))
	head.add_child(words)
	head.move_child(words, 0)
	_pair = Kit.row(12)
	body.add_child(Kit.scroller(_pair))
	_cost = Kit.flow()
	body.add_child(_cost)
	_note = Kit.label("", 26, Kit.BAD, true)
	body.add_child(_note)
	_buttons = Kit.row(12)
	body.add_child(_buttons)


func refresh() -> void:
	anchor_top = 0.0
	offset_top = TOP
	var crew := Sim.sys("crew")
	var list: Array = crew.get("candidates") if crew != null and crew.get("candidates") != null else []
	if list.is_empty():
		hud.close_sheet.call_deferred()
		return
	var block: String = crew.arrival_block()
	Kit.sync(_pair, list.map(func(a: Object) -> int: return a.get_instance_id()), func() -> void:
		for a in list:
			_pair.add_child(_person(a)))
	Kit.sync(_buttons, [list.map(func(a: Object) -> int: return a.get_instance_id()), block], func() -> void:
		for i in list.size():
			var b := Kit.button("Choose", choose.bind(i), "Primary")
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.disabled = block != ""
			_buttons.add_child(b))
	_note.text = block
	_note.visible = block != ""
	_cost.visible = block == ""
	var cost: Dictionary = crew.arrival_cost()
	Kit.sync(_cost, cost, func() -> void:
		_cost.add_child(Kit.label("Supplies used", 26, Kit.DIM))
		for k in cost:
			_cost.add_child(Kit.chip(k, str(cost[k]))))


func _person(a: Object) -> Control:
	var card := Kit.panel(Kit.CARD, 18, 14)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.0
	# Both halves stay equally wide whatever is written in them.
	card.custom_minimum_size.x = 100
	var col := Kit.column(6)
	card.add_child(col)
	var top := Kit.row(10)
	var face := Portrait.new(a, 72)
	face.color = Kit.ACCENT
	top.add_child(face)
	var who := Kit.label(a.name, 30, Kit.TEXT, true)
	var words := Kit.column(-2)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_child(who)
	if a.get("life") != null and a.life.has("job"):
		words.add_child(Kit.label(String(a.life["job"]).left(1).to_upper() + String(a.life["job"]).substr(1), 24, Kit.DIM, true))
	top.add_child(words)
	col.add_child(top)
	col.add_child(FavouriteRow.new(a, true))
	if a.get("role") != null:
		var best := Roles.suggest(a)
		var hint := Kit.row(8)
		hint.add_child(HatIcon.new(best, 44))
		hint.add_child(Kit.label("Suggested: %s" % Roles.NAMES[best].to_lower(), 25, Kit.ACCENT, true))
		col.add_child(hint)
	for id in a.traits:
		var one := Kit.column(2)
		one.add_child(Parts.tag(id))
		one.add_child(Kit.label(Traits.ALL[id]["desc"], 24, Kit.DIM, true))
		col.add_child(one)
	# Pushes the skills to the same height on both sides.
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(gap)
	var skills := Parts.grid(1)
	skills.add_theme_constant_override("v_separation", 2)
	var meters := Parts.skill_grid(skills)
	for s in meters:
		meters[s].value = float(a.skills[s]) / 10.0
	col.add_child(skills)
	if a.get("life") != null and a.life.has("line"):
		col.add_child(Kit.label(a.life["line"], 24, Kit.TEXT, true))
	return card


func choose(index: int) -> void:
	var crew := Sim.sys("crew")
	var who: Object = crew.candidates[index] if index < crew.candidates.size() else null
	if who == null or not crew.choose_candidate(index):
		refresh()
		return
	hud.close_sheet()
	hud.go_to(who.pos)
