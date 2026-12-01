class_name PaintedSky
extends CanvasLayer
## Cielo fisso sullo schermo: gradiente e stelle guidati dall'ora del giorno, sole e
## luna che percorrono l'arco, nuvole dipinte, arcobaleno dopo la pioggia e qualche
## stella cadente nelle notti serene.

var _rect: ColorRect
var _mat: ShaderMaterial
var _sun: Sprite2D
var _sun_core: Sprite2D
var _moon: Node2D
var _rainbow: Sprite2D
var _cloud_offset := 0.0
var animated := true


func build(_def: Dictionary, _art_path: String) -> void:
	layer = -100
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/sky.gdshader")
	_mat.set_shader_parameter("clouds", load("res://assets/art/fx/clouds.png"))
	_rect.material = _mat
	add_child(_rect)

	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var glow: Texture2D = load("res://assets/art/fx/glow.png")
	_rainbow = Sprite2D.new()
	_rainbow.texture = load("res://assets/art/fx/rainbow.png")
	_rainbow.position = Vector2(460, 380)
	_rainbow.scale = Vector2.ONE * 1.1
	_rainbow.modulate.a = 0.0
	add_child(_rainbow)

	_sun = Sprite2D.new()
	_sun.texture = glow
	_sun.material = add
	_sun.scale = Vector2.ONE * 3.2
	add_child(_sun)
	_sun_core = Sprite2D.new()
	_sun_core.texture = glow
	_sun_core.material = add
	_sun_core.scale = Vector2.ONE * (0.55 / 3.2)
	_sun_core.modulate = Color(1, 0.97, 0.9, 0.9)
	_sun.add_child(_sun_core)

	_moon = Node2D.new()
	add_child(_moon)
	var halo := Sprite2D.new()
	halo.texture = glow
	halo.material = add
	halo.scale = Vector2.ONE * 1.2
	halo.modulate = Color(0.7, 0.78, 1.0, 0.35)
	_moon.add_child(halo)
	var disc := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		pts.append(Vector2(cos(a), sin(a)) * 22.0)
	disc.polygon = pts
	disc.color = Color("#f3efe0")
	_moon.add_child(disc)
	var shade := Polygon2D.new()
	var spts := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		spts.append(Vector2(cos(a), sin(a)) * 21.0 + Vector2(9, -4))
	shade.polygon = spts
	shade.color = Color(0.12, 0.13, 0.3, 0.55)
	_moon.add_child(shade)

	Weather.shooting_star.connect(_shooting_star)
	_update(0.0)


func _process(delta: float) -> void:
	_update(delta)


func _update(delta: float) -> void:
	var s := TimeOfDay.sample()
	var oc := Weather.overcast()
	_mat.set_shader_parameter("top_color", s.sky_top)
	_mat.set_shader_parameter("mid_color", s.sky_mid)
	_mat.set_shader_parameter("low_color", s.sky_low)
	_mat.set_shader_parameter("cloud_color", s.clouds)
	_mat.set_shader_parameter("stars", s.stars)
	_mat.set_shader_parameter("overcast", oc)
	_cloud_offset += delta * (0.004 + Weather.wind_vector().x * 0.01)
	_mat.set_shader_parameter("cloud_offset", _cloud_offset)

	var sun_on := TimeOfDay.sun_progress() >= 0.0
	_sun.position = TimeOfDay.sun_screen()
	_sun.modulate = (s.rim as Color)
	_sun.modulate.a = (0.75 if sun_on else 0.0) * (1.0 - oc * 0.8)
	_moon.position = TimeOfDay.moon_screen()
	_moon.modulate.a = clampf(float(s.stars) * 1.3, 0.0, 1.0) * (1.0 - oc * 0.85)
	_rainbow.modulate.a = Weather.rainbow * (1.0 - float(s.stars)) * 0.9


func _shooting_star() -> void:
	var line := Line2D.new()
	line.width = 2.5
	line.default_color = Color(1, 0.96, 0.85, 0.0)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0))
	grad.set_color(1, Color(1, 0.95, 0.85, 1))
	line.gradient = grad
	add_child(line)
	var start := Vector2(randf_range(250, 1100), randf_range(40, 200))
	var dir := Vector2(randf_range(-1, -0.4), randf_range(0.25, 0.5)).normalized()
	var t := create_tween()
	t.tween_method(_star_step.bind(line, start, dir), 0.0, 1.0, 1.1)
	t.tween_callback(line.queue_free)
	AudioDirector.sfx("shooting_star", Vector2.ZERO, {"volume": -12.0})


func _star_step(p: float, line: Line2D, start: Vector2, dir: Vector2) -> void:
	var head := start + dir * 520.0 * p
	line.points = PackedVector2Array([head - dir * 140.0 * minf(p * 4.0, 1.0), head])
	line.modulate.a = sin(p * PI)


## Una stella cadente grande e lenta (per la sorpresa del desiderio).
func big_shooting_star() -> void:
	var line := Line2D.new()
	line.width = 4.0
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0))
	grad.set_color(1, Color(1, 0.95, 0.8, 1))
	line.gradient = grad
	add_child(line)
	var t := create_tween()
	t.tween_method(_big_step.bind(line), 0.0, 1.0, 3.2)
	t.tween_callback(line.queue_free)
	AudioDirector.sfx("shooting_star", Vector2.ZERO, {"volume": -6.0, "pitch": 0.8})


func _big_step(p: float, line: Line2D) -> void:
	var start := Vector2(1150, 60)
	var dir := Vector2(-0.85, 0.35).normalized()
	var head := start + dir * 900.0 * p
	line.points = PackedVector2Array([head - dir * 260.0 * minf(p * 3.0, 1.0), head])
	line.modulate.a = sin(p * PI)
