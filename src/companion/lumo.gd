class_name Lumo
extends Node2D
## Lumo, la volpe con la lanterna sulla coda. Compagno di viaggio:
## - segue Tilde camminando e balzando tra le sporgenze (non cade mai, al massimo
##   ricompare accanto a lei con una scintilla se resta troppo indietro);
## - la lanterna illumina davvero (Light2D) e fa apparire le cose che il bosco ha
##   dimenticato (le piattaforme d'inchiostro);
## - commenta luoghi, meteo ed eventi, ricorda ciò che avete vissuto, si siede quando
##   ti fermi, sbadiglia, si lascia accarezzare (l'amicizia cresce);
## - su comando raggiunge posti dove Tilde non arriva (FoxSpot).

enum State { WILD, FOLLOW, GO, SCRIPT, HIDDEN }

const ART := "res://assets/art/characters/lumo/"
const REVEAL_RADIUS := 235.0
const MAX_SPEED := 440.0

var world: World
var player: Player
var state := State.WILD
var facing := 1.0
var anim := "none"
var emote_height := 78.0
var home := Vector2.ZERO

var _vel := 0.0
var _hop: Dictionary = {}
var _target_x := INF
var _script_speed := 160.0
var _path: Array = []
var _spot: Node2D
var _return_path: Array = []
var _time := 0.0
var _phase := 0.0
var _sit := 0.0
var _lost_timer := 0.0
var _bark_cd := 0.0
var _water_timer := 0.0
var _idle_bark := 0.0
var _pet_cd := 0.0
var _glow := 0.0
var _performing := false

var _rig: Node2D
var _body: Node2D
var _head: Node2D
var _tail: Node2D
var _legs: Array[Node2D] = []
var _tail_segs: Array[Node2D] = []
var _ear_f: Node2D
var _ear_b: Node2D
var _face: Node2D
var _blink := 0.0
var _blink_t := 2.5
var _ear_kick := 0.0
var _ear_t := 3.0
var _which_ear := 0

## Parte della marionetta: un perno con la texture già allineata (vedi gen_puppets.py).
const PART_OFFSETS := {
	"body": Vector2(-64, -36), "head": Vector2(-34, -36), "ear_b": Vector2(-16, -40), "ear_f": Vector2(-16, -40),
	"tail1": Vector2(-68, -28), "tail2": Vector2(-68, -28), "tail3": Vector2(-68, -28), "leg": Vector2(-10, -2),
}
var _lantern: Node2D
var _light: PointLight2D
var _bubble: PanelContainer
var _bubble_label: Label
var _bubble_t := 0.0
var _barks: Dictionary


func setup(p_world: World, pos: Vector2) -> void:
	world = p_world
	player = world.player
	home = pos
	global_position = pos
	z_index = 1
	_barks = Data.load_json("res://data/companion/lumo.json")
	_build()
	Weather.changed.connect(_on_weather)
	TimeOfDay.phase_changed.connect(_on_phase)
	Events.fired.connect(_on_event)


func _build() -> void:
	_rig = Node2D.new()
	add_child(_rig)
	var rim: ShaderMaterial = ShaderMaterial.new()
	rim.shader = load("res://assets/shaders/rim_light.gdshader")
	var back := Color(0.78, 0.72, 0.72)
	for i in 4:
		var leg := _part("leg", rim)
		leg.position = Vector2(16.0 if i < 2 else -16.0, -21.0)
		leg.z_index = -1 if i % 2 == 1 else 1
		if i % 2 == 1:
			leg.modulate = back
		_rig.add_child(leg)
		_legs.append(leg)
	# Coda in tre segmenti: ognuno segue il precedente con un po' di ritardo.
	_tail = Node2D.new()
	_tail.position = Vector2(-26, -36)
	_rig.add_child(_tail)
	var parent: Node2D = _tail
	for i in 3:
		var seg := _part("tail%d" % (i + 1), rim)
		seg.position = Vector2.ZERO if i == 0 else Vector2(-18, 0)
		seg.z_index = -1
		parent.add_child(seg)
		_tail_segs.append(seg)
		parent = seg
	_lantern = preload("res://src/companion/lantern.gd").new()
	_lantern.position = Vector2(-18, 6)
	parent.add_child(_lantern)
	_body = _part("body", rim)
	_body.position = Vector2(0, -30)
	_rig.add_child(_body)
	_head = Node2D.new()
	_head.position = Vector2(26, -46)
	_head.z_index = 2
	_rig.add_child(_head)
	_ear_b = _part("ear_b", rim)
	_ear_b.position = Vector2(-6, -12)
	_ear_b.z_index = -1
	_head.add_child(_ear_b)
	var head_spr := _part("head", rim)
	_head.add_child(head_spr)
	_ear_f = _part("ear_f", rim)
	_ear_f.position = Vector2(4, -13)
	_ear_f.z_index = 1
	_head.add_child(_ear_f)
	_face = Node2D.new()
	_head.add_child(_face)
	_face.draw.connect(_draw_face)

	_light = PointLight2D.new()
	_light.texture = load("res://assets/art/fx/glow.png")
	_light.texture_scale = 2.4
	_light.color = Color(1.0, 0.8, 0.5)
	_light.energy = 0.4
	_lantern.add_child(_light)

	_bubble = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 0.97, 0.92, 0.94)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	_bubble.add_theme_stylebox_override("panel", sb)
	_bubble_label = Label.new()
	_bubble_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble_label.custom_minimum_size = Vector2(250, 0)
	_bubble_label.add_theme_font_override("font", UiTheme.sans(700))
	_bubble_label.add_theme_font_size_override("font_size", 17)
	_bubble_label.add_theme_color_override("font_color", Color("#3b2a33"))
	_bubble.add_child(_bubble_label)
	_bubble.modulate.a = 0.0
	_bubble.z_index = 60
	add_child(_bubble)


# ------------------------------------------------------------------ stato ---

func _part(n: String, mat: Material) -> Node2D:
	var pivot := Node2D.new()
	var spr := Sprite2D.new()
	spr.texture = load(ART + n + ".png")
	spr.centered = false
	spr.offset = PART_OFFSETS[n]
	spr.scale = Vector2.ONE * 0.5
	spr.material = mat
	pivot.add_child(spr)
	return pivot


func _draw_face() -> void:
	var c := Vector2(13, -4)
	var closed := _blink > 0.0 or anim in ["sleep", "wag", "glow"] or (_sit > 0.8 and anim == "sit" and fmod(_time, 7.0) < 2.5)
	if closed:
		_face.draw_arc(c + Vector2(0, 0.4), 2.6, 0.25, PI - 0.25, 8, Color(0.18, 0.1, 0.1), 1.1)
		return
	var look := Vector2(0.5, 0.0)
	if anim == "sniff":
		look = Vector2(0.6, 0.8)
	elif anim == "alert":
		look = Vector2(1.0, -0.6)
	var p := c + look * 0.8
	_face.draw_set_transform(p, 0.0, Vector2(1.0, 1.18))
	_face.draw_circle(Vector2.ZERO, 2.5, Color(0.13, 0.09, 0.1))
	_face.draw_circle(Vector2(0.5, -1.1), 0.85, Color(1, 1, 1, 0.95))
	_face.draw_set_transform(Vector2.ZERO)


func join() -> void:
	state = State.FOLLOW
	anim = "none"


func is_friend() -> bool:
	return state != State.WILD


func lantern_position() -> Vector2:
	return _lantern.global_position


func is_moving() -> bool:
	return _target_x != INF or not _hop.is_empty()


func scripted_move(x: float, speed := 160.0, instant := false) -> void:
	state = State.SCRIPT
	if instant:
		global_position = Vector2(x, _ground_or(x, global_position.y))
		_target_x = INF
		return
	_target_x = x
	_script_speed = speed


func release() -> void:
	if state == State.SCRIPT:
		state = State.FOLLOW if GameState.flag("lumo_amico") else State.WILD


func play_anim(a: String) -> void:
	anim = a
	if a == "none" and state == State.SCRIPT and _target_x == INF:
		release()
	if a == "glow":
		_glow = 1.0


## Va in un posto speciale lungo un percorso di balzi, fa la sua azione e torna.
func go_to(spot: Node2D) -> void:
	_spot = spot
	_path = spot.path_points()
	_return_path = _path.duplicate()
	_return_path.reverse()
	_return_path.pop_front()
	state = State.GO
	anim = "none"
	AudioDirector.sfx("yip", global_position, {"volume": -8.0})


func pet() -> void:
	anim = "wag"
	EmoteBubble.pop(self, "♥")
	FxPool.burst("sparkle", global_position + Vector2(0, -40), {"amount": 6, "color": Color(1, 0.7, 0.7)})
	if _pet_cd <= 0.0:
		_pet_cd = 20.0
		GameState.add_affinity(1.0)
		if randf() < 0.6:
			bark("carezza", true)
		else:
			Narrator.event("carezza")
	get_tree().create_timer(1.6).timeout.connect(_end_wag)


func _end_wag() -> void:
	if anim == "wag":
		anim = "none"


# ------------------------------------------------------------- movimento ---

func _physics_process(delta: float) -> void:
	_time += delta
	_pet_cd = maxf(_pet_cd - delta, 0.0)
	_bark_cd = maxf(_bark_cd - delta, 0.0)
	if not _hop.is_empty():
		_update_hop(delta)
		return
	match state:
		State.WILD:
			facing = signf(player.global_position.x - global_position.x) if absf(player.global_position.x - global_position.x) > 10.0 else facing
			anim = "sit" if anim == "none" else anim
		State.FOLLOW:
			_follow(delta)
		State.SCRIPT:
			if _target_x != INF:
				if _walk_towards(_target_x, _script_speed, delta):
					_target_x = INF
		State.GO:
			_go(delta)
		State.HIDDEN:
			pass


func _follow(delta: float) -> void:
	var target := player.global_position.x - float(player.facing) * 72.0
	var dist_to_player := global_position.distance_to(player.global_position)
	# Troppo lontano o separati da un dislivello impossibile: ricompare vicino a Tilde.
	if dist_to_player > 950.0:
		_lost_timer += delta
	else:
		_lost_timer = maxf(_lost_timer - delta, 0.0)
	if _lost_timer > 2.0 and player.is_on_floor():
		_teleport_near_player()
		return
	var idle := player.idle_time > 1.2 and absf(target - global_position.x) < 40.0
	if idle:
		_vel = move_toward(_vel, 0.0, 900.0 * delta)
		if anim == "none":
			anim = "sit"
		_maybe_idle_bark(delta)
		return
	if anim == "sit" or anim == "sleep":
		anim = "none"
	_walk_towards(target, MAX_SPEED, delta)
	if player.water_count > 0 and player.surface != "ice":
		_water_timer += delta
		if _water_timer > 1.0:
			_water_timer = -30.0
			bark("acqua")
	elif _water_timer > 0.0:
		_water_timer = 0.0
	else:
		_water_timer = minf(_water_timer + delta, 0.0)


## Cammina verso x; se davanti c'è un gradino o un vuoto prova a balzare. True all'arrivo.
func _walk_towards(x: float, max_speed: float, delta: float) -> bool:
	var dx := x - global_position.x
	if absf(dx) < 6.0:
		_vel = move_toward(_vel, 0.0, 1200.0 * delta)
		return true
	facing = signf(dx)
	_vel = move_toward(_vel, clampf(dx * 4.0, -max_speed, max_speed), 1400.0 * delta)
	var nx := global_position.x + _vel * delta
	var gy := _ground_y(nx, global_position.y)
	if is_nan(gy) or absf(gy - global_position.y) > 30.0:
		# Cerca un punto d'appoggio verso la meta e balza.
		var land_x := x if absf(dx) < 360.0 else global_position.x + signf(dx) * 300.0
		var ref_y := player.global_position.y if state == State.FOLLOW else global_position.y
		var land_y := _ground_y(land_x, ref_y)
		if is_nan(land_y):
			land_y = _ground_y(land_x, global_position.y)
		if not is_nan(land_y) and absf(land_y - global_position.y) < 300.0:
			_start_hop(Vector2(land_x, land_y))
		else:
			_vel = 0.0
		return false
	global_position = Vector2(nx, lerpf(global_position.y, gy, 0.6))
	return false


func _go(_delta: float) -> void:
	if _performing:
		return
	if not _path.is_empty():
		var p: Vector2 = _path.pop_front()
		_start_hop(p, 0.5)
		return
	if _spot:
		var spot := _spot
		_spot = null
		_performing = true
		anim = "glow"
		await spot.perform(self)
		anim = "none"
		_performing = false
		_path = _return_path
		_return_path = []
		if _path.is_empty():
			state = State.FOLLOW
		return
	state = State.FOLLOW


func _start_hop(to: Vector2, extra := 0.0) -> void:
	var from := global_position
	var rise := maxf(0.0, from.y - to.y)
	_hop = {"from": from, "to": to, "t": 0.0, "dur": 0.32 + from.distance_to(to) / 900.0 + extra * 0.2,
		"h": 34.0 + rise * 0.9}
	facing = signf(to.x - from.x) if absf(to.x - from.x) > 2.0 else facing


func _update_hop(delta: float) -> void:
	_hop.t += delta / float(_hop.dur)
	var t := minf(float(_hop.t), 1.0)
	var pos: Vector2 = (_hop.from as Vector2).lerp(_hop.to, t)
	pos.y -= float(_hop.h) * 4.0 * t * (1.0 - t)
	global_position = pos
	if t >= 1.0:
		_hop = {}
		_vel = 0.0
		FxPool.burst("dust", global_position, {"amount": 3})


func _teleport_near_player() -> void:
	_lost_timer = 0.0
	var x := player.global_position.x - float(player.facing) * 70.0
	var y := _ground_y(x, player.global_position.y)
	if is_nan(y):
		x = player.global_position.x
		y = player.global_position.y
	FxPool.burst("sparkle", global_position + Vector2(0, -30), {"amount": 8})
	global_position = Vector2(x, y)
	FxPool.burst("sparkle", global_position + Vector2(0, -30), {"amount": 10})


func _ground_y(x: float, ref_y: float) -> float:
	var from := Vector2(x, ref_y - 150.0)
	var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 650), 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return NAN
	var y := float(hit.position.y)
	# Il fondo di un lago profondo non è un appoggio: Lumo non nuota.
	for w in get_tree().get_nodes_in_group("water"):
		var wz := w as WaterZone
		if wz.deep and not wz._frozen and x > wz.span.x and x < wz.span.y and y > wz.surface_y + 20.0:
			return NAN
	return y


func _ground_or(x: float, fallback: float) -> float:
	var y := _ground_y(x, fallback)
	return fallback if is_nan(y) else y


# ------------------------------------------------------------- battute ---

func bark(key: String, force := false) -> void:
	if state == State.WILD or (not force and _bark_cd > 0.0) or Cinema.playing:
		return
	var variants: Array = _barks.barks.get(key, [])
	var valid := []
	for v in variants:
		if v is Dictionary and not Conditions.check(v.get("when", {})):
			continue
		valid.append(v)
	if valid.is_empty():
		return
	var v: Variant = valid[randi() % valid.size()]
	say(str(v.text) if v is Dictionary else str(v))
	_bark_cd = float(_barks.cooldown)


func say(text: String) -> void:
	_bubble_label.text = Narrator.format(text)
	_bubble.reset_size()
	_bubble_t = 2.2 + text.length() * 0.045
	AudioDirector.sfx("voice_lumo", Vector2.ZERO, {"volume": -12.0, "pitch": randf_range(0.95, 1.15)})


func _maybe_idle_bark(delta: float) -> void:
	_idle_bark += delta
	if player.idle_time > 14.0 and _idle_bark > 30.0:
		_idle_bark = 0.0
		bark("inattivo")


func _on_weather(kind: String) -> void:
	if kind in ["rain", "snow", "wind", "fog"]:
		var key: String = {"rain": "pioggia", "snow": "neve", "wind": "vento", "fog": "nebbia"}[kind]
		get_tree().create_timer(6.0).timeout.connect(bark.bind(key))


func _on_phase(p: String) -> void:
	if p == "notte":
		bark("notte")


func _on_event(event_name: String, data: Dictionary) -> void:
	match event_name:
		"checkpoint": bark("checkpoint")
		"nota": bark("nota", true)
		"respawn": bark("caduta", true)
		"nebbiolina_amica": bark("nebbiolina", true)
		"canzone":
			bark("canzone", true)
			GameState.remember("canzone")
		"brazier_lit": bark("bracieri", true)
		"coniglio": bark("coniglio", true)
		"narratore_assecondato":
			if data.get("id", "") == "nome_volpe":
				bark("nome_sbagliato", true)
		"pagina_1": GameState.remember("pagina_1")


# ------------------------------------------------------------ animazione ---

func _process(delta: float) -> void:
	delta = minf(delta, 1.0 / 30.0)
	var moving := absf(_vel) > 20.0 or not _hop.is_empty()
	var night := float(TimeOfDay.sample().lights)
	_glow = move_toward(_glow, 0.0, delta * 0.5)
	var faded := 0.4 if world and world.in_faded_zone(global_position.x) else 0.0
	_light.energy = clampf(0.25 + night * 0.85 + faded + _glow * 1.2, 0.0, 2.2)
	_lantern.set("brightness", clampf(0.5 + night * 0.5 + _glow, 0.0, 1.5))
	visible = state != State.HIDDEN

	var sit_target := 1.0 if anim in ["sit", "sleep"] else 0.0
	_sit = move_toward(_sit, sit_target, delta * 3.0)
	var body_y := -30.0
	var body_rot := 0.0
	var head_rot := sin(_time * 0.8) * 0.05
	var head_pos := Vector2(30, -46)
	var tail_rot := sin(_time * 1.6) * 0.12
	var legs := [0.0, 0.0, 0.0, 0.0]
	if not _hop.is_empty():
		var vy := float(_hop.t) - 0.5
		legs = [-0.9, -0.7, 0.9, 0.7]
		body_rot = vy * 0.6
		tail_rot = 0.35
	elif moving:
		_phase += delta * absf(_vel) / 22.0
		var s := sin(_phase)
		legs = [s * 0.75, sin(_phase + 0.5) * 0.75, -s * 0.75, -sin(_phase + 0.5) * 0.75]
		body_y -= absf(cos(_phase)) * 3.0
		head_rot = -0.05 + cos(_phase) * 0.05
		tail_rot = 0.2 + sin(_phase * 0.5) * 0.15
	match anim:
		"alert":
			head_rot = -0.3
			tail_rot = 0.45
			body_y -= 3.0
		"sniff":
			head_rot = 0.35 + sin(_time * 18.0) * 0.08
			head_pos += Vector2(4, 8)
		"sneeze":
			var k := fmod(_time, 1.6)
			head_rot = -0.3 if k < 0.5 else (0.4 if k < 0.7 else 0.0)
		"wag":
			tail_rot = 0.35 + sin(_time * 14.0) * 0.45
			head_rot = -0.12
		"hide":
			body_y += 9.0
			head_rot = 0.3
			head_pos += Vector2(-2, 10)
			tail_rot = -0.25
		"glow":
			tail_rot = 0.7 + sin(_time * 3.0) * 0.1
			head_rot = -0.25
	if _sit > 0.0:
		var e := _sit * _sit * (3.0 - 2.0 * _sit)
		body_rot = lerpf(body_rot, -0.42, e)
		body_y = lerpf(body_y, -26.0, e)
		head_pos = head_pos.lerp(Vector2(24, -56), e)
		legs = [lerpf(legs[0], 0.15, e), lerpf(legs[1], 0.15, e), lerpf(legs[2], -1.35, e), lerpf(legs[3], -1.35, e)]
		tail_rot = lerpf(tail_rot, -0.55 + sin(_time * 1.2) * 0.08, e)
		if anim == "sleep":
			head_pos = head_pos.lerp(Vector2(26, -30), e)
			head_rot = 0.5
			body_rot = lerpf(body_rot, 0.0, e)
			body_y = lerpf(body_y, -18.0, e)
	var k2 := 1.0 - exp(-14.0 * delta)
	_body.position.y = lerpf(_body.position.y, body_y, k2)
	_body.rotation = lerp_angle(_body.rotation, body_rot, k2)
	_head.position = _head.position.lerp(head_pos + Vector2(0, body_y + 30.0), k2)
	_head.rotation = lerp_angle(_head.rotation, head_rot, k2)
	_tail.rotation = lerp_angle(_tail.rotation, tail_rot, k2)
	_tail.position = Vector2(-26, -36 + (body_y + 30.0))
	for i in 4:
		_legs[i].rotation = lerp_angle(_legs[i].rotation, legs[i], 1.0 - exp(-20.0 * delta))
	_rig.scale.x = move_toward(_rig.scale.x, facing, delta * 8.0)
	# Respiro, ciglia, orecchie e coda a catena.
	var breathe := sin(_time * (2.4 if not moving else 5.0)) * 0.025
	_body.scale = Vector2(1.0 - breathe * 0.4, 1.0 + breathe)
	_blink_t -= delta
	if _blink_t <= 0.0:
		_blink = 1.0
		_blink_t = randf_range(2.0, 5.0) if randf() > 0.2 else 0.25
	_blink = maxf(_blink - delta / 0.13, 0.0)
	_ear_t -= delta
	if _ear_t <= 0.0:
		_ear_t = randf_range(2.0, 5.5)
		_ear_kick = 1.0
		_which_ear = randi() % 2
	_ear_kick = maxf(_ear_kick - delta * 3.5, 0.0)
	var flick := -sin(_ear_kick * PI * 3.0) * 0.4 * _ear_kick
	var ears_back := 0.0
	if moving:
		ears_back = 0.25
	if anim == "alert":
		ears_back = -0.2
	elif anim == "hide":
		ears_back = 0.6
	elif anim == "sleep":
		ears_back = 0.5
	var ek := 1.0 - exp(-18.0 * delta)
	_ear_f.rotation = lerp_angle(_ear_f.rotation, ears_back + (flick if _which_ear == 0 else 0.0), ek)
	_ear_b.rotation = lerp_angle(_ear_b.rotation, ears_back * 0.8 + (flick if _which_ear == 1 else 0.0), ek)
	var wag_amp := 0.45 if anim == "wag" else (0.16 if moving else 0.1)
	var wag_speed := 14.0 if anim == "wag" else (7.0 if moving else 2.2)
	for i in _tail_segs.size():
		if i == 0:
			continue
		var target := sin(_time * wag_speed - float(i) * 0.9) * wag_amp * (0.6 + 0.3 * i)
		_tail_segs[i].rotation = lerp_angle(_tail_segs[i].rotation, target, 1.0 - exp(-12.0 * delta))
	_face.queue_redraw()

	_bubble_t -= delta
	_bubble.modulate.a = clampf(_bubble_t * 3.0, 0.0, 1.0)
	_bubble.position = Vector2(-_bubble.size.x * 0.5, -86.0 - _bubble.size.y)
