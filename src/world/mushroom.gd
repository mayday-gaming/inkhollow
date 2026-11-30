class_name Mushroom
extends Node2D
## Fungo elastico: atterrandoci sopra si rimbalza in alto (più in alto tenendo premuto salto).
## I funghi "della pioggia" sono germogli minuscoli che crescono giganti quando il
## terreno si bagna, e tornano piccoli quando asciuga.

var art_path: String
var grows_with_rain := false
var max_scale := 1.0

var _cap: Sprite2D
var _visual: Node2D
var _shape: CollisionShape2D
var _tween: Tween
var _growth := 0.0
var _solid := true


func _ready() -> void:
	_visual = Node2D.new()
	add_child(_visual)
	var stem := Sprite2D.new()
	stem.texture = load(art_path + "mushroom_stem.png")
	stem.position = Vector2(0, -58)
	_visual.add_child(stem)
	_cap = Sprite2D.new()
	_cap.texture = load(art_path + "mushroom_cap.png")
	_cap.position = Vector2(0, -122)
	_visual.add_child(_cap)

	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.set_meta("bounce", self)
	body.set_meta("surface", "mushroom")
	_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(150, 18)
	_shape.shape = rect
	_shape.position = Vector2(0, -152)
	_shape.one_way_collision = true
	body.add_child(_shape)
	_visual.add_child(body)

	if grows_with_rain:
		_growth = _target_growth()
		_apply_growth()
		_set_solid(_growth > 0.85)
	else:
		_visual.scale = Vector2.ONE * max_scale


func _target_growth() -> float:
	return smoothstep(0.3, 0.75, Weather.wetness)


func _process(delta: float) -> void:
	if not grows_with_rain:
		return
	var before := _growth
	_growth = move_toward(_growth, _target_growth(), delta * 0.35)
	if absf(before - _growth) > 0.0001:
		_apply_growth()
	if _growth > 0.85 and not _solid:
		_set_solid(true)
		AudioDirector.sfx("pop", global_position)
		FxPool.burst("sparkle", global_position + Vector2(0, -150 * max_scale), {"amount": 12})
		bounced()
	elif _growth < 0.6 and _solid:
		_set_solid(false)


func _apply_growth() -> void:
	# Un germoglio resta sempre visibile: è l'indizio che qui la pioggia farà qualcosa.
	var s := lerpf(0.14, max_scale, _growth)
	_visual.scale = Vector2(s, s)


func _set_solid(value: bool) -> void:
	_solid = value
	_shape.set_deferred("disabled", not value)


func bounced() -> void:
	if _tween:
		_tween.kill()
	_cap.scale = Vector2(1.22, 0.72)
	_tween = create_tween()
	_tween.tween_property(_cap, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
