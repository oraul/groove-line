extends RefCounted
## Every item at the size it has on a belt, on a strip in the colour of the belt, and at the size of a card.
## --palette=colony for the other set of colours, --only=instruments for instruments and sets, larger.
## --belts=1 sends the instruments along real belts instead.

const Palette := preload("res://src/view/palette.gd")
const Tokens := preload("res://src/view/tokens.gd")
const Belts := preload("res://tests/scenarios/belts_demo.gd")
## Drawings whose items are not in the tables yet.
const SPARE := {"xylophone": "b5793c", "harp": "e0b04a", "accordion": "c8323c", "saxophone": "e8b23a", "organ": "8a5a34"}


func setup(main: Node) -> void:
	for id in SPARE:
		if not Defs.items.has(id):
			Defs.add_item(id, {"name": id.capitalize(), "color": Color(SPARE[id]), "shape": id})
	if main.args.has("belts"):
		_belts(main)
		return
	var few: bool = main.args.get("only", "") == "instruments"
	var ids: Array = Defs.items.keys().filter(func(id: String) -> bool: return not few or Tokens.is_instrument(id) and not id.begins_with("tuned_") or Tokens.CASES.has(Tokens.shape_of(id)))
	var cols := 5 if few else 8
	var cell := Vector2(720.0 / cols, 190.0 if few else 104.0)
	var sheet := Control.new()
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.draw.connect(func() -> void:
		sheet.draw_rect(Rect2(0, 0, 720, 1280), Color(0.2, 0.17, 0.175))
		for i in ids.size():
			var at := Vector2(i % cols, i / cols) * cell
			var mid := at.x + cell.x * 0.5
			sheet.draw_rect(Rect2(at + Vector2(0, 2), Vector2(cell.x, 34)), Palette.of("belt_surface"))
			Art.draw_item(sheet, ids[i], Vector2(mid, at.y + 19), 25.0)
			var big := 96.0 if few else 42.0
			Art.draw_item(sheet, ids[i], Vector2(mid, at.y + 46 + big * 0.5), big)
			sheet.draw_string(ThemeDB.fallback_font, Vector2(at.x, at.y + cell.y - 4), Defs.item_name(ids[i]), HORIZONTAL_ALIGNMENT_CENTER, cell.x, 15 if few else 11))
	main.hud.get_parent().add_child(sheet)


func _belts(main: Node) -> void:
	World.seen.fill(1)
	World.terrain.fill(World.T.GROUND)
	World.decor.clear()
	World.deposits.clear()
	for id in World.buildings.keys():
		World.remove(World.buildings[id], false)
	main.view.reload()
	Belts.register()
	var ids: Array = Tokens.INSTRUMENTS + Tokens.CASES.keys()
	ids.erase("instrument")
	for i in ids.size():
		var at := World.start_cell + Vector2i((i % 2) * 5 - 5, i / 2 - 6)
		World.place("t_src", at, 0, 0, true).outbuf[ids[i]] = 1000
		for x in 3:
			World.place("t_belt", at + Vector2i(x + 1, 0), 0, 0, true)
	Sim.step(120)
	main.view.set_focus(Vector2(World.start_cell))
	main.view.set_zoom(0.8)
	main.hud.visible = false
