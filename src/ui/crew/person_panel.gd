extends VBoxContainer
## What the card shows about one astronaut, on two sides. Now: health, mood, food and water, what is wrong with them,
## their role and gear, strengths and weaknesses (a tap explains one), skills, and why they feel the way they do.
## Story: who they were and what happened to them, see story_panel.gd.

const Kit := preload("res://src/ui/kit.gd")
const Parts := preload("res://src/ui/crew/parts.gd")
const Traits := preload("res://src/data/traits.gd")
const Conditions := preload("res://src/data/conditions.gd")
const Mood := preload("res://src/systems/crew/mood.gd")
const StoryPanel := preload("res://src/ui/crew/story_panel.gd")
const FavouriteRow := preload("res://src/ui/band/favourite_row.gd")
const RoleRow := preload("res://src/ui/crew/role_row.gd")
const GearRow := preload("res://src/ui/crew/gear_row.gd")
const REASONS := 4

var _who: Object = null
## The trait being explained.
var _open: String = ""
var _side: String = "now"
var _tabs: HBoxContainer
var _now: VBoxContainer
var _story: StoryPanel
var _gauges: Dictionary = {}
var _hurt: VBoxContainer
var _role: RoleRow
var _gear: GearRow
var _tags: HFlowContainer
var _says: Label
var _skills: Dictionary = {}
var _favourite: FavouriteRow
var _feels: Label
var _why: GridContainer


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	_tabs = Kit.row(8)
	add_child(_tabs)
	_now = Kit.column(8)
	add_child(_now)
	_story = StoryPanel.new()
	add_child(_story)
	var bars := Parts.grid(2)
	for g in [["health", "health", "Health", Parts.HEALTH], ["mood", "mood", "Mood", Parts.MOOD], ["food", "food", "Food", Kit.ACCENT], ["water", "water", "Water", Kit.BLUE]]:
		_gauges[g[0]] = Parts.Gauge.new(g[1], g[2], g[3])
		bars.add_child(_gauges[g[0]])
	_now.add_child(bars)
	_hurt = Kit.column(4)
	_now.add_child(_hurt)
	_role = RoleRow.new()
	_now.add_child(_role)
	_gear = GearRow.new()
	_now.add_child(_gear)
	var about := Kit.column(0)
	_tags = Kit.flow()
	_tags.add_theme_constant_override("h_separation", 8)
	_tags.add_theme_constant_override("v_separation", 0)
	about.add_theme_constant_override("separation", -8)
	about.add_child(_tags)
	_says = Kit.label("", 25, Kit.DIM, true)
	about.add_child(_says)
	_now.add_child(about)
	var skills := Parts.grid(2)
	_skills = Parts.skill_grid(skills)
	_now.add_child(skills)
	_favourite = FavouriteRow.new()
	_now.add_child(_favourite)
	_feels = Kit.label("", 26)
	_now.add_child(_feels)
	_why = Parts.grid(2)
	_why.add_theme_constant_override("v_separation", 2)
	_now.add_child(_why)


## "now" or "story".
func show_side(side: String) -> void:
	_side = side
	if _who != null:
		show_person(_who)


func _show_tabs() -> void:
	Kit.sync(_tabs, _side, func() -> void:
		for t in [["now", "Now"], ["story", "Story"]]:
			var b := Kit.button(t[1], show_side.bind(t[0]), "Chosen" if t[0] == _side else "")
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_tabs.add_child(b))


func show_person(a: Object) -> void:
	if a != _who:
		_who = a
		_open = ""
		_side = "now"
	_show_tabs()
	_now.visible = _side == "now"
	_story.visible = _side == "story"
	if _story.visible:
		_story.show_person(a)
		return
	for k in _gauges:
		_gauges[k].value = a.get(k)
	_show_conditions(a)
	_role.show_person(a)
	_gear.show_person(a)
	Kit.sync(_tags, [a.get_instance_id(), a.traits, _open], func() -> void:
		for id in a.traits:
			_tags.add_child(Parts.tag_button(id, id == _open, explain.bind(id))))
	_says.text = Traits.ALL[_open]["desc"] if _open != "" else "Tap a tag to see what it does."
	for s in _skills:
		_skills[s].value = float(a.skills[s]) / 10.0
	_favourite.show_person(a)
	_feels.text = "Feels %s" % Mood.word(a.mood).to_lower()
	var why: Array = a.mood_why.slice(0, REASONS)
	Kit.sync(_why, why.map(func(w: Array) -> Array: return [w[0], w[1] > 0.0]), func() -> void:
		for w in why:
			var line := Kit.row(8)
			line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(Parts.Arrow.new(w[1] > 0.0))
			var l := Kit.label(w[0], 24, Kit.DIM)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.clip_text = true
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			line.add_child(l)
			_why.add_child(line))


func _show_conditions(a: Object) -> void:
	var crew := Sim.sys("crew")
	var resting: bool = crew != null and crew.get("health") != null and crew.health.place_of(a) != ""
	var unclean: bool = crew != null and crew.get("health") != null and crew.health.unclean()
	var list: Array = a.conditions.map(func(c: Dictionary) -> Array:
		var text: String = Conditions.ALL[c["id"]]["desc"]
		if c["id"] == "stomach_bug" and unclean:
			text += " A water purifier prevents it."
		var how := "getting better" if resting or a.care_left > 0.0 or not Conditions.serious(c) else "needs rest"
		return ["%s, %s" % [Conditions.ALL[c["id"]]["name"], how], text])
	_hurt.visible = not list.is_empty()
	Kit.sync(_hurt, list, func() -> void:
		for e in list:
			var line := Kit.row(12)
			line.add_child(Kit.Icon.new("hurt", 40, Kit.BAD))
			var words := Kit.column(0)
			words.add_child(Kit.label(e[0], 26, Kit.BAD, true))
			words.add_child(Kit.label(e[1], 25, Kit.DIM, true))
			line.add_child(words)
			_hurt.add_child(line))


## Shows what a trait does, or hides it again.
func explain(id: String) -> void:
	_open = "" if _open == id else id
	if _who != null:
		show_person(_who)
