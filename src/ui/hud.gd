extends Control
## The whole phone interface: touch camera, tools and panels. Built in code. main.gd sets `view` and
## `main` before it enters the tree.
##
## Everything a finger can do is also a public method here (open_sheet, start_tool, tool_tap,
## tool_confirm, select_cell, ...), which is how tests and scenarios drive it. Other systems are
## optional: with none of them present the player can still look around and place blueprints.

const Kit := preload("res://src/ui/kit.gd")
const Tool := preload("res://src/ui/tool.gd")
const Sides := preload("res://src/ui/sides.gd")
const Gestures := preload("res://src/ui/gestures.gd")
const Alerts := preload("res://src/ui/alerts.gd")
const Card := preload("res://src/ui/card.gd")
const Dialog := preload("res://src/ui/dialog.gd")
const MoveTool := preload("res://src/ui/move_tool.gd")
const CopyTool := preload("res://src/ui/copy_tool.gd")
const ConnectTool := preload("res://src/ui/connect_tool.gd")
const HelpBar := preload("res://src/ui/help_bar.gd")
const Arrivals := preload("res://src/ui/crew/arrivals.gd")
const SHEETS := {
	"build": preload("res://src/ui/build_sheet.gd"), "crew": preload("res://src/ui/crew_sheet.gd"),
	"scan": preload("res://src/ui/scan_sheet.gd"), "stock": preload("res://src/ui/stock_sheet.gd"), "goals": preload("res://src/ui/goals_sheet.gd"),
	"arrival": preload("res://src/ui/crew/arrival_sheet.gd"),
	"production": preload("res://src/ui/production_sheet.gd"),
	"tickets": preload("res://src/ui/tickets_sheet.gd"),
}

## Kept clear for the home indicator.
const SAFE_BOTTOM := 34.0
const BAR_H := 154.0
const EDGE := 12.0
## On a wide screen the controls stay in a column of this width.
const MAX_WIDTH := 820.0
const REFRESH := 0.25
## How far above the finger an outline is held, so the thumb does not hide it.
const LIFT := Vector2(0, -90)
const PING_LIFE := 10.0

var view: WorldView
var main: Node
var tool: Tool = null
var sheet: Control = null
var sheet_name: String = ""
var card: Card
var dialog: Dialog
var alerts: Alerts
var muted: bool = false

var _col: Control
var _status: HFlowContainer
var _pause: Button
var _fast: Button
var _bar: Dictionary = {}
var _tool_panel: PanelContainer
var _tool_name: Label
var _tool_cost: HFlowContainer
var _tool_say: Label
var _tool_buttons: HBoxContainer
var _corner: VBoxContainer
var _arrows: Control
var _since: float = 0.0
var _last_speed: int = 1
var _glide := Vector2(-1, -1)
var _stock: Dictionary = {}
var _stock_ms: int = -10000
var _build_category: String = ""
## Ping key -> view clock when first seen.
var _ping_seen: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Kit.theme()
	var pad := Gestures.new()
	pad.hud = self
	add_child(pad)
	_arrows = Control.new()
	_arrows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_arrows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrows.draw.connect(_draw_arrows)
	add_child(_arrows)
	_col = Control.new()
	_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_col)
	_build_top()
	_build_corner()
	_build_tool_panel()
	card = Card.new(self)
	_dock(card)
	_build_bar()
	var arrivals := Arrivals.new(self)
	arrivals.mark(_bar["crew"])
	add_child(arrivals)
	dialog = Dialog.new(self)
	add_child(dialog)
	resized.connect(_layout)
	_layout()
	view.overlay_painters.append(_paint_selection)
	World.alert.connect(func(kind: String, text: String, cell: Vector2i) -> void: alerts.push(kind, text, cell))
	World.building_removed.connect(_on_removed)
	World.unlocks_changed.connect(_refresh_soon)
	World.world_reset.connect(reset)
	Sim.speed_changed.connect(_show_speed)
	var progress := Sim.sys("progress")
	if progress != null and progress.has_signal("game_won"):
		progress.connect("game_won", show_won)
	_show_speed(Sim.speed)
	refresh()
	var args: Dictionary = main.args if main != null and main.get("args") != null else {}
	# Tests and screenshots start straight in the game.
	if not (args.has("test") or args.has("shot")) and (Sim.time < 1.0 or not main.has_save()):
		show_welcome()


func _exit_tree() -> void:
	if view != null and is_instance_valid(view):
		view.overlay_painters.erase(_paint_selection)
		if tool != null:
			view.overlay_painters.erase(tool.paint)


## Forgets everything tied to the old world: selection, tool, sheets and messages.
func reset() -> void:
	end_tool()
	close_sheet()
	clear_selection()
	alerts.clear()
	_ping_seen.clear()
	_glide = Vector2(-1, -1)
	forget_stock()
	_refresh_soon()


# ---------------------------------------------------------------- building the fixed parts

func _build_top() -> void:
	var top := Kit.row(8)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = EDGE; top.offset_right = -EDGE; top.offset_top = EDGE; top.offset_bottom = EDGE + Kit.TAP
	_col.add_child(top)
	var strip := Kit.panel(Kit.PANEL, 22, 12)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_status = Kit.flow()
	_status.add_theme_constant_override("h_separation", 18)
	_status.size_flags_horizontal = Control.SIZE_FILL
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.custom_minimum_size.y = 64
	_status.alignment = FlowContainer.ALIGNMENT_CENTER
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	strip.add_child(_status)
	top.add_child(strip)
	_pause = _map_button("pause", toggle_pause)
	top.add_child(_pause)
	_fast = _map_button("play", cycle_speed, "1x")
	top.add_child(_fast)
	top.add_child(_map_button("menu", show_menu))
	alerts = Alerts.new()
	alerts.hud = self
	alerts.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	alerts.offset_left = EDGE; alerts.offset_right = -EDGE
	alerts.offset_top = EDGE + Kit.TAP + 8
	_col.add_child(alerts)


## A button that floats over the map, so it carries its own dark backing.
func _map_button(icon: String, action: Callable, text: String = "") -> Button:
	var b := Kit.icon_button(icon, action, text)
	for s in [["normal", Kit.PANEL], ["hover", Kit.PANEL], ["pressed", Kit.BUTTON_DOWN]]:
		b.add_theme_stylebox_override(s[0], Kit.box(s[1], 22, 10))
	return b


func _build_corner() -> void:
	_corner = Kit.column(10)
	_corner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_corner.offset_right = -EDGE; _corner.offset_left = -EDGE
	_corner.add_child(_map_button("home", go_home))
	_corner.add_child(_map_button("turn_view", turn_view))
	_col.add_child(_corner)


func _build_tool_panel() -> void:
	_tool_panel = PanelContainer.new()
	_tool_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_tool_panel.visible = false
	var col := Kit.column(8)
	_tool_panel.add_child(col)
	var top := Kit.row(14)
	_tool_name = Kit.label("", 28)
	top.add_child(_tool_name)
	_tool_cost = Kit.flow()
	_tool_cost.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tool_cost.alignment = FlowContainer.ALIGNMENT_END
	top.add_child(_tool_cost)
	col.add_child(top)
	_tool_say = Kit.label("", 26, Kit.TEXT, true)
	col.add_child(_tool_say)
	_tool_buttons = Kit.row(8)
	col.add_child(_tool_buttons)
	_dock(_tool_panel)


## Pins a panel above the bottom bar, growing upwards with its content.
func _dock(p: Control) -> void:
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_left = 8; p.offset_right = -8
	p.offset_top = -BAR_H - 8; p.offset_bottom = -BAR_H - 8
	_col.add_child(p)


func _build_bar() -> void:
	var back := Panel.new()
	back.add_theme_stylebox_override("panel", Kit.box(Kit.PANEL, 0, 0))
	back.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	back.offset_top = -BAR_H
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	_col.add_child(back)
	var line := Kit.row(6)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 8; line.offset_right = -8; line.offset_top = 8; line.offset_bottom = -SAFE_BOTTOM
	back.add_child(line)
	for e in [["build", "Build"], ["remove", "Remove"], ["crew", "Crew"], ["stock", "Stock"], ["scan", "Scan"], ["goals", "Goals"]]:
		var b := Kit.icon_button(e[0], _bar_pressed.bind(e[0]), e[1], "Bare", Vector2(Kit.TAP, 108))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(b)
		_bar[e[0]] = b


func _layout() -> void:
	var wide := minf(size.x, MAX_WIDTH)
	_col.position = Vector2((size.x - wide) * 0.5, 0)
	_col.size = Vector2(wide, size.y)


func _bar_pressed(what: String) -> void:
	if what == "remove":
		if tool != null and tool.mode.begins_with("remove"):
			end_tool()
		else:
			start_remove()
	elif sheet_name == what:
		close_sheet()
	else:
		open_sheet(what)


# ---------------------------------------------------------------- frame and refresh

func _process(delta: float) -> void:
	if _glide.x >= 0:
		view.set_focus(view.focus.lerp(_glide, 1.0 - exp(-delta * 9.0)))
		if view.focus.distance_to(_glide) < 0.02:
			_glide = Vector2(-1, -1)
	view.work_light = tool != null or (card.visible and card.building != null)
	if card.visible:
		card.fit()
	var dock: Control = card if card.visible else (_tool_panel if _tool_panel.visible else null)
	_corner.visible = sheet == null and not (dock == card and card.size.y > size.y * 0.55)
	var lift := BAR_H + EDGE + (dock.size.y + 8 if dock != null else 0.0)
	_corner.offset_bottom = -lift
	_corner.offset_top = -lift
	_watch_pings()
	_since += delta
	if _since >= REFRESH:
		refresh()


## Brings every open panel up to date. Runs a few times per second and after each action.
func refresh() -> void:
	_since = 0.0
	_refresh_status()
	if tool != null:
		tool.refresh()
		_refresh_tool()
	if sheet != null:
		sheet.refresh()
	card.refresh()


func _refresh_soon() -> void:
	_since = REFRESH


func _refresh_status() -> void:
	var parts: Array = [["sun", "Day %d" % (int(Sim.time / Sim.DAY) + 1), Kit.TEXT]]
	var crew := Sim.sys("crew")
	if crew != null and crew.get("astronauts") != null:
		var alive := 0
		var trouble := false
		for a in crew.astronauts:
			if a.alive:
				alive += 1
				trouble = trouble or a.state != "fine"
		parts.append(["crew", "%d/%d" % [alive, crew.beds() if crew.has_method("beds") else alive], Kit.BAD if trouble or alive == 0 else Kit.TEXT])
	var power := Sim.sys("power")
	if World.flags.has("power_grid") and power != null and power.has_method("summary") \
			and (not power.has_method("grid_active") or power.grid_active()):
		var s: Dictionary = power.summary()
		var use := float(s.get("use", 0.0))
		var gen := float(s.get("gen", 0.0))
		parts.append(["bolt", "%d/%d W" % [roundi(use), roundi(gen)], Kit.BAD if use > gen + 0.01 else Kit.TEXT])
	Kit.sync(_status, parts, func() -> void:
		for p in parts:
			var h := Kit.row(5)
			h.add_child(Kit.Icon.new(p[0], 30, Kit.ACCENT if p[2] == Kit.TEXT else p[2]))
			h.add_child(Kit.label(p[1], 26, p[2]))
			_status.add_child(h))
	for k in _bar:
		var on: bool = k == sheet_name or (k == "stock" and sheet_name in ["production", "tickets"]) or (k == "remove" and tool != null and tool.mode.begins_with("remove")) \
			or (k == "build" and tool != null and tool.def_id != "")
		var c: Color = Kit.ACCENT if on else Kit.TEXT
		_bar[k].get_meta("icon").color = c
		_bar[k].get_meta("label").add_theme_color_override("font_color", c)


## Colony stock per item, counted at most a few times per second.
func stock_totals() -> Dictionary:
	var now := Time.get_ticks_msec()
	if now - _stock_ms > 400:
		_stock_ms = now
		_stock = {}
		for c in World.STORAGE_CLASSES:
			for b in World.of_class(c):
				for k in b.inv:
					_stock[k] = int(_stock.get(k, 0)) + int(b.inv[k])
	return _stock


## Counts the stock again at the next refresh.
func forget_stock() -> void:
	_stock_ms = -10000


func affordable(cost: Dictionary, have: Dictionary) -> bool:
	for k in cost:
		if int(have.get(k, 0)) < int(cost[k]):
			return false
	return true


## Shows a cost as item pictures with numbers. What is short turns red as "have/need"; with
## always_have the stock is shown for everything.
func fill_cost(holder: Control, cost: Dictionary, have: Dictionary, always_have: bool = false, times: int = 1) -> void:
	var parts: Array = []
	for k in cost:
		var need := int(cost[k]) * times
		var got := int(have.get(k, 0))
		var short := got < need
		parts.append([k, "%d/%d" % [mini(got, need), need] if short or always_have else str(need), Kit.BAD if short else (Kit.GOOD if always_have else Kit.TEXT)])
	Kit.sync(holder, parts, func() -> void:
		if parts.is_empty():
			holder.add_child(Kit.label("Free", 26, Kit.DIM))
		for p in parts:
			holder.add_child(Kit.chip(p[0], p[1], p[2])))


# ---------------------------------------------------------------- touch (called by the gesture pad)

func touch_began() -> void:
	_glide = Vector2(-1, -1)


func tap(pos: Vector2) -> void:
	if sheet != null:
		close_sheet()
	elif tool != null:
		tool_tap(Vector2i(cell_under(pos, tool.level).round()), pos)
	else:
		select_at(pos)


func drag(pos: Vector2, moved: Vector2, finished: bool) -> void:
	if tool != null and tool.wants_drag() and sheet == null:
		tool.drag(cell_under(pos + LIFT, tool.level), finished)
		_refresh_tool()
	else:
		pan(moved)


## Moves the map by a screen distance; the ground stays under the finger.
func pan(moved: Vector2) -> void:
	view.set_focus(view.focus - Iso.to_cell(moved / view.zoom, view.rot))


## Zooms by `ratio` and moves the map so what was under `from` is now under `to`.
func pinch(from: Vector2, to: Vector2, ratio: float) -> void:
	_glide = Vector2(-1, -1)
	var held := cell_under(from)
	view.set_zoom(view.zoom * ratio)
	view.set_focus(view.focus + held - cell_under(to))


## Fractional cell under a screen position with the camera as it is right now. (WorldView.cell_at
## uses the camera as it was last drawn.)
func cell_under(pos: Vector2, level: int = 0) -> Vector2:
	var world := (pos - get_viewport_rect().size * 0.5) / view.zoom + Iso.to_screen(view.focus, view.rot)
	return Iso.to_cell(world, view.rot, level)


# ---------------------------------------------------------------- camera

## Glides the camera to a cell. When a card is open the cell ends up in the free part of the screen.
func go_to(cell: Vector2) -> void:
	var up := 0.0
	if card.visible:
		up = minf((card.size.y + BAR_H) * 0.5, size.y * 0.3) - 40.0
	var target := cell + Iso.to_cell(Vector2(0, up) / view.zoom, view.rot)
	_glide = target.clamp(Vector2.ZERO, Vector2(World.W - 1, World.H - 1))


func go_home() -> void:
	var hubs := World.of_class("hub", false)
	go_to(hubs[0].centre() if not hubs.is_empty() else Vector2(World.start_cell))


func turn_view() -> void:
	view.turn(1)


func toggle_pause() -> void:
	if Sim.speed == 0:
		Sim.set_speed(_last_speed)
	else:
		Sim.set_speed(0)
		_save_now()


func _save_now() -> void:
	if main != null and main.has_method("autosave"):
		main.autosave()


func cycle_speed() -> void:
	Sim.set_speed(1 if Sim.speed == 0 else Sim.speed % 3 + 1)


func _show_speed(s: int) -> void:
	if s > 0:
		_last_speed = s
	_pause.get_meta("icon").icon = "play" if s == 0 else "pause"
	_pause.get_meta("icon").color = Kit.ACCENT if s == 0 else Kit.TEXT
	_fast.get_meta("icon").icon = "line" if s > 1 else "play"
	_fast.get_meta("label").text = "%dx" % _last_speed


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or dialog.visible:
		return
	var step := 90.0
	match event.keycode:
		KEY_LEFT, KEY_A: pan(Vector2(step, 0))
		KEY_RIGHT, KEY_D: pan(Vector2(-step, 0))
		KEY_UP, KEY_W: pan(Vector2(0, step))
		KEY_DOWN, KEY_S: pan(Vector2(0, -step))
		KEY_EQUAL, KEY_KP_ADD: pinch(size * 0.5, size * 0.5, 1.15)
		KEY_MINUS, KEY_KP_SUBTRACT: pinch(size * 0.5, size * 0.5, 1.0 / 1.15)
		KEY_Q: turn_view()
		KEY_R: tool_rotate()
		KEY_SPACE: toggle_pause()
		KEY_ENTER, KEY_KP_ENTER: tool_confirm()
		KEY_Z: tool_undo()
		KEY_H: go_home()
		KEY_ESCAPE:
			if tool != null: tool_cancel()
			elif sheet != null: close_sheet()
			else: clear_selection()


# ---------------------------------------------------------------- sheets

## name: "build", "crew", "stock", "production", "scan", "goals" or "arrival" (while candidates wait).
func open_sheet(what: String) -> void:
	end_tool()
	close_sheet()
	# The scan sheet uses the selected astronaut.
	if what != "scan" or card.astronaut == null:
		clear_selection()
	card.visible = false
	sheet = SHEETS[what].new(self)
	sheet_name = what
	if what == "build":
		sheet.category = _build_category
	sheet.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	sheet.offset_left = 8; sheet.offset_right = -8
	sheet.offset_bottom = -BAR_H - 8
	sheet.anchor_top = 0.27
	sheet.offset_top = 0
	_col.add_child(sheet)
	forget_stock()
	refresh()


## The panel open above the bottom bar, whoever it belongs to, or null.
func open_panel() -> Control:
	if sheet != null:
		return sheet
	if card.visible:
		return card
	var story: Object = get_meta("story") if has_meta("story") else null
	return story.card if story != null and story.card.is_visible_in_tree() else null


func close_sheet() -> void:
	if sheet == null:
		return
	if sheet_name == "build":
		_build_category = sheet.category
	sheet.queue_free()
	_col.remove_child(sheet)
	sheet = null
	sheet_name = ""
	if card.astronaut != null or card.building != null:
		card.visible = true
	_refresh_soon()


# ---------------------------------------------------------------- tools

func _enter_tool(kind: GDScript = Tool) -> void:
	end_tool()
	close_sheet()
	clear_selection()
	# The outline is placed for what the camera shows now.
	_glide = Vector2(-1, -1)
	tool = kind.new()
	tool.hud = self
	tool.view = view
	view.overlay_painters.append(tool.paint)
	_tool_panel.visible = true


## Takes up the tool for a building definition, with the outline in the middle of the free screen.
func start_tool(def_id: String) -> void:
	_enter_tool()
	tool.start_place(def_id, cell_under(Vector2(size.x * 0.5, size.y * 0.45), int(Defs.buildings[def_id]["params"].get("level", 0))))
	refresh()


## Lifts a building: its outline follows the finger until it is confirmed or cancelled.
func start_move(b: Building) -> void:
	var can := MoveTool.Move.can_lift(b)
	if not can["ok"]:
		notify(can["reason"])
		return
	_enter_tool(MoveTool)
	tool.start_move(b)
	refresh()


## Places more buildings like `b`, with its recipe and filter.
func start_copy(b: Building) -> void:
	_enter_tool(CopyTool)
	tool.start_copy(b, b.centre())
	refresh()


## Shows the cables that would bring power to some buildings; one more tap lays them.
func start_connect(list: Array) -> void:
	var way := ConnectTool.find(list)
	if way["plan"].steps.is_empty():
		notify(way["reason"] if way["reason"] != "" else "It has power already.")
		return
	_enter_tool(ConnectTool)
	tool.start_connect(list, way)
	tool.frame()
	refresh()


## Opens Build at the card of a definition, or Goals while it is not unlocked.
func show_piece(def_id: String) -> void:
	if not Defs.buildings.has(def_id):
		return
	if not World.is_unlocked(def_id):
		open_sheet("goals")
		return
	open_sheet("build")
	sheet.point_at(def_id)


func start_remove(area: bool = false) -> void:
	_enter_tool()
	tool.start_remove(area)
	refresh()


## The next tapped cell is where the astronaut goes.
func start_go(a: Object) -> void:
	_enter_tool()
	tool.start_go(a)
	refresh()


func end_tool() -> void:
	if tool == null:
		return
	view.overlay_painters.erase(tool.paint)
	var walker := tool.astronaut
	tool = null
	_tool_panel.visible = false
	if walker != null:
		select_astronaut(walker)
	_refresh_soon()


## Places a point, moves the outline or marks a building, depending on the tool. `pos` is where the
## finger was, which helps to hit tall pictures.
func tool_tap(cell: Vector2i, pos: Vector2 = Vector2(-1, -1)) -> void:
	if tool == null:
		return
	if tool.mode == "remove" and pos.x >= 0:
		var hit := building_under(pos)
		tool.toggle_remove(hit, cell if hit == building_at(cell) else tool.NONE)
	elif tool.mode == "route" and tool.is_cable() and pos.x >= 0 and tool.thing_on(cell) == null:
		# A tap on the picture of something that takes power means that building, also on a platform.
		var b := building_under(pos)
		var at := b.cell if b != null and tool.thing_on(b.cell) == b else cell
		if tool.confirms(at):
			tool_confirm()
		else:
			tool.tap(at)
	elif tool.mode == "route" and not tool.is_cable() and pos.x >= 0 and World.object_at(cell, tool.level) == null:
		# A tap on the picture of a machine means the machine, though the ground there lies behind it.
		var b := building_under(pos)
		var at := b.cell if b != null and b.level == tool.level and not b.def["ports"].is_empty() else cell
		if tool.confirms(at):
			tool_confirm()
		else:
			tool.tap(at)
	elif tool.confirms(cell):
		tool_confirm()
	else:
		tool.tap(cell)
	if tool != null:
		_refresh_tool()


func tool_move(cell: Vector2) -> void:
	if tool != null:
		tool.move_to(cell)
		_refresh_tool()


func tool_rotate() -> void:
	if tool != null:
		tool.rotate_piece()
		_refresh_tool()


## Returns how many pieces were placed or marked.
func tool_confirm() -> int:
	if tool == null:
		return 0
	var n := tool.confirm()
	_refresh_tool()
	return n


## First clears the chosen points; with none chosen it puts the tool away.
func tool_cancel() -> void:
	if tool != null and not tool.step_back():
		end_tool()
	elif tool != null:
		_refresh_tool()


func tool_undo() -> void:
	if tool != null:
		tool.undo()
		_refresh_tool()


func tool_level() -> void:
	if tool != null:
		tool.change_level()
		_refresh_tool()


func _refresh_tool() -> void:
	if tool == null:
		return
	var say := tool.status()
	_tool_say.text = say[0]
	_tool_say.add_theme_color_override("font_color", {"ok": Kit.GOOD, "bad": Kit.BAD}.get(say[1], Kit.DIM))
	_tool_cost.visible = tool.def_id != ""
	if tool.def_id != "":
		_tool_name.text = tool.def["name"] + (" (raised)" if tool.level == 1 and tool.def["height"] != "floor" else "")
		fill_cost(_tool_cost, tool.price(), stock_totals())
	else:
		_tool_name.text = "Go here" if tool.mode == "go" else "Remove"
	var mode := tool.mode
	Kit.sync(_tool_buttons, [mode, tool.can_change_level(), tool.can_rotate()], _fill_tool_buttons)
	for b in _tool_buttons.get_children():
		match b.get_meta("role"):
			"confirm": Kit.enable(b, tool.can_confirm())
			"undo": Kit.enable(b, tool.can_undo())


func _fill_tool_buttons() -> void:
	var list: Array = [["cancel", "close", "Cancel" if tool.mode != "remove" else "Done", tool_cancel, ""]]
	if tool.def_id != "" and tool.mode != "connect":
		list.append(["undo", "undo", "Undo", tool_undo, ""])
	if tool.can_change_level():
		list.append(["level", "level", "Level", tool_level, ""])
	if tool.can_rotate():
		list.append(["rotate", "rotate", "Rotate", tool_rotate, ""])
	if tool.mode.begins_with("remove"):
		list.append(["single", "single", "One", start_remove.bind(false), "Chosen" if tool.mode == "remove" else ""])
		list.append(["area", "area", "Area", start_remove.bind(true), "Chosen" if tool.mode == "remove_area" else ""])
	if tool.wants_drag() or tool.mode == "connect":
		list.append(["confirm", "check", "Confirm", tool_confirm, "Primary"])
	for e in list:
		var b := Kit.icon_button(e[1], e[3], e[2], e[4], Vector2(Kit.TAP, 104))
		b.set_meta("role", e[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if e[0] == "confirm":
			b.size_flags_stretch_ratio = 1.4
		_tool_buttons.add_child(b)


# ---------------------------------------------------------------- selection

## What stands on a cell, the raised level first, then floors and last what is buried.
func building_at(c: Vector2i) -> Building:
	for l in [1, 0]:
		var b := World.object_at(c, l)
		if b == null:
			b = World.floor_at(c, l)
		if b == null and l == 0:
			b = World.buried_at(c)
		if b != null:
			return b
	return null


## The building whose picture is at a screen position. Tall pieces reach up over the cells behind them.
func building_under(pos: Vector2) -> Building:
	var up := Vector2i(cell_under(pos, 1).round())
	if World.floor_at(up, 1) != null:
		var b := World.object_at(up, 1)
		return b if b != null else World.floor_at(up, 1)
	var here := World.object_at(Vector2i(cell_under(pos).round()))
	if here != null:
		return here
	var front := World.object_at(Vector2i(cell_under(pos + Vector2(0, 38) * view.zoom).round()))
	if front != null and front.def["height"] == "tall":
		return front
	var c := Vector2i(cell_under(pos).round())
	return World.floor_at(c) if World.floor_at(c) != null else World.buried_at(c)


func _astronaut_near(at: Vector2) -> Object:
	var crew := Sim.sys("crew")
	return crew.astronaut_near(at, 0.8) if crew != null and crew.has_method("astronaut_near") else null


## A tap on the building whose card is open helps it, like the button there. While it is being helped, nobody
## walking past takes the tap.
func _help_again(pos: Vector2) -> bool:
	var b := building_under(pos)
	if b == null or b != card.building:
		return false
	if not b.data.has("helped") and _astronaut_near(cell_under(pos)) != null:
		return false
	return HelpBar.push(b)


func select_at(pos: Vector2) -> void:
	if _help_again(pos):
		return
	# The body of an astronaut is above the cell the feet are on.
	for down in [0.0, 28.0]:
		var a := _astronaut_near(cell_under(pos + Vector2(0, down) * view.zoom))
		if a != null:
			select_astronaut(a)
			return
	var b := building_under(pos)
	if b != null:
		select_building(b)
	else:
		_select_ground(Vector2i(cell_under(pos).round()))


## Selects an astronaut, building or deposit on a cell; empty ground clears the selection.
func select_cell(cell: Vector2i) -> void:
	var a := _astronaut_near(Vector2(cell))
	if a != null:
		select_astronaut(a)
		return
	var b := building_at(cell)
	if b != null:
		select_building(b)
	else:
		_select_ground(cell)


func _select_ground(cell: Vector2i) -> void:
	clear_selection()
	if World.is_seen(cell) and World.deposits.get(cell, {}).get("found", false):
		card.show_deposit(cell)
		_uncover(Vector2(cell))


func select_building(b: Building) -> void:
	clear_selection()
	card.show_building(b)
	_uncover(b.centre())


func select_astronaut(a: Object) -> void:
	clear_selection()
	var crew := Sim.sys("crew")
	if crew != null:
		crew.set("selected", a)
	card.show_astronaut(a)
	_uncover(a.pos)


func clear_selection() -> void:
	var crew := Sim.sys("crew")
	if crew != null and card.astronaut != null:
		crew.set("selected", null)
	card.close()


## Moves the camera if the open card would hide a cell.
func _uncover(cell: Vector2) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if card.visible and tool == null and view.cell_to_screen(cell).y > card.global_position.y - 60.0:
		go_to(cell)


func _on_removed(b: Building) -> void:
	if card.building == b:
		clear_selection()


func _paint_selection(ci: CanvasItem) -> void:
	if card.building != null:
		var b := card.building
		Tool.outline(ci, view, Vector2(b.cell), Vector2(Iso.footprint(b.size(), b.facing)), b.level, Kit.ACCENT)
		Sides.selected(ci, view, b)
	elif card.astronaut != null and card.astronaut.get("inside") and World.buildings.has(card.astronaut.inside):
		var b: Building = World.buildings[card.astronaut.inside]
		Tool.outline(ci, view, Vector2(b.cell), Vector2(Iso.footprint(b.size(), b.facing)), b.level, Kit.ACCENT)
	elif card.astronaut != null:
		var a := card.astronaut
		var p := view.cell_pos(a.pos, float(a.level))
		var ring := Art._ellipse(p, 34.0, 17.0, 28)
		ring.append(ring[0])
		ci.draw_polyline(ring, Kit.ACCENT, 4.0 / view.zoom, true)
	elif card.deposit.x >= 0:
		Tool.outline(ci, view, Vector2(card.deposit), Vector2.ONE, 0, Kit.ACCENT)


# ---------------------------------------------------------------- scanning

## Who will scan: the selected astronaut, or the one nearest the middle of the screen.
func scanner_astronaut() -> Object:
	if card.astronaut != null and card.astronaut.alive:
		return card.astronaut
	var crew := Sim.sys("crew")
	if crew == null or crew.get("astronauts") == null:
		return null
	var best: Object = null
	for a in crew.astronauts:
		if a.alive and a.state != "collapsed" and (best == null or a.pos.distance_to(view.focus) < best.pos.distance_to(view.focus)):
			best = a
	return best


func scan_for(item: String) -> void:
	var explore := Sim.sys("explore")
	var a := scanner_astronaut()
	if explore == null or a == null:
		return
	close_sheet()
	var before := _pings().duplicate()
	explore.scan(a, item)
	var n := 0
	for p in _pings():
		if p["item"] == item and not before.has(p):
			n += 1
	if n == 0:
		notify("No %s found near %s." % [Defs.item_name(item).to_lower(), a.name])
	else:
		notify("%s found %s in %d %s." % [a.name, Defs.item_name(item).to_lower(), n, "place" if n == 1 else "places"])


func _pings() -> Array:
	var explore := Sim.sys("explore")
	var p: Variant = explore.get("pings") if explore != null else null
	return p if p is Array else []


func _watch_pings() -> void:
	var pings := _pings()
	if pings.is_empty() and _ping_seen.is_empty():
		return
	var live := {}
	for p in pings:
		var key := [p["cell"], p["item"], p.get("born", 0.0)]
		live[key] = _ping_seen.get(key, view.clock)
	_ping_seen = live
	_arrows.queue_redraw()


## Arrows at the edge of the screen towards fresh finds that are out of view.
func _draw_arrows() -> void:
	var top := alerts.offset_top + 56.0 + (alerts.size.y if alerts.get_child_count() > 0 else 0.0)
	var free := Rect2(_col.position.x + 60, top, _col.size.x - 120, maxf(size.y - top - BAR_H - 60, 40.0))
	var mid := free.get_center()
	var shown: Array[Vector2] = []
	for key in _ping_seen:
		var age: float = view.clock - _ping_seen[key]
		var at := view.cell_to_screen(Vector2(key[0]))
		if age > PING_LIFE or free.has_point(at):
			continue
		var d := at - mid
		var k := minf(free.size.x * 0.5 / maxf(absf(d.x), 0.01), free.size.y * 0.5 / maxf(absf(d.y), 0.01))
		var p := mid + d * k
		if shown.any(func(q: Vector2) -> bool: return q.distance_to(p) < 70.0):
			continue
		shown.append(p)
		var alpha := clampf(PING_LIFE - age, 0.0, 1.0)
		var dir := d.normalized()
		var side := dir.orthogonal()
		_arrows.draw_circle(p, 32, Color(Kit.PANEL, 0.9 * alpha), true, -1.0, true)
		_arrows.draw_colored_polygon(PackedVector2Array([p + dir * 50, p + dir * 33 + side * 14, p + dir * 33 - side * 14]), Color(Kit.ACCENT, alpha))
		if alpha > 0.5:
			Art.draw_item(_arrows, key[1], p, 36)


# ---------------------------------------------------------------- messages, dialogs and the rest

## A message from the interface itself, shown like any other alert.
func notify(text: String) -> void:
	alerts.push("info", text)


func show_welcome() -> void:
	dialog.welcome()


func show_menu() -> void:
	close_sheet()
	_save_now()
	dialog.menu()


func show_help() -> void:
	dialog.help()


## The tunes and songs of the band. With the id of a song of the player its workshop opens at once.
func show_songbook(song: int = -1) -> void:
	close_sheet()
	dialog.songbook(song)


func show_won() -> void:
	end_tool()
	close_sheet()
	dialog.won()


func close_dialog() -> void:
	dialog.close()


func set_muted(on: bool) -> void:
	muted = on
	var audio := Sim.sys("audio")
	if audio != null and audio.has_method("set_muted"):
		audio.set_muted(on)


func new_colony() -> void:
	randomize()
	main.new_game(randi())
	reset()
	Sim.set_speed(1)
	refresh()
