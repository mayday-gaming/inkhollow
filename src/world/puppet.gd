class_name Puppet
extends Node2D
## Marionetta a parti costruita da data/rigs/<id>.json (scritto da tools/gen_puppets.py).
## Anima da sola: respiro, peso che oscilla, battito di ciglia, sguardo verso Tilde,
## orecchie che fremono, coda, cappello a molla, bocca che parla con la voce del
## dialogo, un vezzo personale quando è tranquilla e un saluto quando arrivi.

var id := ""
var rig: Dictionary
var anim: Dictionary
var look_target: Node2D            # chi guardare (di solito Tilde)
var facing := 1.0
var height := 100.0                # altezza approssimativa (per fumetti e suggerimenti)

var _pivots: Dictionary = {}       # nome parte -> Node2D perno
var _sprites: Dictionary = {}      # nome parte -> Sprite2D
var _rest: Dictionary = {}         # nome parte -> posizione a riposo del perno
var _face: Node2D
var _t := randf() * 10.0
var _blink_t := 2.0
var _blink := 0.0
var _ear_kick: Dictionary = {}
var _ear_t := 3.0
var _hat_rot := 0.0
var _hat_vel := 0.0
var _prev_head_rot := 0.0
var _quirk_t := 4.0
var _quirk := 0.0                  # 0..1 quanto è dentro il suo vezzo
var _quirk_on := false
var _greet := 0.0                  # 0..1 tempo restante del saluto
var _greet_kind := ""
var _greeted := false
var _hop := 0.0
var _mouth := 0.0
var _gaze := Vector2.ZERO
var _speaking := false


func load_rig(p_id: String) -> bool:
	id = p_id
	var path := "res://data/rigs/%s.json" % id
	if not FileAccess.file_exists(path):
		return false
	rig = Data.load_json(path)
	anim = rig.get("anim", {})
	var s := float(rig.get("scale", 0.5))
	for p in rig.parts:
		var pivot := Node2D.new()
		pivot.name = str(p.name)
		pivot.position = Vector2(p.at[0], p.at[1])
		var spr := Sprite2D.new()
		spr.texture = load(str(p.texture))
		spr.centered = false
		spr.offset = Vector2(p.offset[0], p.offset[1])
		spr.scale = Vector2.ONE * s
		spr.z_index = int(p.z)
		pivot.add_child(spr)
		_pivots[str(p.name)] = pivot
		_sprites[str(p.name)] = spr
		_rest[str(p.name)] = pivot.position
	for p in rig.parts:
		var parent: Node = self if p.parent == null else _pivots[str(p.parent)]
		parent.add_child(_pivots[str(p.name)])
	# Occhi e bocca: disegnati dal codice, sopra la testa.
	var head: Node2D = _pivots.get(str(rig.eyes.part))
	if head:
		_face = Node2D.new()
		_face.z_index = int(_part_z(str(rig.eyes.part)))
		head.add_child(_face)
		_face.draw.connect(_draw_face)
		height = -_world_y(str(rig.eyes.part)) + 30.0
	return true


func _part_z(n: String) -> int:
	for p in rig.parts:
		if p.name == n:
			return int(p.z)
	return 0


func _world_y(n: String) -> float:
	var y := 0.0
	var node: Node = _pivots.get(n)
	while node and node != self:
		y += (node as Node2D).position.y
		node = node.get_parent()
	return y


func has_part(n: String) -> bool:
	return _pivots.has(n)


## Animazioni chiamate dalle cutscene o dal mondo.
func play(kind: String) -> void:
	match kind:
		"hop", "happy", "joy":
			_greet_kind = "hop"
		"wave", "greet", "hello":
			_greet_kind = str(anim.get("greet", "wave"))
		"bow", "shush", "knit", "read", "knead", "preen", "fidget":
			_greet_kind = kind
		_:
			_greet_kind = str(anim.get("greet", "wave"))
	_greet = 1.0


func _process(delta: float) -> void:
	delta = minf(delta, 1.0 / 30.0)
	_t += delta
	var near := false
	var dx := 0.0
	if look_target and is_instance_valid(look_target):
		var d := look_target.global_position - global_position
		dx = d.x
		near = d.length() < 170.0
		if absf(d.x) < 420.0 and absf(dx) > 18.0:
			facing = signf(dx)
		_gaze = _gaze.lerp(Vector2(clampf(absf(d.x) / 200.0, 0.0, 1.0), clampf(d.y / 160.0, -1.0, 1.0)), delta * 6.0)
	scale.x = move_toward(scale.x, facing, delta * 7.0)
	# Saluto la prima volta che Tilde si avvicina.
	if near and not _greeted:
		_greeted = true
		play("greet")
	elif not near and look_target and is_instance_valid(look_target) and absf(dx) > 420.0:
		_greeted = false
	_greet = maxf(_greet - delta / 1.6, 0.0)
	# Vezzo: quando nessuno è vicino, ogni tanto fa le sue cose.
	_quirk_t -= delta
	if _quirk_t <= 0.0:
		_quirk_on = not _quirk_on and not near
		_quirk_t = randf_range(3.0, 6.0) if _quirk_on else randf_range(3.0, 7.0)
	_quirk = move_toward(_quirk, 1.0 if _quirk_on and not near and not _speaking else 0.0, delta * 2.5)
	_speaking = Dialogue.is_speaking(id)
	_mouth = move_toward(_mouth, 0.0, delta * 9.0)
	if _speaking and Dialogue.blip_msec > Time.get_ticks_msec() - 70:
		_mouth = 1.0
	_update_blink(delta)
	_update_ears(delta)
	_pose(delta)
	if _face:
		_face.queue_redraw()


func _update_blink(delta: float) -> void:
	_blink_t -= delta
	if _blink_t <= 0.0:
		_blink = 1.0
		var r: Array = anim.get("blink", [2.0, 5.0])
		_blink_t = randf_range(float(r[0]), float(r[1]))
		if randf() < 0.15:
			_blink_t = 0.25    # doppio battito
	_blink = maxf(_blink - delta / 0.14, 0.0)


func _update_ears(delta: float) -> void:
	if not anim.get("ears", false):
		return
	_ear_t -= delta
	if _ear_t <= 0.0:
		_ear_t = randf_range(2.5, 6.0)
		_ear_kick["ear_f" if randf() < 0.6 else "ear_b"] = 1.0
	for k in _ear_kick.keys():
		_ear_kick[k] = maxf(float(_ear_kick[k]) - delta * 3.5, 0.0)


func _rot(n: String, target: float, delta: float, speed := 12.0) -> void:
	var p: Node2D = _pivots.get(n)
	if p:
		p.rotation = lerp_angle(p.rotation, target, 1.0 - exp(-speed * delta))


func _pose(delta: float) -> void:
	var breath := float(anim.get("breath", 0.025))
	var sway := float(anim.get("sway", 0.02))
	var b := sin(_t * 2.1)
	var body: Sprite2D = _sprites.get("body")
	if body:
		body.scale = Vector2(1.0 - b * breath * 0.4, 1.0 + b * breath) * float(rig.get("scale", 0.5))
	var g := _greet
	var gk := _greet_kind
	var q := _quirk
	var quirk := str(anim.get("quirk", ""))
	# Corpo: peso che oscilla, piccolo salto nei saluti.
	var body_rot := sin(_t * 0.9) * sway
	var hop := 0.0
	if gk == "hop" and g > 0.0:
		hop = absf(sin((1.0 - g) * TAU * 1.5)) * 10.0 * g
	if quirk == "knead":
		hop += absf(sin(_t * 6.0)) * 1.5 * q
	if gk == "bow" and g > 0.0:
		body_rot += sin(g * PI) * 0.25
	var root: Node2D = _pivots.get("legs", _pivots.get("body"))
	if root:
		root.position = _rest[root.name] + Vector2(0, -hop)
	_rot("body", body_rot, delta, 8.0)
	# Testa: inclinazione, sguardo verso Tilde, cenni mentre parla.
	var head_rot := sin(_t * 0.7 + 1.0) * float(anim.get("head_tilt", 0.05)) - _gaze.y * 0.06
	if _speaking:
		head_rot += sin(_t * 9.0) * 0.035 * float(anim.get("talk_bob", 2.0)) * 0.5
	match quirk:
		"read":
			head_rot += 0.16 * q
		"knit":
			head_rot += 0.10 * q
		"preen":
			head_rot += 1.1 * q
		"fidget":
			head_rot += 0.25 * q
	if gk == "shush" and g > 0.0:
		head_rot -= 0.08 * g
	_rot("head", head_rot, delta, 10.0)
	# Braccia.
	var arm_f := sin(_t * 1.3) * 0.04
	var arm_b := sin(_t * 1.3 + 1.0) * 0.04
	match quirk:
		"knit":
			arm_f += sin(_t * 7.0) * 0.16 * q
			arm_b += sin(_t * 7.0 + PI) * 0.16 * q
		"read":
			arm_f += -0.35 * q
		"knead":
			arm_f += (sin(_t * 6.0) * 0.35 - 0.3) * q
			arm_b += (sin(_t * 6.0) * 0.35 - 0.3) * q
		"fidget":
			arm_f += 0.9 * q + sin(_t * 10.0) * 0.1 * q
	if g > 0.0:
		var e := smoothstep(0.0, 0.2, g)
		match gk:
			"wave":
				arm_f = lerpf(arm_f, -2.5 + sin(_t * 12.0) * 0.35, e)
			"shush":
				arm_f = lerpf(arm_f, -1.9, e)
			"hop":
				arm_f = lerpf(arm_f, -1.2, e)
				arm_b = lerpf(arm_b, 1.2, e)
	_rot("arm_f", arm_f, delta, 14.0)
	_rot("arm_b", arm_b, delta, 14.0)
	# Coda, collo, ala, aculei.
	if anim.has("tail"):
		_rot("tail", sin(_t * 1.4) * float(anim.tail) + (sin(_t * 9.0) * 0.12 * g), delta, 8.0)
	if anim.has("neck"):
		var neck := sin(_t * 0.8) * float(anim.neck)
		if quirk == "preen":
			neck += 0.55 * q
		if gk == "bow" and g > 0.0:
			neck += sin(g * PI) * 0.7
		_rot("neck", neck, delta, 6.0)
	if anim.has("wing"):
		var w := sin(_t * 1.2) * float(anim.wing) * 0.3
		if gk == "hop" and g > 0.0:
			w -= sin(_t * 14.0) * 0.4 * g
		_rot("wing", w, delta, 10.0)
	if anim.get("bristle", false) and _sprites.has("spines"):
		var k := 1.0 + (0.08 * g if g > 0.0 else 0.0) + sin(_t * 2.1) * 0.015
		(_sprites.spines as Sprite2D).scale = Vector2.ONE * float(rig.get("scale", 0.5)) * k
	# Orecchie: tremano a caso e si drizzano quando arrivi.
	for e in ["ear_f", "ear_b"]:
		if _pivots.has(e):
			var kick := float(_ear_kick.get(e, 0.0))
			_rot(e, -sin(kick * PI * 3.0) * 0.35 * kick - 0.12 * g + sin(_t * 1.1 + (0.0 if e == "ear_f" else 1.0)) * 0.03, delta, 20.0)
	# Cappello a molla: segue la testa con un po' di ritardo.
	if _pivots.has("hat") and _pivots.has("head"):
		var hr := (_pivots.head as Node2D).rotation
		var hv := (hr - _prev_head_rot) / maxf(delta, 0.001)
		_prev_head_rot = hr
		var stiff := 60.0
		var damp := 6.0
		_hat_vel += (-_hat_rot * stiff - _hat_vel * damp - hv * float(anim.get("hat_spring", 0.5)) * 3.0) * delta
		_hat_rot = clampf(_hat_rot + _hat_vel * delta, -0.5, 0.5)
		(_pivots.hat as Node2D).rotation = _hat_rot + hop * 0.01
	# Il libro di Madama ogni tanto gira pagina.
	if _sprites.has("book") and quirk == "read":
		var flip := fmod(_t, 3.2)
		(_sprites.book as Sprite2D).scale.x = float(rig.get("scale", 0.5)) * (1.0 if flip > 0.25 * q else cos(flip / 0.25 * PI))


func _draw_face() -> void:
	var eyes: Dictionary = rig.eyes
	var lid := Color8(int(eyes.lid[0]), int(eyes.lid[1]), int(eyes.lid[2]))
	var look := Vector2(_gaze.x * 0.7, clampf(_gaze.y, -1.0, 1.0) * 0.6)
	if str(anim.get("quirk", "")) in ["read", "knit", "fidget"]:
		look = look.lerp(Vector2(0.4, 1.0), _quirk)
	var closed := _blink > 0.0 or (_greet_kind == "hop" and _greet > 0.3)
	for e in eyes.list:
		var c := Vector2(float(e[0]), float(e[1]))
		var r := float(e[2])
		if closed:
			_face.draw_arc(c + Vector2(0, -r * 0.1), r * 1.05, 0.2, PI - 0.2, 8, Color(0.16, 0.1, 0.12), maxf(r * 0.5, 0.9))
			continue
		var p := c + look * r * 0.35
		_face.draw_set_transform(p, 0.0, Vector2(1.0, 1.15))
		_face.draw_circle(Vector2.ZERO, r, Color(0.13, 0.09, 0.11))
		_face.draw_circle(Vector2(r * 0.18, -r * 0.48), r * 0.32, Color(1, 1, 1, 0.92))
		_face.draw_circle(Vector2(-r * 0.3, r * 0.35), r * 0.14, Color(1, 1, 1, 0.5))
		_face.draw_set_transform(Vector2.ZERO)
		# palpebra superiore: un velo del colore del pelo, più basso quando legge
		if _quirk > 0.2 and str(anim.get("quirk", "")) == "read":
			_face.draw_rect(Rect2(c.x - r * 1.2, c.y - r * 1.4, r * 2.4, r * 1.0 * _quirk), lid)
	var m: Dictionary = rig.mouth
	if float(m.get("w", 0.0)) <= 0.0:
		return
	var at := Vector2(float(m.at[0]), float(m.at[1]))
	var w := float(m.w)
	var mc := Color8(int(m.color[0]), int(m.color[1]), int(m.color[2]))
	if _mouth > 0.05:
		_face.draw_set_transform(at, 0.0, Vector2(1.0, 0.35 + _mouth * 0.65))
		_face.draw_circle(Vector2.ZERO, w * 0.45, mc)
		_face.draw_set_transform(Vector2.ZERO)
	else:
		var smile := 0.35 if _greet > 0.0 else 0.0
		_face.draw_arc(at + Vector2(0, -w * 0.3), w * 0.5, 0.35 - smile, PI - 0.35 + smile, 8, mc, 0.9)
