class_name EmoteBubble
extends Node2D
## Fumetto con un'icona (!, ?, ♥, …) che spunta sopra un personaggio e svanisce.

var icon := "!"
var _t := 0.0


static func pop(target: Node2D, p_icon: String, height := -1.0) -> void:
	var b := EmoteBubble.new()
	b.icon = p_icon
	var h := height if height > 0.0 else (float(target.get("emote_height")) if target.get("emote_height") != null else 120.0)
	b.position = Vector2(0, -h)
	b.z_index = 50
	target.add_child(b)


func _process(delta: float) -> void:
	_t += delta
	if _t > 1.8:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var pop := minf(_t / 0.18, 1.0)
	var s := (1.0 + sin(minf(_t * 9.0, PI)) * 0.25) * pop
	var a := 1.0 - clampf((_t - 1.4) / 0.4, 0.0, 1.0)
	draw_set_transform(Vector2(0, -sin(_t * 3.0) * 2.0), 0.0, Vector2(s, s))
	draw_circle(Vector2.ZERO, 17.0, Color(1, 0.97, 0.92, 0.95 * a))
	draw_colored_polygon(PackedVector2Array([Vector2(-6, 12), Vector2(4, 12), Vector2(-4, 24)]), Color(1, 0.97, 0.92, 0.95 * a))
	var font := UiTheme.serif(700)
	var col := Color("#d0413a") if icon == "♥" else Color("#3b2a33")
	col.a = a
	draw_string(font, Vector2(-9, 9), icon, HORIZONTAL_ALIGNMENT_CENTER, 18, 26, col)
