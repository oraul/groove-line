extends "res://src/ui/tool.gd"
## The way the game itself would bring power to one or more buildings: shown on the map with what it costs, and laid with
## one tap. The map can be moved meanwhile. The way is thought out by the power system, plan_connect().

var list: Array = []
var way: Dictionary = {}
var _cost: Dictionary = {}
var _changes: int = -1


static func find(who: Array) -> Dictionary:
	return Sim.sys("power").plan_connect(who)


func start_connect(who: Array, found: Dictionary) -> void:
	mode = "connect"
	list = who
	level = 0
	_take(found)


## Brings all of it into the free part of the screen, from farther away when it is long.
func frame() -> void:
	var box := Rect2()
	var first := true
	var cells: Array = []
	for b: Building in list:
		cells.append(b.centre())
	for s in way["plan"].steps:
		cells.append_array(s["path"].map(func(c: Vector2i) -> Vector2: return Vector2(c)))
		if s["box"] != NONE:
			cells.append(Vector2(s["box"]))
	for c: Vector2 in cells:
		var at := Rect2(Iso.to_screen(c, view.rot), Vector2.ZERO)
		box = at if first else box.merge(at)
		first = false
	box = box.grow(90.0)
	# Between the coach's card and the panel of the tool.
	var free := Rect2(0, hud.size.y * 0.2, hud.size.x, hud.size.y * 0.42)
	view.set_zoom(minf(view.zoom, minf(free.size.x / box.size.x, free.size.y / box.size.y)))
	hud.go_to(Iso.to_cell(box.get_center() + (hud.size * 0.5 - free.get_center()) / view.zoom, view.rot))


func _take(found: Dictionary) -> void:
	way = found
	# Not the cable itself: whoever explains how to lay one has nothing to say here.
	def_id = "connect"
	def = Defs.buildings[way["cable"]].duplicate()
	def["name"] = "Connect power"
	_cost = way["plan"].cost(way["cable"], way["box"])
	_changes = Sim.sys("power").changes
	ok = not way["plan"].steps.is_empty()
	reason = way["reason"]


## Thinks again when the cables or what stands in the way have changed.
func refresh() -> void:
	if _changes != Sim.sys("power").changes or not way["plan"].still_fits() or not list.all(_is_there):
		list = list.filter(_is_there)
		_take(find(list))


static func _is_there(b: Building) -> bool:
	return World.buildings.get(b.id) == b


func wants_drag() -> bool:
	return false


func can_change_level() -> bool:
	return false


func can_rotate() -> bool:
	return false


func can_undo() -> bool:
	return false


func price() -> Dictionary:
	return _cost


func can_confirm() -> bool:
	return ok


## A tap on the cable that is shown, or on what it leads to, says yes as well.
func confirms(c: Vector2i) -> bool:
	return ok and (list.any(func(b: Building) -> bool: return b.cells().has(c)) or
		way["plan"].steps.any(func(s: Dictionary) -> bool: return s["box"] == c or s["path"].has(c)))


func tap(_c: Vector2i) -> void:
	pass


func confirm() -> int:
	refresh()
	if not ok:
		return 0
	var made: Array = Sim.sys("power").connect_up(way)
	hud.forget_stock()
	hud.notify("The crew lays %s." % way["plan"].words() if made.any(func(b: Building) -> bool: return not b.built) else "Power is connected.")
	_finish()
	return made.size()


func step_back() -> bool:
	_finish()
	return true


func _finish() -> void:
	var one: Building = list[0] if list.size() == 1 else null
	hud.end_tool()
	if one != null and _is_there(one):
		hud.select_building(one)


## "3 copper ingots and 2 iron rods" that storage does not have, or "".
func _missing() -> String:
	var parts: Array = []
	for k in _cost:
		var n: int = int(_cost[k]) - World.stock(k)
		if n > 0:
			parts.append(_amount(k, n))
	return Words.list(parts)


static func _amount(item: String, n: int) -> String:
	return "%d %s" % [n, Words.many(item) if n != 1 else Words.lower_first(Defs.item_name(item))]


func status() -> Array:
	if not ok:
		return [reason if reason != "" else "Nothing left to connect.", "bad"]
	var failed: int = way["failed"].size()
	var text := ""
	if list.size() > 1:
		text = "%s %s " % [Kit.count(list.size() - failed, "building"), "needs" if list.size() - failed == 1 else "need"]
	text += way["plan"].words()
	var short := _missing()
	if not _cost.is_empty() and short == "":
		text += ": " + Words.list(_cost.keys().map(func(k: String) -> String: return _amount(k, int(_cost[k]))))
	text += "."
	if failed > 0:
		text += " %d cannot be reached." % failed
	if short != "":
		return [text + " Still missing: %s. The crew builds it as they come in." % short, "info"]
	return [text + " Confirm to build.", "ok"]


func paint(ci: CanvasItem) -> void:
	for b: Building in list:
		if _is_there(b):
			outline(ci, view, Vector2(b.cell), Vector2(Iso.footprint(b.size(), b.facing)), b.level, NO if way["failed"].has(b) else OK, 3.0)
	for s in way["plan"].steps:
		for c in s["path"]:
			_diamond(ci, Vector2(c), 0, OK, 0.42)
	for s in way["plan"].steps:
		var line: Array = s["path"].map(func(c: Vector2i) -> Vector2: return Vector2(c))
		if not line.is_empty():
			for e in [[s["from"], 0], [s["to"], -1]]:
				var d := Grid.beside(s["path"][e[1]], e[0])
				if d >= 0:
					var rim: Vector2 = Vector2(s["path"][e[1]]) + Vector2(Iso.DIRS[d]) * 0.6
					if e[1] == 0: line.push_front(rim)
					else: line.append(rim)
			CablePainter.ghost(ci, view, line, view.clock)
	for s in way["plan"].steps:
		if s["box"] != NONE:
			_diamond(ci, Vector2(s["box"]), 0, OK, 0.42)
			CablePainter.box(ci, view.cell_pos(Vector2(s["box"])), Defs.buildings[way["box"]], 1.0, true, true, Color(0.72, 1.0, 0.75, 0.9))
