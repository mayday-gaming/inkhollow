class_name ChapterTitle
extends Control
## Titolo di capitolo in sovrimpressione: grande, serif, con un filo d'oro.

var _title: Label
var _sub: Label
var _box: VBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = VBoxContainer.new()
	_box.position = Vector2(140, 250)
	_box.custom_minimum_size = Vector2(1000, 0)
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.modulate.a = 0.0
	add_child(_box)
	_sub = _label(UiTheme.serif_italic(500), 34)
	var line := ColorRect.new()
	line.color = Color(1, 0.84, 0.55, 0.8)
	line.custom_minimum_size = Vector2(260, 2)
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(line)
	_title = _label(UiTheme.serif(600), 76)


func _label(font: Font, size: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", Color(0.15, 0.06, 0.12, 0.5))
	_box.add_child(l)
	return l


func show_chapter(over: String, title: String) -> void:
	_sub.text = over
	_title.text = title
	AudioDirector.sfx("page_turn", Vector2.ZERO, {"volume": -6.0})
	var t := create_tween()
	t.tween_property(_box, "modulate:a", 1.0, 1.4).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(_box, "position:y", 236.0, 2.0).from(256.0).set_trans(Tween.TRANS_SINE)
	t.tween_interval(3.4 if not Cinema.skipping else 0.1)
	t.tween_property(_box, "modulate:a", 0.0, 1.4)
	await t.finished
