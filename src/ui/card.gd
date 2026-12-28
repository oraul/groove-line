extends PanelContainer
## The card for whatever is selected: a building, an astronaut or a deposit. It sits above the bottom
## bar, grows with its content up to MAX_BODY and scrolls beyond that. Each block is rebuilt only when
## it changes.

const Kit := preload("res://src/ui/kit.gd")
const Words := preload("res://src/systems/production/words.gd")
const Tool := preload("res://src/ui/tool.gd")
const Sides := preload("res://src/ui/sides.gd")
const CrewSheet := preload("res://src/ui/crew_sheet.gd")
const PersonPanel := preload("res://src/ui/crew/person_panel.gd")
const Portrait := preload("res://src/ui/crew/portrait.gd")
const Roles := preload("res://src/systems/crew/roles.gd")
const StorePanel := preload("res://src/ui/store_panel.gd")
const HelpBar := preload("res://src/ui/help_bar.gd")
const Move := preload("res://src/systems/logistics/move.gd")
const MAX_BODY := 520.0
const TONES := {"good": Kit.GOOD, "bad": Kit.BAD, "wait": Kit.ACCENT, "choose": Kit.BLUE}
const QUALITY := ["Poor deposit, mined at half speed.", "Normal deposit.", "Rich deposit, mined at double speed."]

var hud: Control
var building: Building = null
var astronaut: Object = null
var deposit := Vector2i(-1, -1)
var _choosing: bool = false

var _picture: HBoxContainer
var _title: Label
var _tag: Label
var _scroll: ScrollContainer
var _body: VBoxContainer
var _text: VBoxContainer
var _people: HFlowContainer
var _sides: VBoxContainer
var _items: VBoxContainer
var _recipes: VBoxContainer
var _bars: VBoxContainer
var _help: HelpBar
## What a building offers, above the row of what can be done with any piece.
var _offers: GridContainer
var _buttons: GridContainer
var _food: CrewSheet.Meter
var _water: CrewSheet.Meter
var _person: PersonPanel
var _store: StorePanel


func _init(h: Control) -> void:
	hud = h
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var all := Kit.column(8)
	add_child(all)
	var head := Kit.row(12)
	all.add_child(head)
	_picture = Kit.row(0)
	head.add_child(_picture)
	var names := Kit.column(0)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	_title = Kit.label("", 30, Kit.TEXT, true)
	_tag = Kit.label("", 26, Kit.DIM, true)
	names.add_child(_title)
	names.add_child(_tag)
	head.add_child(names)
	head.add_child(Kit.icon_button("close", h.clear_selection, "", "Bare"))
	_body = Kit.column(12)
	_scroll = Kit.scroller(_body)
	_scroll.size_flags_vertical = Control.SIZE_FILL
	all.add_child(_scroll)
	_bars = Kit.column(10)
	_food = CrewSheet.Meter.new("food", Kit.ACCENT, 300)
	_water = CrewSheet.Meter.new("water", Kit.BLUE, 300)
	_bars.add_child(_food)
	_bars.add_child(_water)
	_person = PersonPanel.new()
	_person.visible = false
	_text = Kit.column(4)
	_people = Kit.flow()
	_people.visible = false
	_sides = Kit.column(0)
	_items = Kit.column(8)
	_recipes = Kit.column(8)
	_store = StorePanel.new(h)
	_store.visible = false
	for c in [_text, _people, _bars, _person, _store, _sides, _items, _recipes]:
		_body.add_child(c)
	_help = HelpBar.new()
	all.add_child(_help)
	_offers = GridContainer.new()
	_buttons = GridContainer.new()
	for g: GridContainer in [_offers, _buttons]:
		g.columns = 2
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		all.add_child(g)


func show_building(b: Building) -> void:
	_reset()
	building = b
	hud.view.pads.skip = b
	_choosing = b.recipe == ""
	visible = true
	refresh()


func show_astronaut(a: Object) -> void:
	_reset()
	astronaut = a
	visible = true
	refresh()


func show_deposit(c: Vector2i) -> void:
	_reset()
	deposit = c
	visible = true
	refresh()


func close() -> void:
	_reset()
	visible = false


func _reset() -> void:
	building = null
	hud.view.pads.skip = null
	_sides.visible = false
	astronaut = null
	deposit = Vector2i(-1, -1)
	_person.visible = false
	_store.visible = false
	_store.building = null
	_people.visible = false
	_help.show_for(null)
	_offers.visible = false
	_choosing = false
	_scroll.scroll_vertical = 0


## Keeps the card as tall as its content allows. Called every frame while it is open.
func fit() -> void:
	var want := minf(_body.get_combined_minimum_size().y, MAX_BODY - (HelpBar.HEIGHT if _help.visible else 0.0))
	if absf(_scroll.custom_minimum_size.y - want) > 0.5:
		_scroll.custom_minimum_size.y = want


func refresh() -> void:
	if not visible:
		return
	if building != null:
		_refresh_building()
	elif astronaut != null:
		_refresh_astronaut()
	elif deposit.x >= 0:
		_refresh_deposit()


func _set_text(lines: Array) -> void:
	lines = lines.filter(func(l: Array) -> bool: return l[0] != "")
	Kit.sync(_text, lines.map(func(l: Array) -> Array: return [l[0], l[1]]), func() -> void:
		for l in lines:
			_text.add_child(Kit.label(l[0], 26, l[1], true)))
	_text.visible = not lines.is_empty()


func _set_picture(key: Variant, make: Callable) -> void:
	Kit.sync(_picture, key, func() -> void: _picture.add_child(make.call()))


## list: [[id, text, kind, callable]]
func _set_buttons(list: Array, holder: GridContainer = _buttons) -> void:
	Kit.sync(holder, list.map(func(e: Array) -> Array: return [building.id if building != null else 0, e[0], e[1], e[2]]), func() -> void:
		for e in list:
			var b := Kit.button(e[1], e[3], e[2])
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			# Long labels take a second line.
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			holder.add_child(b)
		holder.columns = 1 if list.size() == 1 else (3 if astronaut != null and list.size() == 3 else 2)
		if building != null and holder == _buttons:
			holder.columns = maxi(1, list.size()))
	holder.visible = not list.is_empty()


# ---------------------------------------------------------------- building

func _refresh_building() -> void:
	var b := building
	_bars.visible = false
	_set_picture(["b", b.def_id], func() -> Control: return Kit.Icon.Piece.new(b.def, Vector2(100, 88)))
	_title.text = b.def["name"]
	var status := {}
	for s in Sim.systems:
		if status.is_empty() and s["obj"].has_method("status"):
			status = s["obj"].status(b)
	var state: Array = ["Waiting for room", Kit.ACCENT] if b.cls() == "pile" else ["Built", Kit.DIM] if status.is_empty() else [status["text"], TONES[status["kind"]]]
	if b.remove_marked:
		state = ["Being taken down", Kit.BAD]
	elif not b.built:
		state = ["Waiting for parts", Kit.BLUE] if not b.wants.is_empty() else ["Being built, %d%%" % int(b.progress * 100.0), Kit.BLUE]
	elif not b.powered and status.is_empty():
		state = ["No power, running slowly", Kit.BAD]
	_tag.text = state[0]
	_tag.add_theme_color_override("font_color", state[1])
	var lines: Array = [[str(b.def.get("desc", "")), Kit.DIM]]
	if not b.built:
		var crew := Sim.sys("crew")
		if crew != null and crew.has_method("site_status"):
			lines.append([str(crew.site_status(b)), Kit.TEXT])
	var machines := Sim.sys("machines")
	for s in Sim.systems:
		if s["obj"].has_method("describe") and (s["obj"] != machines or status.get("kind", "") == "good"):
			lines.append([str(s["obj"].describe(b)), Kit.TEXT])
	if not status.is_empty():
		lines.append([status["why"], Kit.TEXT])
		if machines != null and machines.has_method("work_text"):
			lines.append([machines.work_text(b), Kit.TEXT])
	_set_text(lines)
	_refresh_people(b)
	_refresh_sides(b)
	_store.visible = StorePanel.shows(b)
	if _store.visible:
		_store.show_store(b)
	_refresh_items(b)
	_refresh_recipes(b)
	var list: Array = []
	if not status.is_empty() and status["cause"] != null:
		list.append(["_cause:%d" % status["cause"].id, status["label"], "Primary", _go_to.bind(status["cause"])])
	elif not status.is_empty() and status["sheet"] != "":
		list.append(["_sheet:" + status["sheet"], status["label"], "Primary", hud.open_sheet.bind(status["sheet"])])
	for s in Sim.systems:
		if s["obj"].has_method("actions"):
			for a in s["obj"].actions(b):
				# The list above already offers the recipes.
				if String(a["id"]).begins_with("recipe:"):
					continue
				list.append([a["id"], a["label"], "", _do_action.bind(s["obj"], b, a["id"])])
	var below := World.buried_at(b.cell) if b.level == 0 and b.size() == Vector2i.ONE else null
	if below != null and below != b:
		list.append(["_below", "Cable below", "", hud.select_building.bind(below)])
	if b.cls() == "music_spot" and b.built and Sim.sys("band") != null:
		list.append(["_songbook", "Songbook", "", hud.show_songbook])
	_set_buttons(list, _offers)
	_help.show_for(b)
	list = []
	if b.def.get("rotatable", true) and not b.remove_marked:
		list.append(["_rotate", "Rotate", "", _rotate])
	if Move.offers(b):
		list.append(["_move", "Move", "", hud.start_move.bind(b)])
	if Move.offers_copy(b):
		list.append(["_copy", "Copy", "", hud.start_copy.bind(b)])
	if not Tool.KEEP_CLASSES.has(b.cls()):
		if b.remove_marked:
			list.append(["_keep", "Keep it", "", _remove])
		else:
			list.append(["_remove", "Remove" if b.built else "Cancel blueprint", "Danger", _remove])
	_set_buttons(list)


## Who is inside, each a button that opens their card.
func _refresh_people(b: Building) -> void:
	var crew := Sim.sys("crew")
	var who: Array = crew.inside(b) if crew != null and crew.has_method("inside") else []
	var key := who.map(func(a: Object) -> Array: return [a.get_instance_id(), crew.doing_inside(a)])
	Kit.sync(_people, [b.id, key], func() -> void:
		_people.add_child(Kit.label("Inside:", 26, Kit.DIM))
		for i in who.size():
			var what: String = key[i][1]
			_people.add_child(Kit.button(who[i].name + (" (%s)" % what if what != "" else ""), hud.select_astronaut.bind(who[i]))))
	_people.visible = not who.is_empty()


func _do_action(system: Object, b: Building, id: String) -> void:
	system.do_action(b, id)
	hud.forget_stock()
	refresh()


## Opens the card of another building and brings it into view.
func _go_to(b: Building) -> void:
	if World.buildings.get(b.id) == b:
		hud.select_building(b)
		hud.go_to(b.centre())


func _remove() -> void:
	var b := building
	hud.notify(Tool.remove_or_keep(b))
	if building != null:
		refresh()


func _rotate() -> void:
	var can := World.can_rotate(building)
	if can["ok"]:
		World.rotate(building)
		refresh()
	else:
		hud.notify(can["reason"])


## Where goods go in and come out, as seen on the screen right now.
func _refresh_sides(b: Building) -> void:
	var rot: int = hud.view.rot
	_sides.visible = not b.def["ports"].is_empty()
	if not _sides.visible:
		return
	Kit.sync(_sides, [b.id, b.facing, rot], func() -> void:
		var line := Kit.row(14)
		line.add_child(Sides.Plan.new(b, rot))
		var words := Kit.column(0)
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for t in side_words(b, rot):
			words.add_child(Kit.label(t[0], 26, t[1], true))
		line.add_child(words)
		_sides.add_child(line))


## [[text, colour]], such as "In: upper left side."
static func side_words(b: Building, rot: int) -> Array:
	var out: Array = []
	var ports := b.ports()
	for e in [["in", "In"], ["out", "Out"]]:
		var at := Sides.where(ports, e[0], rot)
		if at != "":
			out.append(["%s: %s." % [e[1], at], Sides.color(e[0])])
	if ports.any(func(p: Dictionary) -> bool: return p["kind"] == "pipe"):
		out.append([Sides.PIPE_NOTE, Kit.DIM])
	return out


func _refresh_items(b: Building) -> void:
	var groups: Array = []
	if not b.wants.is_empty():
		groups.append(["Still needs", b.wants])
	if b.built:
		groups.append_array([["Going in", b.inbuf], ["Coming out", b.outbuf]])
		# The canteen says it in words, storage has its own list.
		if b.cls() != "canteen" and not StorePanel.shows(b):
			groups.append(["In stock", b.inv])
	groups = groups.filter(func(g: Array) -> bool: return not g[1].is_empty())
	Kit.sync(_items, groups, func() -> void:
		for g in groups:
			var line := Kit.row(14)
			var l := Kit.label(g[0], 26, Kit.DIM)
			l.custom_minimum_size.x = 150
			l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			line.add_child(l)
			var f := Kit.flow()
			f.add_theme_constant_override("h_separation", 18)
			for k in g[1]:
				f.add_child(Kit.chip(k, "%s %s" % [g[1][k], Words.many(k)]))
			line.add_child(f)
			_items.add_child(line))
	_items.visible = not groups.is_empty()


static func recipe_ids(b: Building) -> Array:
	var machines := Sim.sys("machines")
	if machines != null and machines.has_method("recipes_for"):
		return machines.recipes_for(b)
	return Defs.recipes_for(b.def.get("machine", "")).filter(func(r: String) -> bool: return World.unlocked_recipes.has(r))


func _refresh_recipes(b: Building) -> void:
	_recipes.visible = b.cls() == "machine"
	if not _recipes.visible:
		return
	var ids := recipe_ids(b)
	Kit.sync(_recipes, [b.id, ids, b.recipe, _choosing, b.powered], func() -> void:
		if ids.is_empty() and b.recipe == "":
			_recipes.add_child(Kit.label("Nothing it can make is unlocked yet.", 26, Kit.DIM, true))
			return
		if b.recipe != "" and not _choosing:
			_recipes.add_child(_recipe_row(b.recipe, false, _toggle_choosing, "Change"))
			return
		_recipes.add_child(Kit.label("Choose what to make. Numbers are per minute.", 26, Kit.DIM, true))
		for id in ids:
			_recipes.add_child(_recipe_row(id, id == b.recipe, choose_recipe.bind(id))))


func _toggle_choosing() -> void:
	_choosing = not _choosing
	refresh()


## Opens the list of what the selected machine can make.
func show_recipes() -> void:
	if building != null and building.cls() == "machine":
		_choosing = true
		refresh()


## Sets the selected machine's recipe.
func choose_recipe(id: String) -> void:
	if building == null:
		return
	var machines := Sim.sys("machines")
	if machines != null and machines.has_method("set_recipe"):
		machines.set_recipe(building, id)
	else:
		building.recipe = id
		World.building_changed.emit(building)
	_choosing = false
	_scroll.scroll_vertical = 0
	refresh()


func _recipe_row(id: String, chosen: bool, action: Callable, note: String = "") -> Button:
	var r: Dictionary = Defs.recipes[id]
	var col := Kit.column(2)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	var top := Kit.row(10)
	var name_label := Kit.label(r["name"], 26, Kit.ACCENT if chosen else Kit.TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	top.add_child(name_label)
	if note != "":
		top.add_child(Kit.label(note, 26, Kit.ACCENT))
	col.add_child(top)
	var line := Kit.row(16)
	for k in r["in"]:
		line.add_child(Kit.chip(k, _a_minute(id, "in", k), Kit.TEXT, 36))
	line.add_child(Kit.Icon.new("right", 30, Kit.DIM))
	for k in r["out"]:
		line.add_child(Kit.chip(k, _a_minute(id, "out", k), Kit.TEXT, 36))
	if note != "":
		line.add_child(Kit.label("a minute", 26, Kit.DIM))
	col.add_child(line)
	return Kit.card_button(col, action, Vector2(0, 100), "Chosen" if chosen else "")


## How much of an item the selected machine uses or makes in a minute with a recipe.
func _a_minute(recipe: String, io: String, item: String) -> String:
	var machines := Sim.sys("machines")
	if building == null or machines == null or not machines.has_method("amount_a_minute"):
		return str(Defs.recipes[recipe][io][item])
	var n: float = machines.amount_a_minute(building, recipe, io, item)
	return Words.number(roundf(n) if n >= 10.0 else snappedf(n, 0.1))


# ---------------------------------------------------------------- astronaut and deposit

func _refresh_astronaut() -> void:
	var a := astronaut
	var col := CrewSheet.state_color(a.state)
	var state: String = CrewSheet.STATE_TEXT.get(a.state, str(a.state).capitalize())
	if a.state == "fine" and CrewSheet.unwell(a) != "":
		col = Kit.BAD
		state = CrewSheet.unwell(a)
	if a.get("role") != null:
		if a.state == "fine" and state == CrewSheet.STATE_TEXT["fine"] and Roles.title(a) != "":
			state = Roles.title(a)
	_set_picture(["a", a.get_instance_id(), a.state, state, a.get("role")], func() -> Control:
		var face := Portrait.new(a, 88)
		face.color = col
		face.hurt = CrewSheet.unwell(a) != ""
		return face)
	_title.text = Roles.full_name(a) if a.get("role") != null else a.name
	_tag.text = state
	_tag.add_theme_color_override("font_color", col)
	_person.visible = a.alive and a.get("traits") != null
	if _person.visible:
		_person.show_person(a)
	_bars.visible = a.alive and not _person.visible
	_food.value = a.food
	_water.value = a.water
	_items.visible = false
	_recipes.visible = false
	if not a.alive:
		_set_text([["The colony remembers them.", Kit.DIM]])
		_set_buttons([])
		return
	var crew := Sim.sys("crew")
	var next: String = crew.outlook(a) if crew != null and crew.has_method("outlook") else ""
	_set_text([[str(a.job_text).trim_suffix(".") + ("." if a.job_text != "" else ""), Kit.TEXT], [next, Kit.DIM]])
	var list: Array = [["go", "Go here", "Primary", hud.start_go.bind(a)], ["find", "Find", "", func() -> void: hud.go_to(a.pos)]]
	var home: Building = World.buildings.get(a.get("home"))
	if home != null:
		list.append(["home", "Show home", "", func() -> void:
			hud.select_building(home)
			hud.go_to(home.centre())])
	var band := Sim.sys("band")
	if band != null and a.get("owns") != null and band.can_give(a):
		list.append(["give", band.give_label(a), "", func() -> void:
			band.give(a)
			hud.forget_stock()
			refresh()])
	_set_buttons(list)


func _refresh_deposit() -> void:
	var d: Dictionary = World.deposits.get(deposit, {})
	if d.is_empty():
		hud.clear_selection()
		return
	_bars.visible = false
	_items.visible = false
	_recipes.visible = false
	_set_picture(["d", d["item"]], func() -> Control: return ItemIcon.new(d["item"], 76))
	_title.text = Defs.item_name(d["item"])
	_tag.text = "Deposit"
	_tag.add_theme_color_override("font_color", Kit.DIM)
	_set_text([[QUALITY[clampi(int(d.get("quality", 1)), 0, 2)] if d.get("quality_known", false)
		else "Quality unknown. Send an astronaut to stand on it.", Kit.TEXT]])
	_set_buttons([])
