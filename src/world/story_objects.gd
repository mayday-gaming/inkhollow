class_name StoryObjects
extends RefCounted
## Costruisce dal JSON dell'area gli oggetti legati alla storia del capitolo.

static func build(world: World, level: Node2D, def: Dictionary, builder: AreaBuilder) -> void:
	var art := str(def.art)
	for l in def.get("ink_ledges", []):
		var ink := InkLedge.new()
		level.add_child(ink)
		ink.setup(world, float(l[0]), float(l[1]), float(l[2]), art)
		world.ink_ledges.append(ink)
	for b in def.get("braziers", []):
		var br := Brazier.new()
		level.add_child(br)
		var y := float(b.y) if b.has("y") else builder.ground_y(float(b.x))
		br.setup(str(b.id), Vector2(float(b.x), y), str(b.get("by", "player")), art, b)
		world.braziers.append(br)
	for f in def.get("fox_spots", []):
		var spot := FoxSpot.new()
		level.add_child(spot)
		spot.setup(world, f)
		world.fox_spots.append(spot)
	if def.has("owl"):
		var owl := OwlGuardian.new()
		level.add_child(owl)
		owl.setup(Vector2(def.owl[0], def.owl[1]))
		world.actors["owl"] = owl
	for n in def.get("npcs", []):
		var npc := Npc.new()
		level.add_child(npc)
		npc.setup(world, n, builder.ground_y(float(n.x)))
		world.npcs.append(npc)
		world.actors[str(n.id)] = npc
	for l in def.get("letters", []):
		var letter := LetterPickup.new()
		level.add_child(letter)
		letter.setup(l, art)
	for t in def.get("story_triggers", []):
		var trig := StoryTrigger.new()
		level.add_child(trig)
		trig.setup(t)


class InkLedge:
	extends StaticBody2D
	## Esiste solo vicino alla lanterna di Lumo. Dopo la pagina ritrovata diventa vera.
	var world: World
	var _spr: Sprite2D
	var _shape: CollisionShape2D
	var _mat: ShaderMaterial
	var _reveal := 0.0
	var _pulse := 0.0
	var _x0 := 0.0
	var _x1 := 0.0
	var _top := 0.0
	var _solid := false
	var _real := false

	func setup(p_world: World, cx: float, top: float, width: float, art: String) -> void:
		world = p_world
		position = Vector2(cx, top)
		_x0 = cx - width * 0.5
		_x1 = cx + width * 0.5
		_top = top
		set_meta("surface", "wood")
		_shape = CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(width - 12.0, 16.0)
		_shape.shape = r
		_shape.position = Vector2(0, 8)
		_shape.one_way_collision = true
		_shape.disabled = true
		add_child(_shape)
		_spr = Sprite2D.new()
		_spr.texture = load(art + "ledge.png")
		_spr.scale = Vector2(width / _spr.texture.get_width(), 1.0)
		_spr.position = Vector2(0, 20)
		_spr.z_index = -3
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://assets/shaders/ink.gdshader")
		_spr.material = _mat
		add_child(_spr)

	func pulse() -> void:
		_pulse = 2.4

	func make_real() -> void:
		_real = true
		_spr.material = null
		_set_solid(true)

	func _physics_process(delta: float) -> void:
		if _real:
			return
		if GameState.flag("pagina_1"):
			make_real()
			return
		_pulse = maxf(_pulse - delta, 0.0)
		var lumo := world.lumo
		var near := lumo != null and lumo.is_friend() and lumo.lantern_position().distance_to(global_position) < Lumo.REVEAL_RADIUS
		var target := 1.0 if near or _pulse > 0.0 else 0.0
		_reveal = move_toward(_reveal, target, delta * (3.0 if target > 0.0 else 1.2))
		_mat.set_shader_parameter("reveal", _reveal)
		var p := world.player
		var standing := p.global_position.x > _x0 - 10.0 and p.global_position.x < _x1 + 10.0 and absf(p.global_position.y - _top) < 8.0
		var want := _reveal > 0.55 or (_solid and standing)
		if want != _solid:
			_set_solid(want)

	func _set_solid(v: bool) -> void:
		_solid = v
		_shape.set_deferred("disabled", not v)


class Brazier:
	extends Node2D
	## Lanterna del guardiano. Alcune le accende Tilde, altre solo Lumo.
	var id := ""
	var by := "player"
	var lit := false
	var burrow := false
	var emote_height := 90.0
	var _flame: Sprite2D
	var _light: PointLight2D
	var _embers: CPUParticles2D
	var _time := 0.0

	func setup(p_id: String, pos: Vector2, p_by: String, art: String, def: Dictionary) -> void:
		id = p_id
		by = p_by
		position = pos
		var s := float(def.get("scale", 1.0))
		burrow = bool(def.get("burrow", false))
		if burrow:
			_build_burrow()
		else:
			var spr := Sprite2D.new()
			spr.texture = load(art + "brazier.png")
			spr.offset = Vector2(0, -55)
			spr.scale = Vector2.ONE * s
			spr.z_index = -2
			add_child(spr)
		var top := Vector2(0, -98.0 * s) if not def.get("burrow", false) else Vector2(0, -26)
		_flame = Sprite2D.new()
		_flame.texture = load("res://assets/art/fx/glow.png")
		_flame.position = top
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_flame.material = add
		_flame.modulate = Color(1.0, 0.7, 0.35, 0.0)
		_flame.z_index = 3
		add_child(_flame)
		_light = PointLight2D.new()
		_light.texture = _flame.texture
		_light.texture_scale = 2.6
		_light.color = Color(1.0, 0.72, 0.42)
		_light.energy = 0.0
		_light.position = top
		add_child(_light)
		_embers = CPUParticles2D.new()
		_embers.texture = load("res://assets/art/fx/mote.png")
		_embers.amount = 10
		_embers.lifetime = 1.4
		_embers.direction = Vector2(0, -1)
		_embers.spread = 25.0
		_embers.initial_velocity_min = 20.0
		_embers.initial_velocity_max = 50.0
		_embers.gravity = Vector2(0, -20)
		_embers.scale_amount_min = 0.1
		_embers.scale_amount_max = 0.25
		_embers.color = Color(1.0, 0.75, 0.4)
		_embers.material = add
		_embers.position = top
		_embers.emitting = false
		add_child(_embers)
		if GameState.flag("braciere_" + id):
			_set_lit(false)

	func _build_burrow() -> void:
		var mound := Polygon2D.new()
		var pts := PackedVector2Array()
		for i in 13:
			var a := PI + PI * i / 12.0
			pts.append(Vector2(cos(a) * 62.0, sin(a) * 40.0 + 6.0))
		mound.polygon = pts
		mound.color = Color("#5a4436")
		mound.z_index = -2
		add_child(mound)
		var hole := Polygon2D.new()
		var hp := PackedVector2Array()
		for i in 13:
			var a := PI + PI * i / 12.0
			hp.append(Vector2(cos(a) * 26.0, sin(a) * 24.0 + 6.0))
		hole.polygon = hp
		hole.color = Color("#160e14")
		hole.z_index = -1
		add_child(hole)

	func can_player_light() -> bool:
		return by == "player" and not lit and GameState.flag("guardiano_visto")

	func light() -> void:
		if lit:
			return
		_set_lit(true)

	func _set_lit(announce: bool) -> void:
		lit = true
		_embers.emitting = true
		if announce:
			GameState.set_flag("braciere_" + id)
			AudioDirector.sfx("light", global_position, {"volume": -2.0})
			FxPool.burst("sparkle", _flame.global_position, {"amount": 16})
			Events.emit_event("brazier_lit", {"id": id})
			var all_lit := true
			for b in World.current.braziers:
				if not b.lit:
					all_lit = false
			if all_lit:
				Events.emit_event("bracieri_accesi")

	func _process(delta: float) -> void:
		_time += delta
		var target := 1.0 if lit else 0.0
		var f := 0.9 + 0.1 * sin(_time * 12.0) * sin(_time * 5.3)
		_flame.modulate.a = move_toward(_flame.modulate.a, target * 0.95, delta * 1.5)
		_flame.scale = Vector2(0.28, 0.36) * f
		_light.energy = _flame.modulate.a * 1.3 * f


class FoxSpot:
	extends Node2D
	## Un posto dove arriva solo Lumo (una tana, un ramo). Mostra un'orma quando
	## Lumo può andarci, e lì compie la sua azione.
	var id := ""
	var world: World
	var action := ""
	var path: Array = []
	var requires := ""
	var _time := 0.0

	func setup(p_world: World, def: Dictionary) -> void:
		world = p_world
		id = str(def.id)
		action = str(def.action)
		requires = str(def.get("requires", ""))
		position = Vector2(def.x, def.y)
		for p in def.path:
			path.append(Vector2(p[0], p[1]))
		z_index = 20

	func path_points() -> Array:
		return path.duplicate()

	func active() -> bool:
		if requires != "" and not GameState.flag(requires):
			return false
		if action.begins_with("ring:"):
			return not GameState.flag("bell_" + action.substr(5))
		if action.begins_with("light:"):
			for b in world.braziers:
				if b.id == action.substr(6):
					return not b.lit
		return true

	func perform(lumo: Lumo) -> void:
		if action.begins_with("ring:"):
			await world.get_tree().create_timer(0.5).timeout
			for t in world.song_targets:
				if t.id == action.substr(5):
					t._activate(true)
			await world.get_tree().create_timer(0.8).timeout
			return
		if action.begins_with("light:"):
			var bid := action.substr(6)
			var burrow := false
			for b in world.braziers:
				if b.id == bid:
					burrow = b.burrow
			if burrow:
				lumo.state = Lumo.State.HIDDEN
				await world.get_tree().create_timer(1.3).timeout
			else:
				await world.get_tree().create_timer(0.6).timeout
			for b in world.braziers:
				if b.id == bid:
					b.light()
			if burrow:
				lumo.state = Lumo.State.GO
				FxPool.burst("dust", lumo.global_position, {"amount": 6})
			await world.get_tree().create_timer(0.7).timeout

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		var lumo := world.lumo
		if lumo == null or not lumo.is_friend() or not active():
			return
		if world.player.global_position.distance_to(global_position) > 560.0:
			return
		var a := 0.55 + 0.35 * sin(_time * 3.0)
		var c := Color(1.0, 0.85, 0.6, a)
		var o := Vector2(0, -24 + sin(_time * 2.0) * 4.0)
		draw_circle(o + Vector2(0, 6), 7.0, c)
		for p in [Vector2(-8, -4), Vector2(-3, -9), Vector2(3, -9), Vector2(8, -4)]:
			draw_circle(o + p, 3.0, c)


class OwlGuardian:
	extends Node2D
	## Il Gufo Grisaglia: sbiadito finché non ritrova la sua fiaba.
	var emote_height := 170.0
	var _body: Sprite2D
	var _wings: Array[Sprite2D] = []
	var _mat: ShaderMaterial
	var _spread := 0.0
	var _target := 0.0
	var _time := 0.0

	func setup(pos: Vector2) -> void:
		position = pos
		z_index = -1
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://assets/shaders/desaturate.gdshader")
		_mat.set_shader_parameter("amount", 0.0 if GameState.flag("pagina_1") else 0.92)
		for side in [-1, 1]:
			var w := Sprite2D.new()
			w.texture = load("res://assets/art/characters/owl/wing.png")
			w.scale = Vector2(0.55 * side, 0.55)
			w.offset = Vector2(60, 80)
			w.position = Vector2(side * 30, -110)
			w.z_index = -1
			w.material = _mat
			add_child(w)
			_wings.append(w)
		_body = Sprite2D.new()
		_body.texture = load("res://assets/art/characters/owl/body.png")
		_body.scale = Vector2.ONE * 0.6
		_body.offset = Vector2(0, -120)
		_body.material = _mat
		add_child(_body)

	func play_anim(a: String) -> void:
		match a:
			"spread": _target = 1.0
			"fold", "none": _target = 0.0

	func recolor() -> void:
		var t := create_tween()
		t.tween_method(func(v: float) -> void: _mat.set_shader_parameter("amount", v), 0.92, 0.0, 3.0).set_trans(Tween.TRANS_SINE)
		FxPool.burst("sparkle", global_position + Vector2(0, -80), {"amount": 16})
		AudioDirector.sfx("wave", global_position, {"volume": -6.0, "pitch": 1.2})
		await t.finished

	func _process(delta: float) -> void:
		_time += delta
		_spread = move_toward(_spread, _target, delta * 2.5)
		_body.position.y = sin(_time * 1.3) * 2.0
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			_wings[i].rotation = side * (-0.15 - _spread * 1.25 + sin(_time * 6.0) * 0.06 * _spread)


class Npc:
	extends Node2D
	## Personaggio del villaggio: respira, si gira verso Tilde, parla con un dialogo
	## scelto in base alle condizioni del momento.
	var id := ""
	var world: World
	var dialogues: Array = []
	var emote_height := 120.0
	var _spr: Sprite2D
	var _time := randf() * 5.0
	var _hint := 0.0

	var puppet: Puppet

	func setup(p_world: World, def: Dictionary, ground_y: float) -> void:
		world = p_world
		id = str(def.id)
		dialogues = def.dialogues
		position = Vector2(float(def.x), ground_y + 4.0)
		puppet = Puppet.new()
		if puppet.load_rig(id):
			puppet.z_index = -1
			puppet.look_target = world.player
			add_child(puppet)
			emote_height = puppet.height + 10.0
			return
		puppet = null
		_spr = Sprite2D.new()
		_spr.texture = load(str(def.art))
		_spr.scale = Vector2.ONE * float(def.get("scale", 0.5))
		_spr.offset = Vector2(0, -_spr.texture.get_height() * 0.5)
		_spr.z_index = -1
		add_child(_spr)
		emote_height = _spr.texture.get_height() * _spr.scale.y + 20.0

	func play_anim(a: String) -> void:
		if puppet:
			puppet.play(a)

	var _move_tween: Tween

	func scripted_move(x: float, speed := 160.0, instant := false) -> void:
		if instant:
			position.x = x
			return
		_move_tween = create_tween()
		_move_tween.tween_property(self, "position:x", x, absf(x - position.x) / maxf(speed, 1.0)).set_trans(Tween.TRANS_SINE)

	func is_moving() -> bool:
		return _move_tween != null and _move_tween.is_running()

	func dialogue_id() -> String:
		for d in dialogues:
			if Conditions.check(d.get("when", {})):
				return str(d.id)
		return ""

	func near_player() -> bool:
		return world.player.global_position.distance_to(global_position) < 120.0

	func _process(delta: float) -> void:
		_time += delta
		if _spr:
			_spr.scale.y = absf(_spr.scale.x) * (1.0 + sin(_time * 2.0) * 0.015)
			var dx := world.player.global_position.x - global_position.x
			if absf(dx) > 20.0:
				_spr.scale.x = absf(_spr.scale.x) * (-1.0 if dx < 0.0 else 1.0)
		_hint = move_toward(_hint, 1.0 if near_player() and world.player.controls_enabled else 0.0, delta * 4.0)
		queue_redraw()

	func _draw() -> void:
		if _hint <= 0.01:
			return
		var y := -emote_height - 6.0 + sin(_time * 3.0) * 3.0
		draw_circle(Vector2(0, y), 15.0, Color(1, 0.97, 0.92, 0.9 * _hint))
		var key := "…" if InputHub.last_device == "touch" else ("Y" if InputHub.last_device == "pad" else "E")
		draw_string(UiTheme.serif(700), Vector2(-15, y + 8), key, HORIZONTAL_ALIGNMENT_CENTER, 30, 22, Color(0.23, 0.16, 0.2, _hint))


class LetterPickup:
	extends Area2D
	## Una lettera di Bruno portata dal vento.
	var id := ""
	var _time := randf() * 5.0
	var _spr: Sprite2D

	func setup(def: Dictionary, art: String) -> void:
		id = str(def.id)
		position = Vector2(def.x, def.y)
		collision_layer = 0
		collision_mask = 2
		z_index = 5
		var shape := CollisionShape2D.new()
		var c := CircleShape2D.new()
		c.radius = 24.0
		shape.shape = c
		add_child(shape)
		_spr = Sprite2D.new()
		_spr.texture = load(art + "letter.png")
		_spr.scale = Vector2.ONE * 0.6
		add_child(_spr)
		body_entered.connect(_on_enter)
		if GameState.flag("lettera_" + id):
			queue_free()

	func _process(delta: float) -> void:
		_time += delta
		_spr.rotation = sin(_time * 2.2) * 0.25
		_spr.position.y = sin(_time * 1.7) * 6.0

	func _on_enter(body: Node2D) -> void:
		if not body is Player:
			return
		GameState.set_flag("lettera_" + id)
		GameState.add_counter("lettere")
		AudioDirector.sfx("page_turn", global_position, {"volume": -4.0})
		FxPool.burst("sparkle", global_position, {"amount": 8})
		World.current.toast.say("Una lettera di Bruno (%d/3)" % GameState.counter("lettere"))
		queue_free()


class StoryTrigger:
	extends Area2D
	## Zona che fa partire una scena della storia la prima volta che la si attraversa.
	var scene_id := ""
	var event_name := ""
	var when: Dictionary = {}

	func setup(def: Dictionary) -> void:
		scene_id = str(def.get("scene", ""))
		event_name = str(def.get("event", ""))
		when = def.get("when", {})
		collision_layer = 0
		collision_mask = 2
		var shape := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(float(def.to) - float(def.from), 3000)
		shape.shape = r
		shape.position = Vector2((float(def.from) + float(def.to)) * 0.5, 0)
		add_child(shape)
		body_entered.connect(_on_enter)

	func _physics_process(_delta: float) -> void:
		if has_overlapping_bodies():
			_try()

	func _on_enter(_body: Node2D) -> void:
		_try()

	func _try() -> void:
		if event_name != "":
			if not GameState.flag("evt_" + event_name) and Conditions.check(when):
				GameState.data["flags"]["evt_" + event_name] = true
				Events.emit_event(event_name)
			return
		if Cinema.playing or Dialogue.active:
			return
		if (GameState.data.get("scenes_seen", []) as Array).has(scene_id):
			return
		if not Conditions.check(when):
			return
		if not World.current.player.is_on_floor():
			return
		Cinema.play(scene_id)
