class_name Toast
extends Label
## Breve nota in corsivo in basso a destra ("La storia è stata annotata.").

var _tween: Tween


func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	position = Vector2(1280 - 760, 720 - 70)
	size = Vector2(720, 40)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_theme_font_override("font", UiTheme.serif_italic(600))
	add_theme_font_size_override("font_size", 28)
	modulate.a = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func say(message: String) -> void:
	text = message
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.5)
	_tween.tween_interval(2.6)
	_tween.tween_property(self, "modulate:a", 0.0, 0.9)
