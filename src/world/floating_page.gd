extends Node2D
## La pagina ritrovata: scende ondeggiando dalle piume del gufo fino alle mani di Tilde.

var _t := 0.0
var _glow: Sprite2D


func descend(from: Vector2, to: Vector2) -> void:
	z_index = 30
	global_position = from
	_glow = Sprite2D.new()
	_glow.texture = load("res://assets/art/fx/glow.png")
	_glow.scale = Vector2.ONE * 0.7
	_glow.modulate = Color(1.0, 0.9, 0.6, 0.8)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_glow.show_behind_parent = true
	add_child(_glow)
	var dur := 0.3 if Cinema.skipping else 3.6
	var t := 0.0
	while t < dur:
		t += get_process_delta_time()
		var k := t / dur
		global_position = from.lerp(to, k * k * (3.0 - 2.0 * k)) + Vector2(sin(k * 9.0) * 40.0 * (1.0 - k), 0)
		rotation = sin(k * 9.0) * 0.4 * (1.0 - k)
		await get_tree().process_frame
	FxPool.burst("sparkle", global_position, {"amount": 20})
	AudioDirector.sfx("note_pickup", Vector2.ZERO, {"volume": -3.0, "pitch": 0.8})
	queue_free()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(-22, -30), Vector2(22, -28), Vector2(24, 30), Vector2(-20, 32)]), Color("#f6ecd6"))
	for i in 5:
		draw_line(Vector2(-14, -18 + i * 9), Vector2(14, -18 + i * 9), Color(0.5, 0.4, 0.4, 0.5), 1.2)
	draw_circle(Vector2(10, 20), 4.0, Color(0.8, 0.3, 0.3, 0.8))
