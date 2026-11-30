class_name Mushroom
extends Node2D
## Fungo elastico: atterrandoci sopra si rimbalza in alto (più in alto tenendo premuto salto).

var art_path: String
var _cap: Sprite2D
var _tween: Tween


func _ready() -> void:
	var stem := Sprite2D.new()
	stem.texture = load(art_path + "mushroom_stem.png")
	stem.position = Vector2(0, -58)
	add_child(stem)
	_cap = Sprite2D.new()
	_cap.texture = load(art_path + "mushroom_cap.png")
	_cap.position = Vector2(0, -122)
	_cap.offset = Vector2(0, -0)
	add_child(_cap)

	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.set_meta("bounce", self)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(150, 18)
	shape.shape = rect
	shape.position = Vector2(0, -152)
	shape.one_way_collision = true
	body.add_child(shape)
	add_child(body)


func bounced() -> void:
	if _tween:
		_tween.kill()
	_cap.scale = Vector2(1.22, 0.72)
	_tween = create_tween()
	_tween.tween_property(_cap, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
