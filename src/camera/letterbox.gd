class_name Letterbox
extends CanvasLayer
## Bande nere cinematografiche: entrano nei momenti narrativi, escono nel gameplay.

const BAR := 88.0

var _top: ColorRect
var _bottom: ColorRect
var _tween: Tween
var shown := false


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_top = _bar()
	_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_bottom = _bar()
	_bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_set_size(0.0)


func _bar() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0.02, 0.01, 0.03)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


func _set_size(h: float) -> void:
	for bar in [_top, _bottom]:
		bar.offset_left = 0.0
		bar.offset_right = 0.0
	_top.offset_top = 0.0
	_top.offset_bottom = h
	_bottom.offset_top = -h
	_bottom.offset_bottom = 0.0


func show_bars(duration := 0.9) -> void:
	_animate(BAR, duration)
	shown = true


func hide_bars(duration := 0.9) -> void:
	_animate(0.0, duration)
	shown = false


func _animate(to: float, duration: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_size, _top.offset_bottom, to, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
