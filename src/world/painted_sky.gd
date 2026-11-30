class_name PaintedSky
extends CanvasLayer
## Cielo dipinto fisso sullo schermo, con l'alone del sole che respira piano.

var _glow: Sprite2D
var _time := 0.0


func build(def: Dictionary, art_path: String) -> void:
	layer = -100
	follow_viewport_enabled = false
	var rect := TextureRect.new()
	rect.texture = load(art_path + str(def.texture))
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	_glow = Sprite2D.new()
	_glow.texture = load("res://assets/art/fx/glow.png")
	_glow.position = Vector2(def.sun[0], def.sun[1])
	_glow.scale = Vector2.ONE * 3.2
	_glow.modulate = Color(def.get("sun_color", "#ffdcae"))
	_glow.modulate.a = 0.75
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	add_child(_glow)
	var core := Sprite2D.new()
	core.texture = _glow.texture
	core.scale = Vector2.ONE * 0.55
	core.modulate = Color(1, 0.97, 0.9, 0.9)
	core.material = add
	_glow.add_child(core)
	core.scale = Vector2.ONE * (0.55 / 3.2)


func _process(delta: float) -> void:
	_time += delta
	if _glow:
		_glow.scale = Vector2.ONE * (3.2 + sin(_time * 0.4) * 0.08)
