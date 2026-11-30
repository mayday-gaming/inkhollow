extends CanvasLayer
## Cambi di scena con dissolvenza e un avviso gentile se il telefono è in verticale.

var _fade: ColorRect
var _rotate_hint: Label
var _busy := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fade = ColorRect.new()
	_fade.color = Color(0.07, 0.05, 0.09, 1.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)

	_rotate_hint = Label.new()
	_rotate_hint.text = Data.text("misc.rotate")
	_rotate_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotate_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_rotate_hint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rotate_hint.add_theme_font_size_override("font_size", 64)
	_rotate_hint.visible = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.07, 0.05, 0.09, 0.96)
	_rotate_hint.add_theme_stylebox_override("normal", bg)
	add_child(_rotate_hint)
	get_tree().root.size_changed.connect(_check_orientation)
	_check_orientation()


func goto(path: String, duration := 0.5) -> void:
	if _busy:
		return
	_busy = true
	await fade_out(duration)
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	await fade_in(duration * 1.4)
	_busy = false


func fade_out(duration := 0.5) -> void:
	var t := create_tween()
	t.tween_property(_fade, "color:a", 1.0, duration).set_trans(Tween.TRANS_SINE)
	await t.finished


func fade_in(duration := 0.7) -> void:
	var t := create_tween()
	t.tween_property(_fade, "color:a", 0.0, duration).set_trans(Tween.TRANS_SINE)
	await t.finished


func _check_orientation() -> void:
	var s := DisplayServer.window_get_size()
	_rotate_hint.visible = DisplayServer.is_touchscreen_available() and s.y > s.x * 1.05
