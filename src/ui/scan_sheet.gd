extends "res://src/ui/sheet.gd"
## Choose what the hand scanner should look for.

var _who: Label
var _list: VBoxContainer


func _init(h: Control) -> void:
	super(h, "Scan")
	_who = Kit.label("", Kit.BODY, Kit.DIM, true)
	body.add_child(_who)
	_list = Kit.column(10)
	body.add_child(Kit.scroller(_list))


func refresh() -> void:
	var explore := Sim.sys("explore")
	var items: Array = explore.scannable() if explore != null and explore.has_method("scannable") else []
	var a: Object = hud.scanner_astronaut()
	_who.visible = not items.is_empty()
	_who.text = "%s will scan nearby ground. To send someone else, tap them on the map first." % a.name if a != null \
		else "Nobody can scan right now."
	Kit.sync(_list, [items, a != null], func() -> void:
		if items.is_empty():
			empty_note(_list, "Reach the first machines milestone to get the scanner.")
		for i in items:
			var line := Kit.row(16)
			line.add_child(ItemIcon.new(i, 52))
			var l := Kit.label(Defs.item_name(i), 28)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			line.add_child(l)
			line.add_child(Kit.Icon.new("scan", 44, Kit.DIM))
			var b := Kit.card_button(line, hud.scan_for.bind(i), Vector2(0, 92))
			b.disabled = a == null
			_list.add_child(b))
