extends Node2D
## Una nota musicale che sale ondeggiando e svanisce (ocarina).

var _t := 0.0
var _dx := randf_range(-30.0, 30.0)


func _ready() -> void:
	z_index = 30


func _process(delta: float) -> void:
	_t += delta
	position += Vector2(sin(_t * 6.0) * 30.0 + _dx, -70.0) * delta
	if _t > 1.4:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var a := 1.0 - _t / 1.4
	var c := Color(1.0, 0.9, 0.6, a)
	draw_set_transform(Vector2(-4, 8), -0.4, Vector2(1.0, 0.72))
	draw_circle(Vector2.ZERO, 6.0, c)
	draw_set_transform(Vector2.ZERO)
	draw_line(Vector2(2, 6), Vector2(2, -12), c, 2.5)
	draw_line(Vector2(2, -12), Vector2(10, -8), c, 2.5)
