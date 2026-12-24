extends RefCounted
## Every building that has a sprite, on foundations that show its footprint, with its name.
## Extra arguments: --page=N (from 0), --turn=N (quarter turns of the view), --facing=N.

const PER_PAGE := 15


func setup(main: Node) -> void:
	var page := int(main.args.get("page", "0"))
	var facing := int(main.args.get("facing", "0"))
	World.seen.fill(1)
	World.terrain.fill(World.T.GROUND)
	World.decor.clear()
	World.deposits.clear()
	for id in World.buildings.keys():
		World.remove(World.buildings[id], false)
	main.view.reload()
	var ids: Array = Defs.buildings.keys().filter(func(id: String) -> bool: return Defs.buildings[id]["sprite"] != "")
	ids = ids.slice(page * PER_PAGE, (page + 1) * PER_PAGE)
	main.view.turn(int(main.args.get("turn", "0")))
	var labels: Array = []
	var mid := World.start_cell
	for i in ids.size():
		var def: Dictionary = Defs.buildings[ids[i]]
		var spot := Vector2((i % 3 - 1) * 5.0 + (i / 3 - 2) * 6.0, -(i % 3 - 1) * 5.0 + (i / 3 - 2) * 6.0)
		var c := mid + Vector2i(Iso.rot_vec(spot, (4 - main.view.rot) & 3).round())
		if def["height"] != "floor":
			for cell in Iso.cells(c, def["size"], facing):
				World.place("foundation", cell, 0, 0, true)
		if def.has("needs_deposit"):
			World.deposits[c] = {"item": def["needs_deposit"][0], "quality": 1, "found": true, "quality_known": true}
		var b := World.place(ids[i], c, facing, int(def["params"].get("level", 0)), true)
		if b == null:
			printerr("gallery could not place ", ids[i])
			continue
		labels.append([ids[i], b.centre()])
	main.view.overlay_painters.append(func(ci: CanvasItem) -> void:
		for l in labels:
			var p: Vector2 = main.view.cell_pos(l[1]) + Vector2(-150, 130)
			ci.draw_string(ThemeDB.fallback_font, p, l[0], HORIZONTAL_ALIGNMENT_CENTER, 300, 34))
	main.view.set_focus(Vector2(mid))
	main.view.set_zoom(0.4)
	if main.hud != null:
		main.hud.visible = false
