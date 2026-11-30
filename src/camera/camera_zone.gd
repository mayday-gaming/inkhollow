class_name CameraZone
extends Area2D
## Zona che cambia l'inquadratura quando il personaggio la attraversa
## (un push-in sul ruscello, un respiro più ampio in cima alla collina).

var zone_id := ""
var params: Dictionary = {}
var camera: LivingCamera


func setup(def: Dictionary, p_camera: LivingCamera, top: float, bottom: float) -> void:
	zone_id = "zone_" + str(def.id)
	camera = p_camera
	var off: Array = def.get("offset", [0, 0])
	params = {"zoom": float(def.get("zoom", 1.0)), "offset": Vector2(off[0], off[1]), "speed": float(def.get("speed", 1.0))}
	collision_layer = 0
	collision_mask = 2
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	var x0 := float(def.from)
	var x1 := float(def.to)
	rect.size = Vector2(x1 - x0, bottom - top)
	shape.shape = rect
	shape.position = Vector2((x0 + x1) * 0.5, (top + bottom) * 0.5)
	add_child(shape)
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)


func _on_enter(body: Node2D) -> void:
	if body is Player:
		camera.push_override(zone_id, params.duplicate())


func _on_exit(body: Node2D) -> void:
	if body is Player:
		camera.pop_override(zone_id)
