extends Node2D
## Un coniglio col cilindro arrivato dalla fiaba sbagliata: spunta, si inchina,
## si scusa e sparisce dentro il suo cappello.

var _pop := 0.0
var _bow := 0.0
var _hat_spin := 0.0
var _vanish := 0.0
var _bubble := ""


func perform() -> void:
	z_index = 2
	AudioDirector.sfx("pop", global_position)
	FxPool.burst("dust", global_position, {"amount": 10})
	var t := create_tween()
	t.tween_property(self, "_pop", 1.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.5)
	t.tween_property(self, "_bow", 1.0, 0.5).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void: _bubble = "Pardon! Ho sbagliato fiaba.")
	t.tween_interval(2.0)
	t.tween_property(self, "_bow", 0.0, 0.3)
	t.tween_callback(func() -> void: _bubble = "")
	t.tween_property(self, "_vanish", 1.0, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	await t.finished
	FxPool.burst("sparkle", global_position + Vector2(0, -20), {"amount": 16})
	AudioDirector.note("sol6", -8.0)
	queue_free()


func _process(delta: float) -> void:
	_hat_spin += delta * (12.0 * _vanish)
	queue_redraw()


func _draw() -> void:
	var white := Color("#f6f1ea")
	var pink := Color("#f0b4b8")
	var black := Color("#2a2228")
	var h := 70.0 * _pop * (1.0 - _vanish)
	var lean := _bow * 0.5
	if h > 1.0:
		draw_set_transform(Vector2(0, 0), lean, Vector2(1, h / 70.0))
		draw_circle(Vector2(0, -22), 18.0, white)
		draw_circle(Vector2(4, -48), 13.0, white)
		draw_colored_polygon(PackedVector2Array([Vector2(-2, -56), Vector2(-8, -92), Vector2(0, -90), Vector2(4, -58)]), white)
		draw_colored_polygon(PackedVector2Array([Vector2(6, -58), Vector2(10, -94), Vector2(16, -90), Vector2(12, -56)]), white)
		draw_colored_polygon(PackedVector2Array([Vector2(-1, -62), Vector2(-5, -86), Vector2(-1, -85)]), pink)
		draw_circle(Vector2(12, -50), 1.8, black)
		draw_set_transform(Vector2.ZERO)
	# Cilindro: in testa, poi a terra a ingoiare il coniglio.
	var hat_pos := Vector2(4, -62 * h / 70.0 - 6.0).lerp(Vector2(0, -4), _vanish)
	draw_set_transform(hat_pos, sin(_hat_spin) * 0.3 * _vanish, Vector2(1.0 + _vanish * 0.3, 1.0))
	draw_rect(Rect2(-11, -26, 22, 26), black)
	draw_rect(Rect2(-17, -3, 34, 5), black)
	draw_rect(Rect2(-11, -10, 22, 4), Color("#b0404a"))
	draw_set_transform(Vector2.ZERO)
	if _bubble != "":
		var f := UiTheme.serif_italic(600)
		var w := f.get_string_size(_bubble, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_rect(Rect2(-w * 0.5 - 12, -150, w + 24, 36), Color(1, 0.97, 0.92, 0.92))
		draw_string(f, Vector2(-w * 0.5, -125), _bubble, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#3b2a33"))
