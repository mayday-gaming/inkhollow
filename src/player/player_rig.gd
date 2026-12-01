class_name PlayerRig
extends Node2D
## Corpo del protagonista: Skeleton2D con ossa (Bone2D), arti in due segmenti e parti
## dipinte a doppia risoluzione, animato proceduralmente. Mantellina e sciarpa hanno
## fisica propria; un bordo di luce lo accende quando è controluce.
## Per l'arte definitiva basta sostituire i PNG in assets/art/characters/hero/.

signal footstep(front: bool)

const ART := "res://assets/art/characters/hero/"
const BODY_SCALE := 0.8
const HIP_Y := -46.0
const PART_SCALE := 0.5   # i PNG sono a doppia risoluzione

var player: Player
var climb_progress := 0.0

var _hip: Bone2D
var _torso: Bone2D
var _head: Bone2D
var _upper_f: Bone2D
var _fore_f: Bone2D
var _upper_b: Bone2D
var _fore_b: Bone2D
var _thigh_f: Bone2D
var _shin_f: Bone2D
var _thigh_b: Bone2D
var _shin_b: Bone2D
var _hair: Sprite2D
var _satchel: Sprite2D
var _eyes: HeroEyes
var _book: HeroEyes.Book
var _cape: Cape
var _scarves: Array[Scarf] = []
var _shadow: Sprite2D
var _rim: ShaderMaterial

var _phase := 0.0
var _time := 0.0
var _turn := 1.0
var _squash := Vector2.ONE
var _squash_vel := Vector2.ZERO
var _hair_angle := 0.0
var _hair_vel := 0.0
var _satchel_angle := 0.0
var _satchel_vel := 0.0
var _sit := 0.0
var _crouch := 0.0
var _stretch := 0.0
var _read := 0.0
var _last_step_sign := 0.0


func _ready() -> void:
	player = get_parent() as Player
	_rim = ShaderMaterial.new()
	_rim.shader = load("res://assets/shaders/rim_light.gdshader")
	var back := Color(0.72, 0.7, 0.78)
	var skeleton := Skeleton2D.new()
	add_child(skeleton)

	_hip = _bone(skeleton, "Hip", Vector2(0, HIP_Y))
	_thigh_b = _bone(_hip, "ThighBack", Vector2(-4, -2))
	_part(_thigh_b, "thigh", Vector2(0, 10), -5, back)
	_shin_b = _bone(_thigh_b, "ShinBack", Vector2(0, 20))
	_part(_shin_b, "shin", Vector2(3, 12), -5, back)
	_thigh_f = _bone(_hip, "ThighFront", Vector2(4, -2))
	_part(_thigh_f, "thigh", Vector2(0, 10), -1)
	_shin_f = _bone(_thigh_f, "ShinFront", Vector2(0, 20))
	_part(_shin_f, "shin", Vector2(3, 12), -1)

	_torso = _bone(_hip, "Torso", Vector2.ZERO)
	_part(_torso, "torso", Vector2(0, -20), 0)
	_satchel = _part(_hip, "satchel", Vector2(-13, 0), 1)
	_satchel.offset = Vector2(0, 14)
	_part(_torso, "hood", Vector2(-3, -42), 2)

	_upper_b = _bone(_torso, "UpperArmBack", Vector2(-7, -38))
	_part(_upper_b, "upper_arm", Vector2(0, 10), -6, back)
	_fore_b = _bone(_upper_b, "ForearmBack", Vector2(0, 20))
	_part(_fore_b, "forearm", Vector2(0, 10), -6, back)
	_upper_f = _bone(_torso, "UpperArmFront", Vector2(7, -38))
	_part(_upper_f, "upper_arm", Vector2(0, 10), 7)
	_fore_f = _bone(_upper_f, "ForearmFront", Vector2(0, 20))
	_part(_fore_f, "forearm", Vector2(0, 10), 8)

	_head = _bone(_torso, "Head", Vector2(1, -46))
	_hair = _part(_head, "hair_back", Vector2(-4, -26), 3)
	_hair.offset = Vector2(10, 30)
	_part(_head, "head", Vector2(3, -22), 4)
	_part(_head, "fringe", Vector2(6, -38), 6)
	_eyes = HeroEyes.new()
	_eyes.z_index = 5
	_head.add_child(_eyes)

	_book = HeroEyes.Book.new()
	_book.position = Vector2(17, -18)
	_book.z_index = 9
	_book.visible = false
	_torso.add_child(_book)

	var cape_anchor := Marker2D.new()
	cape_anchor.position = Vector2(-8, -40)
	_torso.add_child(cape_anchor)
	_cape = Cape.new()
	_cape.anchor = cape_anchor
	_cape.z_index = -8
	add_child(_cape)

	var scarf_anchor := Marker2D.new()
	scarf_anchor.position = Vector2(-3, -43)
	_torso.add_child(scarf_anchor)
	for spec in [[11, 7.0, 8.0, 0.0], [8, 6.5, 6.5, 1.7]]:
		var s := Scarf.new()
		s.anchor = scarf_anchor
		s.segments = spec[0]
		s.segment_length = spec[1]
		s.base_width = spec[2]
		s.phase = spec[3]
		s.z_index = -7
		add_child(s)
		_scarves.append(s)
	var knot := Sprite2D.new()
	knot.texture = load("res://assets/art/fx/glow.png")
	knot.modulate = Color("#e2674f")
	knot.scale = Vector2(0.075, 0.05)
	knot.position = Vector2(1, -43)
	knot.z_index = 3
	_torso.add_child(knot)

	_shadow = Sprite2D.new()
	_shadow.texture = load("res://assets/art/fx/glow.png")
	_shadow.modulate = Color(0.08, 0.03, 0.1, 0.4)
	_shadow.top_level = true
	_shadow.z_index = -9
	add_child(_shadow)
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


func _part(bone: Node2D, texture: String, pos: Vector2, z: int, tint := Color.WHITE) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(ART + texture + ".png")
	s.scale = Vector2.ONE * PART_SCALE
	s.position = pos
	s.z_index = z
	s.modulate = tint
	s.material = _rim
	bone.add_child(s)
	return s


func snap_facing() -> void:
	_turn = float(player.facing)


func on_jump() -> void:
	_squash = Vector2(0.84, 1.2)
	_crouch = 0.0


func on_land(fall_speed: float) -> void:
	var k := clampf(fall_speed / 1100.0, 0.15, 1.0)
	_squash = Vector2(1.0 + 0.22 * k, 1.0 - 0.26 * k)
	_crouch = k


func _process(delta: float) -> void:
	# Un frame lunghissimo (caricamento, scheda in background) farebbe esplodere le molle.
	delta = minf(delta, 1.0 / 30.0)
	_time += delta
	var v := player.velocity
	var cfg := player.cfg
	var speed := absf(v.x)
	var run_k := clampf((speed - float(cfg.walk_speed)) / (float(cfg.run_speed) - float(cfg.walk_speed)), 0.0, 1.0)
	var hip_y := HIP_Y
	var p := {"tf": 0.0, "sf": 0.1, "tb": 0.0, "sb": 0.1, "uf": 0.05, "ff": -0.15, "ub": -0.05, "fb": -0.15, "torso": 0.0, "head": 0.0}
	var rate := 14.0
	var look := Vector2.ZERO
	var squint := 1.0

	_sit = move_toward(_sit, 1.0 if player.sitting else 0.0, delta * 2.5)
	_crouch = move_toward(_crouch, 0.0, delta * 4.0)
	var idle := player.idle_time if player.state == Player.State.GROUND and not player.sitting else 0.0
	_read = move_toward(_read, 1.0 if idle > 20.0 else 0.0, delta * 2.0)
	var stretching := idle > 11.0 and idle < 13.0
	_stretch = move_toward(_stretch, 1.0 if stretching else 0.0, delta * 2.2)

	match player.state:
		Player.State.GROUND:
			if player.sliding:
				p = {"tf": -1.3, "sf": 0.15, "tb": -0.2, "sb": 1.6, "uf": -0.7, "ff": -0.4, "ub": 1.4, "fb": -0.2, "torso": -0.35, "head": 0.15}
				hip_y += 16.0
				rate = 18.0
			elif player.skidding:
				p = {"tf": -0.65, "sf": 0.25, "tb": 0.4, "sb": 0.7, "uf": -1.0, "ff": -0.3, "ub": 0.7, "fb": -0.2, "torso": -0.28, "head": 0.1}
				hip_y += 6.0
				rate = 20.0
			elif speed > 8.0:
				_phase += delta * speed / 30.0
				var amp := lerpf(0.55, 0.95, run_k) * clampf(speed / 120.0, 0.3, 1.0)
				var knee := lerpf(0.75, 1.45, run_k)
				var s := sin(_phase)
				p.tf = s * amp
				p.tb = -s * amp
				p.sf = 0.1 + knee * maxf(0.0, sin(_phase + 1.3))
				p.sb = 0.1 + knee * maxf(0.0, sin(_phase + PI + 1.3))
				var arm := amp * lerpf(0.8, 1.1, run_k)
				p.uf = -s * arm
				p.ub = s * arm
				p.ff = -lerpf(0.3, 1.25, run_k) - 0.3 * maxf(0.0, -s)
				p.fb = -lerpf(0.3, 1.25, run_k) - 0.3 * maxf(0.0, s)
				p.torso = lerpf(0.06, 0.22, run_k)
				p.head = -p.torso * 0.6
				hip_y -= absf(cos(_phase)) * lerpf(2.0, 5.0, run_k)
				rate = 26.0
				if signf(s) != _last_step_sign:
					_last_step_sign = signf(s)
					footstep.emit(s > 0.0)
			else:
				var breath := sin(_time * 2.1)
				hip_y -= breath * 0.8
				p.uf = 0.06 + breath * 0.03
				p.ub = -0.06 - breath * 0.03
				p.head = sin(_time * 0.7) * 0.04
				if idle > 6.0 and _read < 0.5:
					# Si guarda intorno, con calma.
					var glance := sin(idle * 0.9)
					look = Vector2(glance * 3.0, -absf(glance) * 1.5)
					p.head = -0.08 * absf(glance)
		Player.State.AIR:
			if player.gliding:
				p = {"tf": 0.35, "sf": 0.5, "tb": 0.5, "sb": 0.6, "uf": -1.95, "ff": -0.1, "ub": 1.9, "fb": -0.1, "torso": 0.25, "head": -0.2}
				rate = 9.0
			elif v.y < 0.0:
				p = {"tf": -0.9, "sf": 1.1, "tb": 0.35, "sb": 0.6, "uf": -2.6, "ff": -0.3, "ub": 2.3, "fb": -0.4, "torso": 0.08, "head": -0.05}
				rate = 12.0
			else:
				p = {"tf": -0.35, "sf": 0.45, "tb": 0.3, "sb": 0.8, "uf": -1.3, "ff": -0.4, "ub": 1.15, "fb": -0.3, "torso": -0.04, "head": 0.1}
				rate = 8.0
				look = Vector2(0, 1.5)
		Player.State.CLIMB:
			var c := climb_progress * 0.35
			p = {"tf": -0.9 + sin(c) * 0.45, "sf": 1.3 - sin(c) * 0.4, "tb": -0.6 - sin(c) * 0.45, "sb": 1.2 + sin(c) * 0.4,
				"uf": -2.8 + sin(c) * 0.35, "ff": -0.4, "ub": -2.8 - sin(c) * 0.35, "fb": -0.4, "torso": -0.05, "head": -0.2}
			look = Vector2(1, -2)
			rate = 18.0

	if _stretch > 0.0:
		var e := _ease(_stretch)
		p.uf = lerpf(p.uf, -2.95, e)
		p.ub = lerpf(p.ub, -2.75, e)
		p.ff = lerpf(p.ff, -0.1, e)
		p.fb = lerpf(p.fb, -0.1, e)
		p.torso = lerpf(p.torso, -0.12, e)
		hip_y -= 2.0 * e
		squint = 1.0 - 0.9 * e
	if _read > 0.0:
		var e := _ease(_read)
		p.uf = lerpf(p.uf, -0.55, e)
		p.ff = lerpf(p.ff, -1.45, e)
		p.ub = lerpf(p.ub, -0.35, e)
		p.fb = lerpf(p.fb, -1.5, e)
		p.head = lerpf(p.head, 0.28, e)
		look = look.lerp(Vector2(2, 2.5), e)
		squint = lerpf(squint, 0.7, e)
	_book.visible = _read > 0.6
	if _sit > 0.0:
		var e := _ease(_sit)
		hip_y = lerpf(hip_y, HIP_Y + 24.0, e)
		p.tf = lerpf(p.tf, -1.5, e)
		p.sf = lerpf(p.sf, 1.45, e)
		p.tb = lerpf(p.tb, -1.35, e)
		p.sb = lerpf(p.sb, 1.6, e)
		p.uf = lerpf(p.uf, -0.45, e)
		p.ff = lerpf(p.ff, -0.7, e)
		p.ub = lerpf(p.ub, 0.35, e)
		p.fb = lerpf(p.fb, -0.2, e)
		p.torso = lerpf(p.torso, -0.06, e)
		p.head = lerpf(p.head, -0.18 + sin(_time * 0.5) * 0.03, e)
		look = look.lerp(Vector2(1.5, -2.0), e)
	match player.pose:
		"sleep":
			p.head = 0.45
			p.torso = 0.06
			look = Vector2(0, 2)
			squint = 0.0
		"look_up":
			p.head = -0.42
			look = Vector2(1.5, -3.0)
		"pet":
			hip_y += 14.0
			p.tf = -1.0
			p.sf = 1.6
			p.tb = 0.2
			p.sb = 1.5
			p.uf = -1.1
			p.ff = -0.2
			p.torso = 0.3
			p.head = 0.25
			look = Vector2(2, 2)
		"wave":
			p.uf = -2.7 + sin(_time * 10.0) * 0.3
			p.ff = -0.4
	if _crouch > 0.0:
		hip_y += 9.0 * _crouch
		p.tf -= 0.45 * _crouch
		p.tb -= 0.45 * _crouch
		p.sf += 0.9 * _crouch
		p.sb += 0.9 * _crouch

	var k := 1.0 - exp(-rate * delta)
	_rot(_thigh_f, p.tf, k)
	_rot(_shin_f, p.sf, k)
	_rot(_thigh_b, p.tb, k)
	_rot(_shin_b, p.sb, k)
	_rot(_upper_f, p.uf, k)
	_rot(_fore_f, p.ff, k)
	_rot(_upper_b, p.ub, k)
	_rot(_fore_b, p.fb, k)
	_rot(_torso, p.torso, k)
	_rot(_head, p.head, k)
	_hip.position.y = lerpf(_hip.position.y, hip_y, 1.0 - exp(-20.0 * delta))
	_eyes.look = _eyes.look.lerp(look, 1.0 - exp(-6.0 * delta))
	_eyes.openness = lerpf(_eyes.openness, squint, 1.0 - exp(-8.0 * delta))

	# Fisica secondaria: capelli e borsa a molla.
	var hair_target := clampf(-absf(v.x) * 0.0011 + v.y * 0.0007, -0.5, 0.45)
	_hair_vel += ((hair_target - _hair_angle) * 120.0 - _hair_vel * 9.0) * delta
	_hair_angle += _hair_vel * delta
	_hair.rotation = _hair_angle
	var satchel_target := clampf(-v.x * 0.0012 * float(player.facing) - _hip.rotation, -0.7, 0.7)
	_satchel_vel += ((satchel_target - _satchel_angle) * 90.0 - _satchel_vel * 6.0) * delta
	_satchel_angle += _satchel_vel * delta
	_satchel.rotation = _satchel_angle

	_squash_vel += ((Vector2.ONE - _squash) * 260.0 - _squash_vel * 14.0) * delta
	_squash += _squash_vel * delta
	# Girarsi non è istantaneo: la scala passa per zero, come un foglio che si volta.
	_turn = move_toward(_turn, float(player.facing), delta * 9.0)
	scale = Vector2(BODY_SCALE * _turn * _squash.x, BODY_SCALE * _squash.y)

	_cape.facing = float(player.facing)
	_cape.lift = move_toward(_cape.lift, 1.0 if player.gliding else 0.0, delta * 3.0)
	_update_rim()


func _physics_process(_delta: float) -> void:
	# Ombra morbida sul terreno sotto i piedi.
	var from := player.global_position + Vector2(0, -8)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 420), 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		_shadow.visible = false
		return
	_shadow.visible = true
	var dist: float = hit.position.y - player.global_position.y
	var fade := clampf(1.0 - dist / 400.0, 0.0, 1.0)
	_shadow.global_position = hit.position + Vector2(0, -1)
	_shadow.scale = Vector2(0.24, 0.05) * lerpf(0.6, 1.0, fade)
	_shadow.modulate.a = 0.42 * fade * (1.0 - _sit * 0.3)


func _update_rim() -> void:
	var rim := TimeOfDay.rim_light(player.global_position)
	var flip := signf(scale.x) if absf(scale.x) > 0.01 else 1.0
	var dir: Vector2 = rim.dir
	_rim.set_shader_parameter("light_dir", Vector2(dir.x * flip, dir.y))
	_rim.set_shader_parameter("rim_color", rim.color)
	_rim.set_shader_parameter("strength", rim.strength)


func _rot(b: Node2D, target: float, k: float) -> void:
	b.rotation = lerp_angle(b.rotation, target, k)


func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)
