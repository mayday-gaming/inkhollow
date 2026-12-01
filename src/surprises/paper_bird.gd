class_name PaperBird
extends Node2D
## Uccellino di carta disegnato a mano (poligoni), che vola dal fondo del cielo verso
## la camera: parte minuscolo e velato dalla foschia, arriva enorme e nitido.

var _from := Vector2.ZERO
var _t := 0.0
var _duration := 6.0
var _flap := 0.0
var _flying := false
var _gliding := false
var _spark: Sprite2D


func fly(from: Vector2, duration: float) -> void:
	_from = from
	_duration = duration
	_flying = true
	position = from
	scale = Vector2.ONE * 0.08
	# Da lontano è solo una scintilla calda: la si segue finché non diventa carta.
	_spark = Sprite2D.new()
	_spark.texture = load("res://assets/art/fx/glow.png")
	_spark.modulate = Color(1.0, 0.85, 0.6, 0.9)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_spark.material = add
	_spark.show_behind_parent = true
	add_child(_spark)


## Volo semplice da A a B (per gli stormi in lontananza).
func glide(from: Vector2, to: Vector2, duration: float, size := 0.3) -> void:
	position = from
	scale = Vector2(-size, size)
	_gliding = true
	var t := create_tween()
	t.tween_property(self, "position", to, duration)


func _process(delta: float) -> void:
	if _gliding:
		_flap += delta * 4.0
		position.y += sin(_flap * 0.5) * 0.15
		queue_redraw()
		return
	if not _flying:
		return
	_t += delta / _duration
	if _t >= 1.0:
		queue_free()
		return
	var u := _t * _t * (3.0 - 2.0 * _t)
	var p0 := _from
	var p1 := _from + Vector2(300, -90)
	var p2 := Vector2(1120, 540)
	var p3 := Vector2(-260, 600)
	var pos := p0 * pow(1 - u, 3) + p1 * 3 * pow(1 - u, 2) * u + p2 * 3 * (1 - u) * u * u + p3 * pow(u, 3)
	var heading := pos - position
	position = pos
	if heading.length() > 0.01:
		var face := -1.0 if heading.x < 0.0 else 1.0
		scale.x = absf(scale.x) * face
		rotation = lerp_angle(rotation, clampf(heading.y / maxf(absf(heading.x), 0.01) * 0.3, -0.45, 0.45) * face, 0.08)
	var s := 0.08 * pow(45.0, pow(_t, 0.9))
	scale = Vector2(s * signf(scale.x if scale.x != 0.0 else 1.0), s)
	# Battito lento, con planate: un uccello di carta non ha fretta.
	var glide := 0.5 + 0.5 * sin(_t * 9.0)
	_flap += delta * lerpf(2.5, 9.0, glide)
	_spark.scale = Vector2.ONE * (0.35 / maxf(s, 0.08))
	_spark.modulate.a = 0.9 * (1.0 - smoothstep(0.15, 0.55, _t))
	modulate = Color(1.0, 0.95, 0.88, 0.75).lerp(Color.WHITE, smoothstep(0.0, 0.4, _t))
	queue_redraw()


func _draw() -> void:
	# Gru di carta: corpo a rombo, collo e coda piegati verso l'alto, ali a triangolo.
	var w := sin(_flap)
	var shade := Color("#d8c6b6")
	var paper := Color("#f8efe4")
	var light := Color("#fffaf2")
	draw_colored_polygon(PackedVector2Array([Vector2(-6, -2), Vector2(14, -2), Vector2(4 - 10 * w, -44 * w - 6)]), shade)
	draw_colored_polygon(PackedVector2Array([Vector2(-14, -2), Vector2(-42, -20), Vector2(-22, 4)]), shade)
	draw_colored_polygon(PackedVector2Array([Vector2(-30, 0), Vector2(0, -7), Vector2(26, 0), Vector2(0, 9)]), paper)
	draw_colored_polygon(PackedVector2Array([Vector2(14, -2), Vector2(36, -24), Vector2(48, -20), Vector2(38, -19), Vector2(22, 3)]), paper)
	draw_colored_polygon(PackedVector2Array([Vector2(-10, 0), Vector2(16, 0), Vector2(2 + 12 * w, -56 * w - 8)]), light)
	draw_line(Vector2(-30, 0), Vector2(26, 0), Color(0.7, 0.56, 0.5, 0.5), 1.0)
