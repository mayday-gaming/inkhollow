class_name MelodyNote
extends Area2D
## Nota della "melodia nascosta": sparse per il mondo, spesso dove serve il meteo giusto.

var note_id := ""
var _time := randf() * 5.0
var _taken := false


func setup(def: Dictionary) -> void:
	note_id = str(def.id)
	position = Vector2(def.x, def.y)
	collision_layer = 0
	collision_mask = 2
	z_index = 6
	var shape := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 26.0
	shape.shape = c
	add_child(shape)
	var glow := Sprite2D.new()
	glow.texture = load("res://assets/art/fx/glow.png")
	glow.scale = Vector2.ONE * 0.4
	glow.modulate = Color(1.0, 0.85, 0.5, 0.6)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = add
	add_child(glow)
	body_entered.connect(_on_enter)
	if (GameState.data.get("notes", []) as Array).has(note_id):
		queue_free()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var bob := sin(_time * 2.0) * 5.0
	var c := Color("#ffe2a0")
	draw_set_transform(Vector2(0, bob), sin(_time * 1.3) * 0.15, Vector2.ONE)
	draw_set_transform(Vector2(-4, 8 + bob), -0.4, Vector2(1.0, 0.72))
	draw_circle(Vector2.ZERO, 8.0, c)
	draw_set_transform(Vector2(0, bob), 0.0, Vector2.ONE)
	draw_line(Vector2(3, 6), Vector2(3, -18), c, 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(3, -18), Vector2(14, -10), Vector2(12, -4), Vector2(3, -10)]), c)


func _on_enter(body: Node2D) -> void:
	if _taken or not body is Player:
		return
	_taken = true
	var notes: Array = GameState.data.get("notes", [])
	if not notes.has(note_id):
		notes.append(note_id)
	GameState.data["notes"] = notes
	AudioDirector.sfx("note_pickup", global_position, {"volume": -2.0})
	FxPool.burst("sparkle", global_position, {"amount": 16})
	var total := int(Data.config("melody").total)
	World.current.toast.say(Data.text("toast.note") % [notes.size(), total])
	World.current.save_now(false)
	Events.emit_event("nota")
	var t := create_tween()
	t.tween_property(self, "scale", Vector2.ONE * 1.8, 0.4).set_trans(Tween.TRANS_BACK)
	t.parallel().tween_property(self, "modulate:a", 0.0, 0.4)
	t.tween_callback(queue_free)
