class_name HeroEyes
extends Node2D
## Due occhi a puntino: quasi niente volto, ma abbastanza per sbattere le palpebre,
## guardarsi intorno e stringere gli occhi quando si legge.

var look := Vector2.ZERO      # spostamento dello sguardo in pixel
var openness := 1.0           # 1 aperti, 0 chiusi
var _blink_timer := 3.0
var _blink := 0.0


func _process(delta: float) -> void:
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink = 0.13
		_blink_timer = randf_range(2.4, 5.5)
		if randf() < 0.2:
			_blink_timer = 0.25  # doppio battito, ogni tanto
	_blink = maxf(_blink - delta, 0.0)
	queue_redraw()


func _draw() -> void:
	var lid := openness * (0.12 if _blink > 0.0 else 1.0)
	var col := Color("#3b2a33")
	for p in [Vector2(9, -17), Vector2(17, -16)]:
		var c: Vector2 = p + look
		var h := maxf(3.4 * lid, 0.6)
		draw_set_transform(c, 0.0, Vector2(1.0, h / 2.6))
		draw_circle(Vector2.ZERO, 2.6, col)
	draw_set_transform(Vector2.ZERO)
	# Un velo di guance, appena visibile.
	draw_circle(Vector2(15, -9) + look * 0.3, 3.2, Color(0.95, 0.55, 0.5, 0.25))


class Book:
	extends Node2D
	## Libricino che il protagonista legge quando aspetta a lungo.
	var page := 0.0

	func _process(delta: float) -> void:
		if visible:
			page += delta
			queue_redraw()

	func _draw() -> void:
		var cover := Color("#8a3b3a")
		draw_rect(Rect2(-12, -8, 24, 16), cover)
		draw_rect(Rect2(-11, -7, 10.5, 14), Color("#fbf3e6"))
		draw_rect(Rect2(0.5, -7, 10.5, 14), Color("#f4e9d8"))
		for i in 4:
			draw_line(Vector2(-9, -4 + i * 3), Vector2(-3, -4 + i * 3), Color(0.5, 0.4, 0.4, 0.5), 0.8)
			draw_line(Vector2(3, -4 + i * 3), Vector2(9, -4 + i * 3), Color(0.5, 0.4, 0.4, 0.5), 0.8)
		# Ogni tanto si gira una pagina.
		var cycle := fmod(page, 4.0)
		if cycle > 3.4:
			var t := (cycle - 3.4) / 0.6
			var x := lerpf(10.5, -10.5, t)
			draw_colored_polygon(PackedVector2Array([Vector2(0, -7), Vector2(x, -7 - sin(t * PI) * 4), Vector2(x, 7 - sin(t * PI) * 4), Vector2(0, 7)]), Color("#fffaf0"))
