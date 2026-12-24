extends VBoxContainer
## The memorial at the bottom of the crew sheet: everyone the colony has lost, with what is kept of them.

const Kit := preload("res://src/ui/kit.gd")
const Portrait := preload("res://src/ui/crew/portrait.gd")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	visible = false


func refresh(people: Array) -> void:
	var lost := people.filter(func(a: Object) -> bool: return not a.alive)
	visible = not lost.is_empty()
	Kit.sync(self, lost.map(func(a: Object) -> int: return a.get_instance_id()), func() -> void:
		add_theme_constant_override("separation", 10)
		var title := Kit.label("Remembered", 30)
		title.custom_minimum_size.y = 52
		title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		add_child(title)
		for a in lost:
			add_child(_entry(a)))


func _entry(a: Object) -> Control:
	var card := Kit.panel(Kit.CARD, 18, 16)
	var col := Kit.column(8)
	card.add_child(col)
	var top := Kit.row(14)
	top.add_child(Portrait.new(a, 76))
	var head := Kit.column(0)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(Kit.label(a.name, 28))
	head.add_child(Kit.label(when(a), 25, Kit.DIM, true))
	top.add_child(head)
	col.add_child(top)
	if a.get("life") == null:
		return card
	if a.cause != "":
		col.add_child(Kit.label(a.cause, 25, Kit.TEXT, true))
	if a.life.has("line"):
		col.add_child(Kit.label(a.life["line"], 25, Kit.DIM, true))
	if not a.proud.is_empty():
		col.add_child(Kit.label("Proudest moment, day %d: %s" % [a.proud[0], a.proud[1]], 25, Kit.ACCENT, true))
	for w in a.farewell:
		col.add_child(Kit.label("%s: \"%s\"" % [w[0], w[1]], 25, Kit.TEXT, true))
	return card


static func when(a: Object) -> String:
	if a.get("died") == null or a.died <= 0:
		return "Lost in the early days"
	return "Day %d to day %d" % [a.arrived, a.died] if a.arrived > 0 else "Until day %d" % a.died
