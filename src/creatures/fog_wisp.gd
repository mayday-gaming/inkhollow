class_name FogWisp
extends Node2D
## Nebbiolina: creatura timida che esiste solo nella nebbia.
## Se le corri incontro scappa e svanisce; se ti avvicini piano o resti fermo,
## si fa coraggio, ti gira intorno e ti accompagna finché c'è nebbia.

enum Mood { SHY, CURIOUS, FRIEND, SCARED }

var home := Vector2.ZERO
var player: Player
var mood := Mood.SHY

var _vis := 0.0
var _time := randf() * 20.0
var _scared_timer := 0.0
var _trust := 0.0
var _vel := Vector2.ZERO
var _glow: Sprite2D
var _greeted := false


func setup(p_home: Vector2, p_player: Player) -> void:
	home = p_home
	player = p_player
	position = home
	z_index = 9
	_glow = Sprite2D.new()
	_glow.texture = load("res://assets/art/fx/glow.png")
	_glow.scale = Vector2.ONE * 0.45
	_glow.modulate = Color(0.85, 0.95, 1.0, 0.7)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	add_child(_glow)
	modulate.a = 0.0


func _process(delta: float) -> void:
	_time += delta
	var fog := Weather.fog_density()
	var present := fog > 0.35 and mood != Mood.SCARED
	_vis = move_toward(_vis, 1.0 if present else 0.0, delta * (0.6 if present else 1.5))
	modulate.a = _vis
	visible = _vis > 0.01

	var to_player := player.global_position + Vector2(0, -70) - global_position
	var dist := to_player.length()
	var fast := absf(player.velocity.x) > 260.0
	_scared_timer = maxf(_scared_timer - delta, 0.0)

	match mood:
		Mood.SHY, Mood.CURIOUS:
			if dist < 260.0 and fast and _vis > 0.2:
				mood = Mood.SCARED
				_scared_timer = 9.0
				_trust = 0.0
			elif dist < 220.0 and _vis > 0.5:
				mood = Mood.CURIOUS
				_trust += delta * (1.4 if absf(player.velocity.x) < 20.0 else 0.6)
				if _trust > 3.0:
					mood = Mood.FRIEND
			else:
				mood = Mood.SHY
				_trust = maxf(_trust - delta, 0.0)
		Mood.FRIEND:
			if not _greeted:
				_greeted = true
				Events.emit_event("nebbiolina_amica")
				AudioDirector.note(["mi6", "sol6", "do6"][randi() % 3], -10.0)
				FxPool.burst("sparkle", global_position, {"amount": 6, "color": Color(0.8, 0.95, 1.0)})
			if fog < 0.3:
				mood = Mood.SHY
		Mood.SCARED:
			if _scared_timer <= 0.0:
				mood = Mood.SHY
				global_position = home

	var target := home + Vector2(sin(_time * 0.4) * 40.0, sin(_time * 0.7) * 16.0)
	match mood:
		Mood.CURIOUS:
			target = global_position.lerp(player.global_position + Vector2(0, -90), 0.35)
		Mood.FRIEND:
			target = player.global_position + Vector2(cos(_time * 1.3) * 56.0, -96.0 + sin(_time * 2.1) * 14.0)
		Mood.SCARED:
			target = global_position + Vector2(-signf(to_player.x) * 300.0, -200.0)
	_vel = _vel.lerp((target - global_position) * (2.2 if mood == Mood.SCARED else 1.4), 1.0 - exp(-3.0 * delta))
	global_position += _vel * delta
	scale = Vector2(1.0 + sin(_time * 3.0) * 0.06, 1.0 - sin(_time * 3.0) * 0.06)
	queue_redraw()


func _draw() -> void:
	var body := Color(0.94, 0.97, 1.0, 0.9)
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		var r := 11.0 + sin(a * 3.0 + _time * 2.0) * 1.2
		pts.append(Vector2(cos(a) * r, sin(a) * r * 0.9 + (4.0 if sin(a) > 0.0 else 0.0) * sin(a)))
	draw_colored_polygon(pts, body)
	# Codina sfumata che ondeggia.
	for i in 4:
		var t := float(i + 1) / 4.0
		draw_circle(Vector2(-_vel.x * 0.02 * t - sin(_time * 3.0 + t * 2.0) * 4.0 * t, 10.0 + t * 9.0), 7.0 * (1.0 - t * 0.7), Color(0.94, 0.97, 1.0, 0.6 * (1.0 - t)))
	var eye := Color(0.25, 0.3, 0.45)
	var open := 0.35 if mood == Mood.SHY else 1.0
	var look := to_local(player.global_position).normalized() * 2.0
	for x in [-4.0, 4.0]:
		draw_set_transform(Vector2(x, -1) + look, 0.0, Vector2(1.0, open))
		draw_circle(Vector2.ZERO, 1.8, eye)
	draw_set_transform(Vector2.ZERO)
