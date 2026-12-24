extends VBoxContainer
## What an astronaut wears: three slots on their card. A tap on one lists what there is for it.

const Kit := preload("res://src/ui/kit.gd")
const Gear := preload("res://src/data/gear.gd")

var _who: Object = null
var _open: String = ""
var _slots: HBoxContainer
var _more: VBoxContainer


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	_slots = Kit.row(8)
	add_child(_slots)
	_more = Kit.column(8)
	add_child(_more)


## Nothing to show before the colony can make any.
static func known(a: Object) -> bool:
	return not a.gear.is_empty() or Gear.ALL.keys().any(func(id: String) -> bool: return World.unlocked_recipes.has(id) or World.stock(id) > 0)


func show_person(a: Object) -> void:
	visible = known(a)
	if not visible:
		return
	if a != _who:
		_who = a
		_open = ""
	var desk: Object = Sim.sys("crew").gear
	Kit.sync(_slots, [a.get_instance_id(), a.gear, a.gear_lock, _open], func() -> void:
		for slot in Gear.SLOTS:
			_slots.add_child(_slot(a, slot)))
	var lines: Array = []
	for slot in (Gear.SLOTS if _open == "" else [_open]):
		if _open != "" or a.gear.has(slot) or a.gear_lock.has(slot):
			lines.append(desk.slot_text(a, slot))
	if lines.is_empty():
		lines.append("They fetch gear at the gear locker as soon as there is some." if not desk.lockers().is_empty() \
				else "Build a gear locker and make gear. They put it on by themselves.")
	var offer: Array = desk.offer(a, _open) if _open != "" else []
	var key: Array = [a.get_instance_id(), lines, offer, _open, a.gear.get(_open, ""), a.gear_lock]
	Kit.sync(_more, key, func() -> void:
		for t in lines:
			_more.add_child(Kit.label(t, 25, Kit.DIM, true))
		if _open != "":
			_fill(a, offer))


func _slot(a: Object, slot: String) -> Button:
	var id: String = a.gear.get(slot, "")
	var line := Kit.row(4)
	line.add_child(ItemIcon.new(id, 44) if id != "" else Empty.new())
	var words := Kit.column(-4)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	var top := Kit.row(6)
	top.add_child(Kit.label(Gear.SLOT_NAMES[slot], 24, Kit.DIM))
	if a.gear_lock.has(slot):
		top.add_child(Kit.Icon.new("lock", 22, Kit.ACCENT))
	words.add_child(top)
	var what := Kit.label(Defs.item_name(id) if id != "" else "None", 24, Kit.TEXT if id != "" else Kit.FAINT)
	what.clip_text = true
	words.add_child(what)
	line.add_child(words)
	var b := Kit.card_button(line, toggle.bind(slot), Vector2(0, Kit.TAP), "Chosen" if _open == slot else "")
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.name = slot
	return b


func _fill(a: Object, offer: Array) -> void:
	var lock: Variant = a.gear_lock.get(_open)
	for id in offer:
		var line := Kit.row(14)
		line.add_child(ItemIcon.new(id, 56))
		var words := Kit.column(-2)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_child(Kit.label(Defs.item_name(id), 26))
		words.add_child(Kit.label(Gear.ALL[id]["text"], 24, Kit.DIM, true))
		line.add_child(words)
		_more.add_child(Kit.card_button(line, choose.bind(id), Vector2(0, 104), "Chosen" if lock == id else ""))
	if offer.is_empty():
		_more.add_child(Kit.label("There is none in storage. Machines make it.", 25, Kit.DIM, true))
	var row := Kit.row(8)
	for e in [["Let the crew decide", free_choice, lock == null], ["Take off" if a.gear.has(_open) else "Keep it empty", choose.bind(""), lock == ""]]:
		var b := Kit.button(e[0], e[1], "Chosen" if e[2] else "")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	_more.add_child(row)


func toggle(slot: String) -> void:
	_open = "" if _open == slot else slot
	show_person(_who)


func choose(id: String) -> void:
	Sim.sys("crew").gear.lock(_who, _open, id)
	show_person(_who)


func free_choice() -> void:
	Sim.sys("crew").gear.unlock(_who, _open)
	show_person(_who)


## A dashed outline where nothing is worn.
class Empty extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(44, 44)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := [Vector2(3, 3), Vector2(41, 3), Vector2(41, 41), Vector2(3, 41)]
		for i in 4:
			draw_dashed_line(c[i], c[(i + 1) % 4], Kit.FAINT, 3.0, 8.0)
