class_name SurpriseEvents
extends Node
## Le dieci sorprese della prima versione del Direttore. Ogni evento è breve, non
## blocca il gioco (tranne i due "cinematografici", che durano pochi secondi) e
## lascia una frase del narratore o una battuta di Lumo.

var world: World

const LETTERS := [
	"«Cara nonna, il lupo dice che da martedì è vegetariano. Non ci credo, ma porto lo stesso la torta. Tua, C.»",
	"«Gentile Regina, lo specchio è rotto e continua a dire che è bellissimo il tempo. Distinti saluti, il Vetraio.»",
	"«Cari fratelli, le briciole non hanno funzionato. Provate coi sassolini. Firmato: H. e G.»",
	"«Al gatto con gli stivali: gli stivali sono pronti, ma manca il gatto. Il Calzolaio.»",
]


func play(id: String) -> void:
	if has_method("_ev_" + id):
		await call("_ev_" + id)


func _ev_pioggia_petali() -> void:
	var p := _emitter("res://assets/art/fx/leaf.png", 70, 6.0, Color(1.0, 0.78, 0.82))
	p.direction = Vector2(-1, 0.3)
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 140.0
	p.gravity = Vector2(-10, 35)
	p.angular_velocity_min = -160.0
	p.angular_velocity_max = 160.0
	p.position = Vector2(700, -420)
	p.emission_rect_extents = Vector2(300, 40)
	AudioDirector.panorama = true
	Narrator.event("petali", true)
	await get_tree().create_timer(8.0).timeout
	p.emitting = false
	AudioDirector.panorama = false
	await get_tree().create_timer(6.0).timeout
	p.queue_free()


func _ev_farfalle_lumo() -> void:
	var moths: Array[Sprite2D] = []
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for i in 7:
		var s := Sprite2D.new()
		s.texture = load("res://assets/art/fx/glow.png")
		s.material = add
		s.scale = Vector2.ONE * 0.06
		s.modulate = Color(0.75, 0.9, 1.0, 0.0)
		s.z_index = 20
		world.level.add_child(s)
		moths.append(s)
	Narrator.event("farfalle", true)
	var t := 0.0
	while t < 12.0:
		var dt := get_process_delta_time()
		t += dt
		var c := world.lumo.lantern_position()
		for i in moths.size():
			var a := t * (1.2 + i * 0.13) + i * TAU / moths.size()
			moths[i].global_position = c + Vector2(cos(a) * (26.0 + i * 3.0), sin(a * 1.3) * 18.0 - 6.0)
			moths[i].modulate.a = minf(t, minf(1.0, 12.0 - t)) * (0.6 + 0.4 * sin(t * 9.0 + i))
		await get_tree().process_frame
	for m in moths:
		m.queue_free()


func _ev_cervo_di_nebbia() -> void:
	var layer := world.parallax.layer("forest_far")
	if layer.is_empty():
		return
	var stag := Polygon2D.new()
	stag.polygon = PackedVector2Array([Vector2(-90, 0), Vector2(-80, -110), Vector2(-60, -150), Vector2(40, -160), Vector2(70, -200),
		Vector2(60, -260), Vector2(90, -230), Vector2(100, -300), Vector2(110, -230), Vector2(140, -270), Vector2(125, -200),
		Vector2(110, -170), Vector2(130, -150), Vector2(95, -140), Vector2(80, -110), Vector2(70, 0), Vector2(55, 0), Vector2(50, -90),
		Vector2(-50, -90), Vector2(-60, 0)])
	stag.color = Color(0.95, 0.97, 1.0, 0.0)
	(layer.node as Node2D).add_child(stag)
	var spr: Sprite2D = layer.sprite
	var s: Vector2 = layer.scroll
	world.letterbox.show_bars(1.2)
	world.camera.push_override("cervo", {"zoom": 0.92, "offset": Vector2(0, -60), "speed": 0.4, "handheld": 0.5})
	Narrator.event("cervo", true)
	var t := 0.0
	var dur := 14.0
	while t < dur:
		t += get_process_delta_time()
		var cx := world.camera.global_position.x * s.x
		stag.position = Vector2(cx + lerpf(700.0, -700.0, t / dur), spr.position.y + 250.0 + sin(t * 2.4) * 3.0)
		stag.color.a = 0.45 * minf(minf(t / 2.0, 1.0), minf((dur - t) / 2.0, 1.0)) * maxf(Weather.fog_density(), 0.4)
		await get_tree().process_frame
	stag.queue_free()
	world.camera.pop_override("cervo")
	world.letterbox.hide_bars(1.2)


func _ev_lettera_al_vento() -> void:
	var letter := Area2D.new()
	letter.collision_layer = 0
	letter.collision_mask = 2
	var shape := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 30.0
	shape.shape = c
	letter.add_child(shape)
	var spr := Sprite2D.new()
	spr.texture = load(str(world.area_def.art) + "letter.png")
	spr.scale = Vector2.ONE * 0.6
	letter.add_child(spr)
	letter.z_index = 20
	world.level.add_child(letter)
	var dir := signf(Weather.wind_vector().x) if Weather.wind_vector().x != 0.0 else 1.0
	var p0 := world.player.global_position + Vector2(-dir * 700.0, -150.0)
	var caught := [false]
	letter.body_entered.connect(_on_letter.bind(caught))
	var t := 0.0
	while t < 7.0 and not caught[0]:
		t += get_process_delta_time()
		letter.global_position = p0 + Vector2(dir * t * 200.0, sin(t * 2.2) * 60.0 + t * 12.0)
		spr.rotation = sin(t * 5.0) * 0.6
		await get_tree().process_frame
	letter.queue_free()
	if caught[0]:
		AudioDirector.sfx("page_turn", Vector2.ZERO, {"volume": -4.0})
		await Narrator.say(Narrator.pick("lettera"), false)
		Narrator.say_async(LETTERS[randi() % LETTERS.size()])


func _on_letter(body: Node2D, caught: Array) -> void:
	if body is Player:
		caught[0] = true


func _ev_balena_di_nuvole() -> void:
	var whale := Node2D.new()
	whale.set_script(preload("res://src/surprises/cloud_whale.gd"))
	world.sky.add_child(whale)
	world.letterbox.show_bars(1.4)
	AudioDirector.panorama = true
	world.camera.push_override("balena", {"zoom": 0.85, "offset": Vector2(0, -140), "speed": 0.35, "handheld": 0.4})
	Narrator.event("balena", true)
	await whale.swim(18.0)
	world.camera.pop_override("balena")
	world.letterbox.hide_bars(1.4)
	AudioDirector.panorama = false


func _ev_stella_desiderio() -> void:
	world.sky.big_shooting_star()
	Narrator.event("stella", true)
	var t := 0.0
	while t < 6.0:
		t += get_process_delta_time()
		if Input.is_action_pressed("move_up"):
			FxPool.burst("sparkle", world.player.global_position + Vector2(0, -100), {"amount": 16})
			world.lumo.say("Cosa hai desiderato? No, aspetta, non dirmelo!")
			GameState.remember("desiderio")
			return
		await get_tree().process_frame


func _ev_lumo_sbadiglia() -> void:
	var lumo := world.lumo
	lumo.play_anim("sleep")
	Narrator.event("sbadiglio", true)
	for i in 4:
		EmoteBubble.pop(lumo, "z", 60.0)
		await get_tree().create_timer(2.0).timeout
		if world.player.idle_time < 0.1:
			break
	if lumo.anim == "sleep":
		lumo.play_anim("none")


func _ev_volo_di_gru() -> void:
	var flock := Node2D.new()
	world.sky.add_child(flock)
	for i in 6:
		var b := PaperBird.new()
		flock.add_child(b)
		b.glide(Vector2(1400 + i * 46, 120 + (i % 3) * 26 + i * 6), Vector2(-200 + i * 46, 60 + (i % 3) * 26), 16.0 + i * 0.3, 0.32)
	Narrator.event("gru", true)
	await get_tree().create_timer(17.5).timeout
	flock.queue_free()


func _ev_coniglio_cilindro() -> void:
	var r := Node2D.new()
	r.set_script(preload("res://src/surprises/hat_rabbit.gd"))
	var x := world.player.global_position.x + float(world.player.facing) * 200.0
	var y := world.builder.ground_y(x)
	world.level.add_child(r)
	r.global_position = Vector2(x, y)
	Narrator.event("coniglio", true)
	Events.emit_event("coniglio")
	await r.perform()


func _ev_arcobaleno_lumo() -> void:
	var lumo := world.lumo
	var dest := world.player.global_position.x + 520.0
	Narrator.event("arcobaleno_lumo", true)
	lumo.scripted_move(dest, 380.0)
	var t := 0.0
	while lumo.is_moving() and t < 4.0:
		t += get_process_delta_time()
		await get_tree().process_frame
	FxPool.burst("sparkle", lumo.global_position + Vector2(0, -30), {"amount": 14, "color": Color(0.8, 0.9, 1.0)})
	lumo.play_anim("sniff")
	await get_tree().create_timer(1.2).timeout
	lumo.play_anim("none")
	lumo.release()


func _emitter(tex: String, amount: int, lifetime: float, color: Color) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = load(tex)
	p.amount = amount
	p.lifetime = lifetime
	p.local_coords = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.color = color
	p.scale_amount_min = 0.4
	p.scale_amount_max = 0.8
	p.z_index = 30
	var follow := Node2D.new()
	follow.set_script(preload("res://src/surprises/follow_camera.gd"))
	follow.set("camera", world.camera)
	world.add_child(follow)
	follow.add_child(p)
	p.emitting = true
	p.tree_exited.connect(follow.queue_free)
	return p
