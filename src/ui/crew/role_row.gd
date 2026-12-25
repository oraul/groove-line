extends VBoxContainer
## The role of an astronaut on their card: one large button, and the five to choose from once it is tapped.

const Kit := preload("res://src/ui/kit.gd")
const HatIcon := preload("res://src/ui/crew/hat_icon.gd")
const Roles := preload("res://src/systems/crew/roles.gd")

var _who: Object = null
var _open: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)


func show_person(a: Object) -> void:
	if a != _who:
		_who = a
		_open = false
	var best := Roles.suggest(a)
	var levels: Array = Roles.SKILL_OF.values().map(func(s: String) -> int: return int(a.skills[s] * 2.0))
	Kit.sync(self, [a.get_instance_id(), a.role, best, _open, levels if _open else []], func() -> void:
		if not _open:
			add_child(_button(a, best))
		else:
			var row := Kit.row(6)
			for role in Roles.ORDER:
				row.add_child(_choice(a, role, role == best))
			add_child(row)
			add_child(Kit.label(Roles.TEXT[a.role] + " The number is how good they are at it.", 25, Kit.DIM, true)))


func _button(a: Object, best: String) -> Button:
	var line := Kit.row(14)
	line.add_child(HatIcon.new(a.role))
	var words := Kit.column(-2)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_child(Kit.label("Role: %s" % Roles.NAMES[a.role], 28))
	if a.role != best:
		words.add_child(Kit.label("Suggested: %s" % Roles.NAMES[best].to_lower(), 24, Kit.DIM))
	line.add_child(words)
	line.add_child(Kit.label("Change", 26, Kit.ACCENT))
	var b := Kit.card_button(line, toggle, Vector2(0, Kit.TAP))
	b.name = "Role"
	return b


## One of the five, side by side.
func _choice(a: Object, role: String, best: bool) -> Button:
	var col := Kit.column(2)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	var hat := HatIcon.new(role, 58)
	hat.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(hat)
	var what := Kit.label(Roles.NAMES[role], 24, Kit.ACCENT if a.role == role else Kit.TEXT)
	what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(what)
	var note := Kit.label("Suits" if best else "", 24, Kit.GOOD)
	if Roles.SKILL_OF.has(role):
		note.text = "%d%s" % [int(a.skills[Roles.SKILL_OF[role]]), ", best" if best else ""]
		note.add_theme_color_override("font_color", Kit.GOOD if best else Kit.DIM)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(note)
	var b := Kit.card_button(col, choose.bind(role), Vector2(0, 144), "Chosen" if a.role == role else "")
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.name = role
	return b


func toggle() -> void:
	_open = not _open
	show_person(_who)


func choose(role: String) -> void:
	_open = false
	var crew := Sim.sys("crew")
	if crew != null and crew.get("roles") != null:
		crew.roles.choose(_who, role)
	show_person(_who)
