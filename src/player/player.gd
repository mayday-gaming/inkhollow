class_name Player
extends CharacterBody2D
## Il protagonista. L'origine del nodo è ai piedi.
## Movimento morbido: accelerazioni e frenate a curva, coyote time, jump buffer,
## salto ad altezza variabile con "sospensione" in cima, arrampicata, rimbalzi sui funghi.

signal landed(impact: float)
signal jumped

enum State { GROUND, AIR, CLIMB }

var cfg: Dictionary
var state := State.GROUND
var facing := 1
var controls_enabled := true
var idle_time := 0.0
var sitting := false
var water_count := 0
var vines: Array[Vine] = []
var rig: PlayerRig

var _coyote := 0.0
var _buffer := 0.0
var _jumping := false
var _was_on_floor := true
var _fall_peak := 0.0
var _climb_cooldown := 0.0


func _ready() -> void:
	cfg = Data.config("movement")
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 16.0
	floor_constant_speed = true
	var shape := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 13.0
	capsule.height = 78.0
	shape.shape = capsule
	shape.position = Vector2(0, -39)
	add_child(shape)
	rig = PlayerRig.new()
	add_child(rig)


func _physics_process(delta: float) -> void:
	var dir := 0.0
	var vdir := 0.0
	var jump_pressed := false
	var jump_held := false
	var run := false
	if controls_enabled:
		dir = InputHub.move_axis()
		vdir = InputHub.vertical_axis()
		jump_pressed = Input.is_action_just_pressed("jump")
		jump_held = Input.is_action_pressed("jump")
		run = InputHub.is_running()

	var any_input := absf(dir) > 0.1 or absf(vdir) > 0.4 or jump_pressed
	if sitting and any_input:
		stand_up()

	_buffer = float(cfg.jump_buffer) if jump_pressed else maxf(_buffer - delta, 0.0)
	_climb_cooldown = maxf(_climb_cooldown - delta, 0.0)

	if state == State.CLIMB:
		_climb(dir, vdir, jump_pressed)
	else:
		_move(delta, dir, vdir, run, jump_held)

	move_and_slide()
	_after_move(jump_held)

	if absf(dir) > 0.1 and state != State.CLIMB:
		facing = 1 if dir > 0.0 else -1
	if state == State.GROUND and not any_input and absf(velocity.x) < 6.0:
		idle_time += delta
	else:
		idle_time = 0.0


func _move(delta: float, dir: float, vdir: float, run: bool, jump_held: bool) -> void:
	var on_floor := is_on_floor()
	_coyote = float(cfg.coyote_time) if on_floor else _coyote - delta

	var speed: float = cfg.run_speed if run else cfg.walk_speed
	if water_count > 0:
		speed *= float(cfg.water_speed_scale)
	var target := dir * speed
	var accel: float
	if on_floor:
		if absf(dir) < 0.1:
			accel = cfg.ground_decel
		elif signf(dir) != signf(velocity.x) and absf(velocity.x) > 10.0:
			accel = cfg.turn_accel
		else:
			accel = cfg.ground_accel
	else:
		accel = cfg.air_accel if absf(dir) > 0.1 else cfg.air_decel
	velocity.x = move_toward(velocity.x, target, accel * delta)

	if not on_floor:
		var g: float = cfg.gravity_up if velocity.y < 0.0 else cfg.gravity_down
		if absf(velocity.y) < float(cfg.apex_threshold) and jump_held:
			g *= float(cfg.apex_gravity_scale)
		velocity.y = minf(velocity.y + g * delta, float(cfg.max_fall))
		if _jumping and velocity.y < 0.0 and not jump_held:
			velocity.y *= float(cfg.jump_cut)
			_jumping = false

	if _buffer > 0.0 and _coyote > 0.0:
		_jump(float(cfg.jump_velocity))

	var wants_climb := vdir < -0.5 or (vdir > 0.5 and not on_floor)
	if not vines.is_empty() and wants_climb and _climb_cooldown <= 0.0:
		_start_climb()


func _jump(strength: float) -> void:
	velocity.y = -strength
	_buffer = 0.0
	_coyote = 0.0
	_jumping = true
	state = State.AIR
	rig.on_jump()
	jumped.emit()


func _start_climb() -> void:
	state = State.CLIMB
	velocity = Vector2.ZERO
	_jumping = false
	facing = vines.back().wall_side


func _climb(dir: float, vdir: float, jump_pressed: bool) -> void:
	if vines.is_empty():
		state = State.AIR
		return
	var vine: Vine = vines.back()
	velocity.y = vdir * float(cfg.climb_speed)
	velocity.x = (vine.global_position.x - global_position.x) * 12.0
	rig.climb_progress += absf(velocity.y) / 60.0

	if jump_pressed:
		state = State.AIR
		var away: float = -float(vine.wall_side) if absf(dir) < 0.1 else signf(dir)
		velocity = Vector2(away * float(cfg.walk_speed), -float(cfg.climb_jump_velocity))
		_jumping = true
		_buffer = 0.0
		_climb_cooldown = 0.3
		rig.on_jump()
		return
	if global_position.y <= vine.top_y + 6.0 and vdir < 0.0:
		# In cima: un piccolo balzo per scavalcare il bordo.
		state = State.AIR
		velocity = Vector2(vine.wall_side * 150.0, -float(cfg.climb_top_hop))
		_climb_cooldown = 0.4
		return
	if is_on_floor() and vdir > 0.0:
		state = State.GROUND


func _after_move(jump_held: bool) -> void:
	var on_floor := is_on_floor()
	if state != State.CLIMB:
		if on_floor and not _was_on_floor:
			if not _try_bounce(jump_held):
				rig.on_land(_fall_peak)
				landed.emit(_fall_peak)
			_fall_peak = 0.0
		if not on_floor:
			_fall_peak = maxf(_fall_peak, velocity.y)
		if state != State.AIR or on_floor:
			state = State.GROUND if on_floor else State.AIR
		if on_floor and velocity.y >= 0.0:
			_jumping = false
	_was_on_floor = on_floor and state != State.AIR


func _try_bounce(jump_held: bool) -> bool:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var col := c.get_collider()
		if col and col.has_meta("bounce") and c.get_normal().y < -0.6:
			_jump(float(cfg.bounce_velocity_held if jump_held else cfg.bounce_velocity))
			_jumping = false
			var owner_node: Object = col.get_meta("bounce")
			if owner_node and owner_node.has_method("bounced"):
				owner_node.bounced()
			return true
	return false


func sit() -> void:
	sitting = true


func stand_up() -> void:
	sitting = false
	idle_time = 0.0


func place(pos: Vector2, face := 1) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	facing = face
	state = State.AIR
	_was_on_floor = false
	_fall_peak = 0.0
	rig.snap_facing()
