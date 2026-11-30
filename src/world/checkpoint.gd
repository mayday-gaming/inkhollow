class_name Checkpoint
extends Area2D
## Pietra-segnalibro: toccandola si accende, diventa il punto di ripartenza e salva.

signal activated(checkpoint: Checkpoint)

var checkpoint_id := ""
var active := false
var _glow: Sprite2D
var _time := 0.0


func setup(def: Dictionary, ground_y: float, art_path: String) -> void:
	checkpoint_id = str(def.id)
	position = Vector2(float(def.x), ground_y)
	collision_layer = 0
	collision_mask = 2
	var stone := Sprite2D.new()
	stone.texture = load(art_path + "bookmark_stone.png")
	stone.position = Vector2(0, -56)
	stone.z_index = -1
	add_child(stone)
	_glow = Sprite2D.new()
	_glow.texture = load("res://assets/art/fx/glow.png")
	_glow.position = Vector2(0, -64)
	_glow.scale = Vector2.ONE * 0.9
	_glow.modulate = Color(1.0, 0.72, 0.5, 0.0)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_glow.z_index = -1
	add_child(_glow)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(70, 140)
	shape.shape = rect
	shape.position = Vector2(0, -70)
	add_child(shape)
	body_entered.connect(_on_enter)


func set_active(value: bool, animate := true) -> void:
	active = value
	var target := 0.55 if value else 0.0
	if animate:
		var t := create_tween()
		t.tween_property(_glow, "modulate:a", target, 1.2).set_trans(Tween.TRANS_SINE)
		_glow.scale = Vector2.ONE * 1.6
		t.parallel().tween_property(_glow, "scale", Vector2.ONE * 0.9, 1.4).set_trans(Tween.TRANS_SINE)
	else:
		_glow.modulate.a = target


func _process(delta: float) -> void:
	if active:
		_time += delta
		_glow.modulate.a = 0.48 + sin(_time * 1.6) * 0.08


func _on_enter(body: Node2D) -> void:
	if body is Player and not active:
		activated.emit(self)
