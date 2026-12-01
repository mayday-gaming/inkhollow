class_name FadePost
extends CanvasLayer
## Il mondo che sbiadisce: desaturazione globale leggera, forte nel "bosco sbiadito",
## e l'onda di colore che la cancella quando si ritrova una pagina.

var world: World
var global_fade := 0.0
var zone := Vector2.ZERO        # estremi in coordinate di mondo
var zone_strength := 0.0
var _mat: ShaderMaterial
var _wave_on := false
var _wave_origin := 0.0
var _wave_r := 0.0


func setup(p_world: World, def: Dictionary) -> void:
	world = p_world
	layer = 4
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/fade_post.gdshader")
	rect.material = _mat
	add_child(rect)
	var f: Dictionary = def.get("fading", {})
	if not f.is_empty() and not GameState.flag(str(f.get("until_flag", ""))):
		global_fade = float(f.get("global", 0.3))
		zone = Vector2(f.zone[0], f.zone[1])
		zone_strength = float(f.get("strength", 0.85))
	# Aree che si ricolorano un poco a ogni pagina riportata al Libro (il Borgo).
	if def.has("fading_pages"):
		var n := 0
		for i in range(1, 7):
			if GameState.flag("pagina_%d_nel_libro" % i):
				n += 1
		var steps: Array = def.fading_pages
		global_fade = float(steps[mini(n, steps.size() - 1)])
	visible = global_fade > 0.0 or zone_strength > 0.0


func _process(_delta: float) -> void:
	if not visible:
		return
	var cam := world.camera
	var z := cam.zoom.x
	var to_screen := func(x: float) -> float: return (x - cam.global_position.x) * z + 640.0
	_mat.set_shader_parameter("global_fade", global_fade)
	_mat.set_shader_parameter("zone", Vector4(to_screen.call(zone.x), to_screen.call(zone.y), zone_strength, 120.0 * z))
	_mat.set_shader_parameter("wave_on", 1.0 if _wave_on else 0.0)
	_mat.set_shader_parameter("wave_x", to_screen.call(_wave_origin))
	_mat.set_shader_parameter("wave_r", _wave_r * z)
	var lumo := world.lumo
	if lumo and lumo.is_friend() and lumo.visible:
		var lp := lumo.lantern_position()
		_mat.set_shader_parameter("lantern", Vector3(to_screen.call(lp.x), (lp.y - cam.global_position.y) * z + 360.0, Lumo.REVEAL_RADIUS * z))
	else:
		_mat.set_shader_parameter("lantern", Vector3(-9999, -9999, 0))


## Onda di luce e colore che parte da origin_x e attraversa tutto il mondo.
func wave(origin_x: float, duration := 4.0) -> void:
	visible = true
	_wave_on = true
	_wave_origin = origin_x
	_wave_r = 0.0
	AudioDirector.sfx("wave", Vector2.ZERO, {"volume": -1.0, "pitch": 1.0})
	var t := create_tween()
	t.tween_property(self, "_wave_r", 6500.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await t.finished
	_wave_on = false
	global_fade = 0.0
	zone_strength = 0.0
	visible = false
