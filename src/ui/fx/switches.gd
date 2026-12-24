extends HBoxContainer
## Two switches under the open menu: less motion, and the music of the factory.

const Kit := preload("res://src/ui/kit.gd")

var _hud: Control
var _motion: Button
var _music: Button


func _init(hud: Control) -> void:
	_hud = hud
	visible = false
	add_theme_constant_override("separation", 12)
	_motion = Kit.button("", _toggle_motion)
	_music = Kit.button("", _toggle_music)
	for b in [_motion, _music]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 25)
		add_child(b)


func _process(_delta: float) -> void:
	var open: bool = _hud.dialog != null and _hud.dialog.current == "menu"
	if open:
		var panel: Variant = _hud.dialog.get("_panel")
		var under: float = panel.get_global_rect().end.y if panel is Control else size.y * 0.78
		size = Vector2(minf(640.0, _hud.size.x - 24.0), 88.0)
		position = Vector2((_hud.size.x - size.x) * 0.5, minf(under + 14.0, _hud.size.y - 100.0))
	if open != visible:
		visible = open
		_name()


func _name() -> void:
	var fx := Sim.sys("fx")
	var audio := Sim.sys("audio")
	_motion.text = "Reduce motion: %s" % ("on" if fx != null and fx.reduce_motion else "off")
	_music.text = "Factory music: %s" % ("on" if audio == null or audio.factory_music else "off")


func _toggle_motion() -> void:
	var fx := Sim.sys("fx")
	if fx != null:
		fx.set_reduce_motion(not fx.reduce_motion)
	_name()


func _toggle_music() -> void:
	var audio := Sim.sys("audio")
	if audio != null:
		audio.set_factory_music(not audio.factory_music)
	_name()
