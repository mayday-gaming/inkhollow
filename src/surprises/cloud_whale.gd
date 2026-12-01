extends Node2D
## Balena di nuvole che nuota lentamente nel cielo (evento raro).

var _t := 0.0
var _swim := false


func swim(duration: float) -> void:
	_swim = true
	position = Vector2(1500, 170)
	var tw := create_tween()
	tw.tween_property(self, "position", Vector2(-400, 140), duration).set_trans(Tween.TRANS_SINE)
	await tw.finished
	queue_free()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var tint: Color = TimeOfDay.sample().clouds
	var c := Color(tint.r, tint.g, tint.b, 0.82)
	var shade := c.darkened(0.12)
	var tail := sin(_t * 1.2) * 14.0
	for e in [[Vector2(0, 0), Vector2(150, 62)], [Vector2(-90, 8), Vector2(110, 50)], [Vector2(80, -6), Vector2(100, 52)],
			[Vector2(-40, -28), Vector2(90, 40)], [Vector2(40, 30), Vector2(120, 34)]]:
		_ellipse(e[0], e[1], c)
	draw_colored_polygon(PackedVector2Array([Vector2(130, -6), Vector2(230, -60 + tail), Vector2(220, -10 + tail * 0.5), Vector2(240, 30 + tail), Vector2(130, 14)]), c)
	draw_colored_polygon(PackedVector2Array([Vector2(-20, 40), Vector2(30, 90 + tail * 0.4), Vector2(50, 46)]), shade)
	draw_circle(Vector2(-110, -4), 6.0, Color(0.3, 0.3, 0.45, 0.6))
	for i in 3:
		var y := -70.0 - fmod(_t * 30.0 + i * 20.0, 60.0)
		draw_circle(Vector2(-60 + i * 4, y), 5.0 - i, Color(1, 1, 1, 0.4))


func _ellipse(center: Vector2, size: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(center + Vector2(cos(a) * size.x, sin(a) * size.y))
	draw_colored_polygon(pts, col)
