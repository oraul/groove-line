extends VBoxContainer
## The Story side of an astronaut's card: who they were, who they get on with, and what happened to them.

const Kit := preload("res://src/ui/kit.gd")
const Life := preload("res://src/systems/crew/life.gd")
const Roles := preload("res://src/systems/crew/roles.gd")
const DAY_WIDE := 92.0

var _nick: VBoxContainer
var _line: Label
var _dates: Label
var _bonds: VBoxContainer
var _log: VBoxContainer


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_nick = Kit.column(0)
	add_child(_nick)
	_line = Kit.label("", 26, Kit.TEXT, true)
	add_child(_line)
	_dates = Kit.label("", 25, Kit.DIM, true)
	add_child(_dates)
	_bonds = Kit.column(2)
	add_child(_bonds)
	_log = Kit.column(6)
	add_child(_log)


func show_person(a: Object) -> void:
	_show_nick(a)
	var band := Sim.sys("band")
	var plays: String = band.playing_text(a) if band != null and a.get("sessions") != null else ""
	_line.text = a.life.get("line", "") + ("\n" + plays if plays != "" else "")
	_dates.text = dates(a)
	var crew := Sim.sys("crew")
	var lines: Array = [["Friends: %s" % names(crew.bonds.friends(a)), Kit.GOOD], ["Does not get on with: %s" % names(crew.bonds.rivals(a)), Kit.BAD]]
	lines = lines.filter(func(l: Array) -> bool: return not l[0].ends_with(": "))
	if lines.is_empty():
		lines.append(["No close friends here yet.", Kit.DIM])
	Kit.sync(_bonds, lines, func() -> void:
		for l in lines:
			_bonds.add_child(Kit.label(l[0], 25, l[1], true)))
	Kit.sync(_log, [a.get_instance_id(), a.story], func() -> void:
		var shown := -1
		for i in range(a.story.size() - 1, -1, -1):
			var e: Array = a.story[i]
			_log.add_child(entry("" if e[0] == shown else "Day %d" % e[0], e[1]))
			shown = e[0])


## The nickname the crew has given them; a tap tries the next one.
func _show_nick(a: Object) -> void:
	_nick.visible = a.nicked
	Kit.sync(_nick, [a.get_instance_id(), a.nick, a.nicked], func() -> void:
		if not a.nicked:
			return
		var row := Kit.row(12)
		var words := Kit.column(-2)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_child(Kit.label("The crew calls them", 24, Kit.DIM))
		words.add_child(Kit.label(a.nick if a.nick != "" else "by their name", 28))
		row.add_child(words)
		row.add_child(Kit.label("Another", 26, Kit.ACCENT))
		_nick.add_child(Kit.card_button(row, next_nick.bind(a), Vector2(0, Kit.TAP))))


func next_nick(a: Object) -> void:
	Sim.sys("crew").roles.next_nick(a)
	show_person(a)


static func entry(day: String, text: String) -> Control:
	var row := Kit.row(8)
	var d := Kit.label(day, 24, Kit.ACCENT)
	d.custom_minimum_size.x = DAY_WIDE
	d.size_flags_vertical = Control.SIZE_FILL
	d.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	row.add_child(d)
	row.add_child(Kit.label(text, 24, Kit.TEXT, true))
	return row


static func names(list: Array) -> String:
	return ", ".join(list.map(func(o: Object) -> String: return o.name))


static func dates(a: Object) -> String:
	var out := "Here since day %d. " % a.arrived if a.arrived > 0 else "Here from early on. "
	var next: int = Life.next_birthday(a)
	return out + ("Birthday today." if next == Life.today() else "Next birthday on day %d." % next)
