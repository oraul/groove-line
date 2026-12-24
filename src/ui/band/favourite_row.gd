extends HBoxContainer
## One line with a small picture: the instrument someone owns, or the one they long for.

const Kit := preload("res://src/ui/kit.gd")
const Shapes := preload("res://src/systems/band/shapes.gd")
const Owners := preload("res://src/systems/band/owners.gd")

var _newcomer: bool = false


## Leave out `a` for a row that is filled later with show_person(). `newcomer`: for someone who has not landed.
func _init(a: Object = null, newcomer: bool = false) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_newcomer = newcomer
	if a != null:
		show_person(a)


func show_person(a: Object) -> void:
	var band := Sim.sys("band")
	var text: Array = band.about(a, _newcomer) if band != null and a.get("owns") != null else ["", false]
	visible = text[0] != ""
	if not visible:
		return
	var item: String = Owners.item_of(a) if Owners.item_of(a) != "" else Owners.favourite(a)
	Kit.sync(self, [a.get_instance_id(), item, text], func() -> void:
		var wish: bool = text[1]
		add_child(Picture.new(item, 52.0, wish))
		add_child(Kit.label(text[0], 24, Kit.DIM if wish else Kit.TEXT, true)))


class Picture extends Control:
	var _item: String
	var _faint: bool

	func _init(item: String, px: float, faint: bool) -> void:
		_item = item
		_faint = faint
		custom_minimum_size = Vector2(px, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if faint:
			modulate = Color(1, 1, 1, 0.8)

	func _draw() -> void:
		Shapes.paint(self, _item, size * 0.5, minf(size.x, size.y) - 6.0, 0.0, Color(Shapes.RIM, 0.45 if _faint else 0.9))
