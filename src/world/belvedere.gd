class_name Belvedere
extends Area2D
## Punto panorama: se ci si ferma, il personaggio si siede, l'interfaccia sparisce e la
## camera si allontana sulla vista. La prima volta, qui si nasconde una sorpresa.

const SIT_AFTER := 1.6
const PANORAMA_AFTER := 2.6

var world: World
var surprise: LitWindowSurprise
var _inside := false
var _panorama := false


func setup(def: Dictionary, p_world: World, top: float, bottom: float) -> void:
	world = p_world
	collision_layer = 0
	collision_mask = 2
	var x0 := float(def.from)
	var x1 := float(def.to)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(x1 - x0, bottom - top)
	shape.shape = rect
	shape.position = Vector2((x0 + x1) * 0.5, (top + bottom) * 0.5)
	add_child(shape)
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)
	if def.has("surprise"):
		surprise = LitWindowSurprise.new()
		add_child(surprise)
		surprise.setup(world, def.surprise)


func _physics_process(_delta: float) -> void:
	if not _inside:
		return
	var p := world.player
	if surprise and surprise.running:
		return
	if p.controls_enabled and p.idle_time > SIT_AFTER and not p.sitting:
		p.sit()
	if p.idle_time > PANORAMA_AFTER and not _panorama:
		_start_panorama()
	elif _panorama and p.idle_time < 0.05:
		_end_panorama()


func _start_panorama() -> void:
	_panorama = true
	world.set_ui_hidden("panorama", true)
	AudioDirector.panorama = true
	if surprise and not surprise.seen() and GameState.flag("pagina_1"):
		surprise.play()
	else:
		world.camera.push_override("panorama", {"zoom": 0.84, "offset": Vector2(0, -90), "speed": 0.35, "handheld": 0.6})


func _end_panorama() -> void:
	_panorama = false
	AudioDirector.panorama = false
	world.camera.pop_override("panorama")
	world.set_ui_hidden("panorama", false)


func _on_enter(body: Node2D) -> void:
	if body is Player:
		_inside = true


func _on_exit(body: Node2D) -> void:
	if body is Player:
		_inside = false
		if _panorama:
			_end_panorama()
