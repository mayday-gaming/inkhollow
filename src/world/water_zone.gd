class_name WaterZone
extends Area2D
## Acqua: il ruscello si guada più lentamente; il laghetto è troppo fondo per essere
## attraversato a piedi, ma con la neve gela e diventa una lastra di ghiaccio.

var deep := false
var freezable := false
var surface_y := 0.0
var respawn := Vector2.ZERO
var span := Vector2.ZERO

var _water: Polygon2D
var _ice_body: StaticBody2D
var _ice_shape: CollisionShape2D
var _ice: Polygon2D
var _frozen := false
var _freeze := 0.0
var _player: Player


func setup(def: Dictionary, ground_y: Callable) -> void:
	collision_layer = 0
	collision_mask = 2
	deep = bool(def.get("deep", false))
	freezable = bool(def.get("freezable", false))
	var x0 := float(def.from)
	var x1 := float(def.to)
	var top := float(def.surface)
	var bottom := float(def.bottom)
	surface_y = top
	span = Vector2(x0, x1)
	add_to_group("water")
	if def.has("respawn"):
		respawn = Vector2(def.respawn[0], def.respawn[1])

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
		_water = Polygon2D.new()
		_water.polygon = poly
		var mat := ShaderMaterial.new()
		mat.shader = load("res://assets/shaders/water.gdshader")
		mat.set_shader_parameter("origin", Vector2(xs[0], top))
		mat.set_shader_parameter("height_px", bottom - top)
		if deep:
			mat.set_shader_parameter("deep", Color(0.12, 0.26, 0.36, 0.92))
		_water.material = mat
		_water.z_index = 5
		add_child(_water)
		if freezable:
			_build_ice(xs[0] - 4.0, xs[-1] + 4.0, top)

	var shape := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(x1 - x0, bottom - top + 30)
	shape.shape = r
	shape.position = Vector2((x0 + x1) * 0.5, (top + bottom) * 0.5 + 10)
	add_child(shape)
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)


func _build_ice(x0: float, x1: float, top: float) -> void:
	_ice_body = StaticBody2D.new()
	_ice_body.set_meta("surface", "ice")
	_ice_shape = CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(x1 - x0, 14)
	_ice_shape.shape = r
	_ice_shape.position = Vector2((x0 + x1) * 0.5, top + 5)
	_ice_shape.disabled = true
	_ice_body.add_child(_ice_shape)
	add_child(_ice_body)
	_ice = Polygon2D.new()
	_ice.polygon = PackedVector2Array([Vector2(x0, top - 2), Vector2(x1, top - 2), Vector2(x1 - 6, top + 12), Vector2(x0 + 6, top + 12)])
	_ice.vertex_colors = PackedColorArray([Color("#eaf6ff"), Color("#d6ecff"), Color("#a9cbe8"), Color("#b9d8f0")])
	_ice.z_index = 6
	_ice.modulate.a = 0.0
	add_child(_ice)


func _process(delta: float) -> void:
	if not freezable:
		return
	_freeze = move_toward(_freeze, smoothstep(0.45, 0.65, Weather.cold), delta * 0.4)
	_ice.modulate.a = _freeze
	_water.modulate = Color(1, 1, 1, 1).lerp(Color(0.85, 0.95, 1.0, 0.75), _freeze)
	var should := _freeze > 0.8
	if should != _frozen:
		_frozen = should
		_ice_shape.set_deferred("disabled", not should)
		if should:
			AudioDirector.sfx("step_ice_0", global_position, {"volume": -6.0, "pitch": 0.6})


func _physics_process(_delta: float) -> void:
	if deep and _player and not _frozen and _player.global_position.y > surface_y + 34.0 and _player.controls_enabled:
		World.current.soft_respawn(respawn, Data.text("toast.pond"))


func _on_enter(body: Node2D) -> void:
	if body is Player:
		_player = body
		body.water_count += 1
		if not _frozen and body.velocity.y > 200.0:
			FxPool.burst("splash", Vector2(body.global_position.x, surface_y), {"amount": 8})
			AudioDirector.sfx("splash", body.global_position, {"volume": -6.0})


func _on_exit(body: Node2D) -> void:
	if body is Player:
		_player = null
		body.water_count = maxi(body.water_count - 1, 0)
