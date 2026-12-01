extends Node2D
## La lanterna appesa alla coda di Lumo: gabbietta d'ottone, vetro caldo, alone.

var brightness := 0.8
var _time := randf() * 10.0
var _glow: Sprite2D


func _ready() -> void:
	_glow = Sprite2D.new()
	_glow.texture = load("res://assets/art/fx/glow.png")
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_glow.position = Vector2(0, 10)
	add_child(_glow)


func _process(delta: float) -> void:
	_time += delta
	var flicker := 0.9 + 0.1 * sin(_time * 11.0) * sin(_time * 4.3)
	_glow.scale = Vector2.ONE * (0.32 + brightness * 0.12) * flicker
	_glow.modulate = Color(1.0, 0.8, 0.45, clampf(0.45 + brightness * 0.4, 0.0, 1.0))
	rotation = sin(_time * 2.0) * 0.12
	queue_redraw()


func _draw() -> void:
	var brass := Color("#c79a4a")
	draw_line(Vector2(0, -6), Vector2(0, 2), Color("#6a4a30"), 1.5)
	draw_circle(Vector2(0, 10), 6.5, Color(1.0, 0.86, 0.5, 0.95))
	draw_arc(Vector2(0, 10), 6.5, 0.0, TAU, 16, brass, 1.6)
	draw_rect(Rect2(-4.5, 1.5, 9, 3), brass)
	draw_rect(Rect2(-3.5, 16, 7, 2.5), brass)
