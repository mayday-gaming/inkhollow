class_name PlayerRig
extends Node2D
## Corpo del protagonista: uno Skeleton2D con ossa (Bone2D) e parti dipinte separate,
## animato proceduralmente. Quando arriverà l'arte definitiva basta sostituire i PNG
## in assets/art/characters/hero/ (stesse dimensioni, stesso perno in alto).

const ART := "res://assets/art/characters/hero/"
const BODY_SCALE := 0.85
const HIP_Y := -36.0

var player: Player
var climb_progress := 0.0

var _hip: Bone2D
var _torso: Bone2D
var _head: Bone2D
var _arm_front: Bone2D
var _arm_back: Bone2D
var _leg_front: Bone2D
var _leg_back: Bone2D
var _hair: Sprite2D
var _scarf: Scarf

var _phase := 0.0
var _time := 0.0
var _turn := 1.0
var _squash := Vector2.ONE
var _squash_vel := Vector2.ZERO
var _hair_angle := 0.0
var _hair_vel := 0.0
var _sit := 0.0


func _ready() -> void:
	player = get_parent() as Player
	var skeleton := Skeleton2D.new()
	add_child(skeleton)
	var back_tint := Color(0.74, 0.72, 0.78)

	_hip = _bone(skeleton, "Hip", Vector2(0, HIP_Y))
	_leg_back = _bone(_hip, "LegBack", Vector2(-3, -2))
	_part(_leg_back, "leg", Vector2(0, 17), -2, back_tint)
	_torso = _bone(_hip, "Torso", Vector2.ZERO)
	_part(_torso, "torso", Vector2(0, -24), 0)
	_arm_back = _bone(_torso, "ArmBack", Vector2(-5, -42))
	_part(_arm_back, "arm", Vector2(0, 14), -3, back_tint)
	_leg_front = _bone(_hip, "LegFront", Vector2(4, -2))
	_part(_leg_front, "leg", Vector2(0, 17), 1)
	_arm_front = _bone(_torso, "ArmFront", Vector2(5, -42))
	_part(_arm_front, "arm", Vector2(0, 14), 3)
	_head = _bone(_torso, "Head", Vector2(1, -50))
	_part(_head, "head", Vector2(0, -19), 4)
	_hair = _part(_head, "hair", Vector2(3, -36), 5)
	_hair.offset = Vector2(-4, 8)

	var anchor := Marker2D.new()
	anchor.position = Vector2(-2, -47)
	_torso.add_child(anchor)
	_scarf = Scarf.new()
	_scarf.anchor = anchor
	_scarf.z_index = -4
	add_child(_scarf)
	scale = Vector2.ONE * BODY_SCALE


func _bone(parent: Node, bone_name: String, pos: Vector2) -> Bone2D:
	var b := Bone2D.new()
	b.name = bone_name
	b.position = pos
	b.set_autocalculate_length_and_angle(false)
	b.set_length(16.0)
	b.rest = b.transform
	parent.add_child(b)
	return b


func _part(bone: Bone2D, texture: String, pos: Vector2, z: int, tint := Color.WHITE) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(ART + texture + ".png")
	s.position = pos
	s.z_index = z
	s.modulate = tint
	bone.add_child(s)
	return s


func snap_facing() -> void:
	_turn = float(player.facing)


func on_jump() -> void:
	_squash = Vector2(0.84, 1.2)


func on_land(fall_speed: float) -> void:
	var k := clampf(fall_speed / 1100.0, 0.15, 1.0)
	_squash = Vector2(1.0 + 0.28 * k, 1.0 - 0.32 * k)


func _process(delta: float) -> void:
	# Un frame lunghissimo (caricamento, scheda in background) farebbe esplodere le molle.
	delta = minf(delta, 1.0 / 30.0)
	_time += delta
	var v := player.velocity
	var cfg := player.cfg
	var speed := absf(v.x)
	var run_k := clampf((speed - float(cfg.walk_speed)) / (float(cfg.run_speed) - float(cfg.walk_speed)), 0.0, 1.0)
	var hip_y := HIP_Y
	var t := {"leg_f": 0.0, "leg_b": 0.0, "arm_f": 0.0, "arm_b": 0.0, "torso": 0.0, "head": 0.0}
	var rate := 14.0

	_sit = move_toward(_sit, 1.0 if player.sitting else 0.0, delta * 2.5)

	match player.state:
		Player.State.GROUND:
			if speed > 8.0:
				_phase += delta * speed / 30.0
				var amp := lerpf(0.5, 0.95, run_k) * clampf(speed / 120.0, 0.25, 1.0)
				var s := sin(_phase)
				t.leg_f = s * amp
				t.leg_b = -s * amp
				t.arm_f = -s * amp * 0.85
				t.arm_b = s * amp * 0.85
				t.torso = lerpf(0.06, 0.2, run_k)
				t.head = -t.torso * 0.6
				hip_y -= absf(cos(_phase)) * lerpf(2.0, 5.0, run_k)
				rate = 26.0
			else:
				var breath := sin(_time * 2.1)
				hip_y -= breath * 0.8
				t.arm_f = 0.05 + breath * 0.03
				t.arm_b = -0.05 - breath * 0.03
				t.head = sin(_time * 0.7) * 0.04
		Player.State.AIR:
			if v.y < 0.0:
				t.leg_f = -0.7
				t.leg_b = 0.35
				t.arm_f = -2.5
				t.arm_b = 2.3
				t.torso = 0.08
			else:
				t.leg_f = 0.25
				t.leg_b = -0.35
				t.arm_f = -1.25
				t.arm_b = 1.1
				t.torso = -0.04
				t.head = 0.1
			rate = 10.0
		Player.State.CLIMB:
			var p := climb_progress * 0.35
			t.arm_f = -2.75 + sin(p) * 0.35
			t.arm_b = -2.75 - sin(p) * 0.35
			t.leg_f = -0.55 + sin(p) * 0.45
			t.leg_b = -0.3 - sin(p) * 0.45
			t.torso = -0.05
			t.head = -0.15
			rate = 18.0

	if _sit > 0.0:
		var e := _sit * _sit * (3.0 - 2.0 * _sit)
		hip_y = lerpf(hip_y, HIP_Y + 20.0, e)
		t.leg_f = lerpf(t.leg_f, -1.5, e)
		t.leg_b = lerpf(t.leg_b, -1.35, e)
		t.arm_f = lerpf(t.arm_f, -0.35, e)
		t.arm_b = lerpf(t.arm_b, 0.25, e)
		t.torso = lerpf(t.torso, -0.08, e)
		t.head = lerpf(t.head, -0.18 + sin(_time * 0.5) * 0.03, e)

	var k := 1.0 - exp(-rate * delta)
	_leg_front.rotation = lerp_angle(_leg_front.rotation, t.leg_f, k)
	_leg_back.rotation = lerp_angle(_leg_back.rotation, t.leg_b, k)
	_arm_front.rotation = lerp_angle(_arm_front.rotation, t.arm_f, k)
	_arm_back.rotation = lerp_angle(_arm_back.rotation, t.arm_b, k)
	_torso.rotation = lerp_angle(_torso.rotation, t.torso, k)
	_head.rotation = lerp_angle(_head.rotation, t.head, k)
	_hip.position.y = lerpf(_hip.position.y, hip_y, 1.0 - exp(-20.0 * delta))

	# Capelli: una molla che reagisce alla velocità (fisica secondaria).
	var hair_target := clampf(-absf(v.x) * 0.0012 + v.y * 0.0007, -0.6, 0.5)
	_hair_vel += ((hair_target - _hair_angle) * 120.0 - _hair_vel * 9.0) * delta
	_hair_angle += _hair_vel * delta
	_hair.rotation = _hair_angle

	# Squash & stretch con ritorno elastico.
	_squash_vel += ((Vector2.ONE - _squash) * 260.0 - _squash_vel * 14.0) * delta
	_squash += _squash_vel * delta

	# Girarsi non è istantaneo: la scala passa per zero, come un foglio che si volta.
	_turn = move_toward(_turn, float(player.facing), delta * 9.0)
	scale = Vector2(BODY_SCALE * _turn * _squash.x, BODY_SCALE * _squash.y)
