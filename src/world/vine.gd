class_name Vine
extends Area2D
## Rampicante: tenendo su (o giù a mezz'aria) ci si aggrappa e si sale.

var top_y := 0.0
var bottom_y := 0.0
var wall_side := 1
var art_path := ""


func setup(def: Dictionary, p_art_path: String) -> void:
	art_path = p_art_path
	top_y = float(def.top)
	bottom_y = float(def.bottom)
	wall_side = int(def.get("wall_side", 1))
	position = Vector2(float(def.x), 0)
	collision_layer = 0
	collision_mask = 2

	var tex: Texture2D = load(art_path + "vine.png")
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = false
	spr.region_enabled = true
	spr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	spr.region_rect = Rect2(0, 0, tex.get_width(), bottom_y - top_y + 14)
	spr.position = Vector2(-tex.get_width() * 0.5 + wall_side * 8, top_y - 10)
	spr.z_index = -1
	add_child(spr)

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(36, bottom_y - top_y + 70)
	shape.shape = rect
	shape.position = Vector2(0, (top_y - 70 + bottom_y) * 0.5)
	add_child(shape)
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)


func _on_enter(body: Node2D) -> void:
	if body is Player and not body.vines.has(self):
		body.vines.append(self)


func _on_exit(body: Node2D) -> void:
	if body is Player:
		body.vines.erase(self)
