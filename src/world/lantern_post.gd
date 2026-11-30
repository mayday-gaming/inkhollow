class_name LanternPost
extends Node2D
## Lampione del sentiero: si accende con il buio e illumina davvero l'ambiente (Light2D).

var _light: PointLight2D
var _flame: Sprite2D
var _time := randf() * 10.0


func setup(x: float, ground_y: float, art_path: String) -> void:
	position = Vector2(x, ground_y + 4)
	var post := Sprite2D.new()
	post.texture = load(art_path + "lantern_post.png")
	post.offset = Vector2(0, -90)
	post.z_index = -2
	add_child(post)
	var glow: Texture2D = load("res://assets/art/fx/glow.png")
	_flame = Sprite2D.new()
	_flame.texture = glow
	_flame.position = Vector2(16, -156)
	_flame.scale = Vector2.ONE * 0.35
	_flame.modulate = Color(1.0, 0.78, 0.45, 0.0)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_flame.material = add
	_flame.z_index = -1
	add_child(_flame)
	_light = PointLight2D.new()
	_light.texture = glow
	_light.texture_scale = 3.2
	_light.color = Color(1.0, 0.74, 0.45)
	_light.position = _flame.position
	_light.energy = 0.0
	add_child(_light)


func _process(delta: float) -> void:
	_time += delta
	var on := float(TimeOfDay.sample().lights) * (1.0 + Weather.overcast() * 0.6)
	on = clampf(on, 0.0, 1.0)
	var flicker := 0.92 + 0.08 * sin(_time * 9.0) * sin(_time * 3.7)
	_light.energy = on * 1.1 * flicker
	_light.visible = on > 0.02
	_flame.modulate.a = on * 0.95 * flicker
