extends PanelContainer
## Base of the panels that slide over the lower part of the map: a title, a close button and a body.
## Subclasses fill `body` and keep it current in refresh(), called when opened and a few times a second.

const Kit := preload("res://src/ui/kit.gd")

var hud: Control
var head: HBoxContainer
var body: VBoxContainer


func _init(h: Control, title: String) -> void:
	hud = h
	mouse_filter = Control.MOUSE_FILTER_STOP
	var all := Kit.column(8)
	add_child(all)
	head = Kit.row()
	all.add_child(head)
	var t := Kit.label(title, Kit.LARGE)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(t)
	head.add_child(Kit.icon_button("close", h.close_sheet, "", "Bare"))
	body = Kit.column(10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	all.add_child(body)


func refresh() -> void:
	pass


## A centred message for a sheet with nothing to list.
func empty_note(holder: Control, text: String) -> void:
	var l := Kit.label(text, Kit.BODY, Kit.DIM, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.y = 200
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	holder.add_child(l)
