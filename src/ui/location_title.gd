class_name LocationTitle
extends Control
## Nome del luogo in sovrimpressione, con un piccolo ornamento e una dissolvenza lenta.

var _title: Label
var _subtitle: Label
var _box: VBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = VBoxContainer.new()
	_box.position = Vector2(240, 150)
	_box.custom_minimum_size = Vector2(800, 0)
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 6)
	_box.modulate.a = 0.0
	add_child(_box)

	_title = _label(UiTheme.serif(600), 68)
	var ornament := HBoxContainer.new()
	ornament.alignment = BoxContainer.ALIGNMENT_CENTER
	ornament.add_theme_constant_override("separation", 14)
	for i in 3:
		var r := ColorRect.new()
		r.color = Color(1, 0.9, 0.78, 0.75)
		r.custom_minimum_size = Vector2(90, 1.5) if i != 1 else Vector2(7, 7)
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if i == 1:
			r.rotation = PI / 4
			r.pivot_offset = Vector2(3.5, 3.5)
		ornament.add_child(r)
	_box.add_child(ornament)
	_subtitle = _label(UiTheme.serif_italic(500), 30)


func _label(font: Font, size: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	_box.add_child(l)
	return l


func show_title(title: String, subtitle: String, delay := 0.0) -> void:
	_title.text = title
	_subtitle.text = subtitle
	_subtitle.visible = subtitle != ""
	var t := create_tween()
	t.tween_interval(delay)
	t.tween_property(_box, "modulate:a", 1.0, 1.6).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(_box, "position:y", 136.0, 2.2).from(158.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_interval(3.2)
	t.tween_property(_box, "modulate:a", 0.0, 1.8).set_trans(Tween.TRANS_SINE)
