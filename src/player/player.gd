class_name Player
extends CharacterBody2D
## Il protagonista. L'origine del nodo è ai piedi.
## Movimento morbido: accelerazioni e frenate a curva, coyote time, jump buffer,
## salto ad altezza variabile con "sospensione" in cima, arrampicata, rimbalzi sui funghi,
## scivolata (giù mentre si corre), sbandata in curva e planata quando c'è vento.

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
var sliding := false
var skidding := false
var gliding := false
var surface := "grass"
var pose := "none"            # posa da regia (cutscene): sleep, look_up, pet, wave...
var emote_height := 118.0
var _auto_x := INF
var _song_cd := 0.0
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
	capsule.radius = 14.0
	capsule.height = 88.0
	shape.shape = capsule
	shape.position = Vector2(0, -44)
	add_child(shape)
	rig = PlayerRig.new()
	add_child(rig)
	rig.footstep.connect(_on_footstep)


func _physics_process(delta: float) -> void:
	var dir := 0.0
	var vdir := 0.0
	var jump_pressed := false
	var jump_held := false
	var run := false
	if not controls_enabled and _auto_x != INF:
		var dx := _auto_x - global_position.x
		if absf(dx) < 8.0:
			_auto_x = INF
		else:
			dir = signf(dx)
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
	_song_cd = maxf(_song_cd - delta, 0.0)

	if state == State.CLIMB:
		_climb(dir, vdir, jump_pressed)
	else:
		_move(delta, dir, vdir, run, jump_held)

	move_and_slide()
	_after_move(jump_held)

	if absf(dir) > 0.1 and state != State.CLIMB:
		facing = 1 if dir > 0.0 else -1
	AudioDirector.feel(absf(velocity.x) > 40.0 or state == State.CLIMB, absf(velocity.x) > float(cfg.walk_speed) * 1.1 or state == State.AIR, delta)
	if state == State.GROUND and not any_input and absf(velocity.x) < 6.0:
		idle_time += delta
	else:
		idle_time = 0.0


func _move(delta: float, dir: float, vdir: float, run: bool, jump_held: bool) -> void:
	var on_floor := is_on_floor()
	_coyote = float(cfg.coyote_time) if on_floor else _coyote - delta
	var slippery := on_floor and surface == "ice"

	# Scivolata: giù mentre si corre. Conserva lo slancio e accelera in discesa.
	if on_floor and not sliding and vdir > 0.5 and absf(velocity.x) > float(cfg.walk_speed) * 0.9:
		sliding = true
		Events.emit_event("slide")
		FxPool.burst("dust", global_position, {"amount": 10, "direction": -signf(velocity.x)})
		AudioDirector.sfx("slide", global_position)
	if sliding:
		if not on_floor or vdir <= 0.5 or absf(velocity.x) < 60.0:
			sliding = false
		else:
			var downhill := get_floor_normal().x * float(cfg.gravity_down) * 0.5
			velocity.x = move_toward(velocity.x, 0.0, float(cfg.slide_friction) * (0.3 if slippery else 1.0) * delta) + downhill * delta
			if Engine.get_physics_frames() % 6 == 0:
				FxPool.burst("dust", global_position, {"amount": 3, "direction": -signf(velocity.x)})

	if not sliding:
		var speed: float = cfg.run_speed if run else cfg.walk_speed
		if water_count > 0 and surface != "ice":
			speed *= float(cfg.water_speed_scale)
		var target := dir * speed
		if gliding:
			target += Weather.wind_vector().x * float(cfg.glide_push)
		var accel: float
		if on_floor:
			if absf(dir) < 0.1:
				accel = cfg.ground_decel
			elif signf(dir) != signf(velocity.x) and absf(velocity.x) > 10.0:
				accel = cfg.turn_accel
			else:
				accel = cfg.ground_accel
			if slippery:
				accel *= float(cfg.ice_grip)
		else:
			accel = cfg.air_accel if absf(dir) > 0.1 or gliding else cfg.air_decel
		velocity.x = move_toward(velocity.x, target, accel * delta)

	var was_skidding := skidding
	skidding = on_floor and not sliding and absf(dir) > 0.1 and signf(dir) != signf(velocity.x) and absf(velocity.x) > 170.0
	if skidding and not was_skidding:
		FxPool.burst("dust", global_position + Vector2(signf(velocity.x) * 10.0, 0), {"amount": 8, "direction": signf(velocity.x)})
		AudioDirector.sfx("skid", global_position)

	# Planata: in aria, tenendo premuto salto mentre soffia il vento.
	var was_gliding := gliding
	gliding = not on_floor and velocity.y > 0.0 and jump_held and Weather.wind_strength() > float(cfg.glide_min_wind)
	if gliding and not was_gliding:
		Events.emit_event("glide")

	if not on_floor:
		var g: float = cfg.gravity_up if velocity.y < 0.0 else cfg.gravity_down
		if absf(velocity.y) < float(cfg.apex_threshold) and jump_held:
			g *= float(cfg.apex_gravity_scale)
		var max_fall := float(cfg.max_fall)
		if gliding:
			g *= float(cfg.glide_gravity_scale)
			max_fall = float(cfg.glide_max_fall)
		velocity.y = minf(velocity.y + g * delta, max_fall) if velocity.y <= max_fall else move_toward(velocity.y, max_fall, 2400.0 * delta)
		if _jumping and velocity.y < 0.0 and not jump_held:
			velocity.y *= float(cfg.jump_cut)
			_jumping = false

	if _buffer > 0.0 and _coyote > 0.0:
		sliding = false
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
	AudioDirector.sfx("jump", global_position)
	FxPool.burst("dust", global_position, {"amount": 5})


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
	var before := int(rig.climb_progress / 9.0)
	rig.climb_progress += absf(velocity.y) / 60.0
	if int(rig.climb_progress / 9.0) != before:
		AudioDirector.sfx("climb", global_position, {"volume": -12.0})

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
			_update_surface()
			_check_note_ledge()
			if not _try_bounce(jump_held):
				rig.on_land(_fall_peak)
				landed.emit(_fall_peak)
				var impact := clampf(_fall_peak / 1100.0, 0.0, 1.0)
				FxPool.burst(_step_fx(), global_position, {"amount": int(4 + impact * 14)})
				AudioDirector.sfx("land", global_position, {"volume": lerpf(-10.0, 0.0, impact), "surface": _effective_surface()})
			_fall_peak = 0.0
		if not on_floor:
			_fall_peak = maxf(_fall_peak, velocity.y)
		if state != State.AIR or on_floor:
			state = State.GROUND if on_floor else State.AIR
		if on_floor and velocity.y >= 0.0:
			_jumping = false
		if on_floor:
			_update_surface()
		if not on_floor:
			sliding = false
			skidding = false
	_was_on_floor = on_floor and state != State.AIR


func _try_bounce(jump_held: bool) -> bool:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var col := c.get_collider()
		if col and col.has_meta("bounce") and c.get_normal().y < -0.6:
			_jump(float(cfg.bounce_velocity_held if jump_held else cfg.bounce_velocity))
			_jumping = false
			AudioDirector.sfx("bounce", global_position)
			Events.emit_event("bounce")
			var owner_node: Object = col.get_meta("bounce")
			if owner_node and owner_node.has_method("bounced"):
				owner_node.bounced()
			return true
	return false


func _check_note_ledge() -> void:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i).get_collider()
		if col and col.has_meta("note") and World.current:
			World.current.on_note_ledge(col)
			return


func _update_surface() -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y < -0.5:
			var col := c.get_collider()
			surface = str(col.get_meta("surface", "grass")) if col else "grass"
			return


## Superficie "percepita": l'acqua e il meteo cambiano il suono e la polvere dei passi.
func _effective_surface() -> String:
	if water_count > 0 and surface != "ice":
		return "water"
	if surface in ["grass", "dirt"] and Weather.snow_cover() > 0.5:
		return "snow"
	return surface


func _step_fx() -> String:
	match _effective_surface():
		"water": return "splash"
		"snow": return "snow_puff"
		"ice": return "ice_glint"
	return "dust"


func _on_footstep(front: bool) -> void:
	var run := absf(velocity.x) > float(cfg.walk_speed) * 1.1
	AudioDirector.footstep(_effective_surface(), global_position, run)
	if run or _effective_surface() in ["water", "snow"]:
		FxPool.burst(_step_fx(), global_position + Vector2(4.0 if front else -4.0, 0), {"amount": 3 if run else 2, "direction": -signf(velocity.x)})


## Pose e gesti richiesti dalle cutscene.
func set_pose(p: String) -> void:
	match p:
		"sit":
			sitting = true
		"stand":
			sitting = false
			pose = "none"
		"sleep":
			sitting = true
			pose = "sleep"
		"happy":
			if is_on_floor():
				velocity.y = -330.0
				rig.on_jump()
			pose = "none"
		_:
			pose = p


func auto_walk(x: float) -> void:
	_auto_x = x
	sitting = false


func auto_walking() -> bool:
	return _auto_x != INF


## L'ocarina: quattro note (do, mi, sol, do) che svegliano le cose addormentate.
func play_song() -> void:
	if _song_cd > 0.0:
		return
	_song_cd = 2.0
	sitting = false
	pose = "wave"
	Events.emit_event("song", {"x": global_position.x, "y": global_position.y - 40.0})
	for st in [0, 4, 7, 12]:
		AudioDirector.sfx("ocarina", global_position, {"volume": -2.0, "pitch": pow(2.0, st / 12.0)})
		var n := preload("res://src/player/music_note.gd").new()
		get_parent().add_child(n)
		n.global_position = global_position + Vector2(10 * facing, -90)
		await get_tree().create_timer(0.22).timeout
	pose = "none"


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
