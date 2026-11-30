class_name WaterZone
extends Area2D
## Acqua bassa: si guada più lentamente, e l'acqua passa davanti alle gambe.

func setup(def: Dictionary, ground_y: Callable) -> void:
	collision_layer = 0
	collision_mask = 2
	var x0 := float(def.from)
	var x1 := float(def.to)
	var top := float(def.surface)
	var bottom := float(def.bottom)

	# La superficie va da sponda a sponda; il fondo segue il profilo del terreno.
	var xs: Array[float] = []
	var x := x0
	while x <= x1:
		if float(ground_y.call(x)) > top:
			xs.append(x)
		x += 4.0
	if xs.size() > 1:
		var poly := PackedVector2Array()
		poly.append(Vector2(xs[0], top - 6.0))
		poly.append(Vector2(xs[-1], top - 6.0))
		for i in range(xs.size() - 1, -1, -1):
			poly.append(Vector2(xs[i], float(ground_y.call(xs[i])) + 2.0))
		var water := Polygon2D.new()
		water.polygon = poly
		var mat := ShaderMaterial.new()
		mat.shader = load("res://assets/shaders/water.gdshader")
		mat.set_shader_parameter("origin", Vector2(xs[0], top))
		mat.set_shader_parameter("height_px", bottom - top)
		water.material = mat
		water.z_index = 5
		add_child(water)

	var shape := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(x1 - x0, bottom - top + 30)
	shape.shape = r
	shape.position = Vector2((x0 + x1) * 0.5, (top + bottom) * 0.5 + 10)
	add_child(shape)
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)


func _on_enter(body: Node2D) -> void:
	if body is Player:
		body.water_count += 1


func _on_exit(body: Node2D) -> void:
	if body is Player:
		body.water_count = maxi(body.water_count - 1, 0)
