class_name AreaLinks
extends RefCounted
## Collegamenti e oggetti che dipendono dalla storia: uscite verso altre aree,
## cancelli che si aprono con un flag, ponti che compaiono, bersagli della musica,
## il Grande Libro sul leggio e la Carpa Luna.

static func build(world: World, level: Node2D, def: Dictionary, builder: AreaBuilder) -> void:
	var art := str(def.art)
	for e in def.get("exits", []):
		var ex := Exit.new()
		level.add_child(ex)
		ex.setup(world, e)
	for g in def.get("gates", []):
		var gate := Gate.new()
		level.add_child(gate)
		gate.setup(g, builder)
	world.pending_bridges = def.get("bridges", []).duplicate()
	world.refresh_bridges()
	for t in def.get("song_targets", []):
		var st := SongTarget.new()
		level.add_child(st)
		st.setup(world, t, art)
		world.song_targets.append(st)
	if def.has("lectern"):
		var book := Lectern.new()
		level.add_child(book)
		book.setup(Vector2(def.lectern[0], builder.ground_y(float(def.lectern[0]))))
		world.actors["libro"] = book
	if def.has("carp"):
		var carp := Carp.new()
		level.add_child(carp)
		carp.setup(def.carp)
		world.actors["carpa"] = carp


class Exit:
	extends Area2D
	## Passaggio verso un'altra area. Se le condizioni non sono soddisfatte mostra
	## un messaggio invece di far passare.
	var world: World
	var def: Dictionary
	var _cool := 1.0  # all'ingresso il protagonista nasce per un istante in (0,0)

	func setup(p_world: World, p_def: Dictionary) -> void:
		world = p_world
		def = p_def
		collision_layer = 0
		collision_mask = 2
		var shape := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(float(def.to) - float(def.from), 3000)
		shape.shape = r
		shape.position = Vector2((float(def.from) + float(def.to)) * 0.5, 0)
		add_child(shape)
		body_entered.connect(_on_enter)

	func _process(delta: float) -> void:
		_cool = maxf(_cool - delta, 0.0)

	func _on_enter(body: Node2D) -> void:
		if not body is Player or Cinema.playing or _cool > 0.0:
			return
		var x := body.global_position.x
		if x < float(def.from) - 20.0 or x > float(def.to) + 20.0:
			return
		_cool = 3.0
		if not Conditions.check(def.get("when", {})):
			if def.has("blocked"):
				world.toast.say(str(def.blocked))
			return
		world.travel(str(def.area), str(def.entry))


class Gate:
	extends Node2D
	## Un passaggio "disegnato a matita": blocca la strada finché la storia non lo
	## rende vero, poi sbiadisce come uno schizzo cancellato.
	var when: Dictionary
	var _body: StaticBody2D
	var _open := false
	var _sketch: Line2D

	func setup(def: Dictionary, builder: AreaBuilder) -> void:
		when = def.get("when", {})
		var x := float(def.x)
		var gy := builder.ground_y(x)
		position = Vector2(x, gy)
		_body = StaticBody2D.new()
		var shape := CollisionShape2D.new()
		var seg := SegmentShape2D.new()
		seg.a = Vector2(0, -600)
		seg.b = Vector2(0, 40)
		shape.shape = seg
		_body.add_child(shape)
		add_child(_body)
		_sketch = Line2D.new()
		var pts := PackedVector2Array()
		for i in 18:
			pts.append(Vector2(sin(i * 1.7) * 10.0, -i * 10.0))
		_sketch.points = pts
		_sketch.width = 3.0
		_sketch.default_color = Color(0.3, 0.28, 0.35, 0.55)
		add_child(_sketch)
		_refresh(true)

	func _process(_delta: float) -> void:
		_refresh(false)

	func _refresh(instant: bool) -> void:
		var open := Conditions.check(when)
		if open == _open and not instant:
			return
		_open = open
		_body.process_mode = Node.PROCESS_MODE_DISABLED if open else Node.PROCESS_MODE_INHERIT
		(_body.get_child(0) as CollisionShape2D).set_deferred("disabled", open)
		_sketch.modulate.a = 0.0 if open else 1.0


class SongTarget:
	extends Node2D
	## Qualcosa che si sveglia con la musica dell'ocarina:
	## - "lily": una ninfea affiora per qualche secondo e regge il peso;
	## - "crystal": cresce un gradino di cristallo, per sempre;
	## - "bell": una campana di cristallo comincia a suonare, per sempre.
	var id := ""
	var kind := "lily"
	var world: World
	var active := false
	var emote_height := 60.0
	var _body: StaticBody2D
	var _shape: CollisionShape2D
	var _spr: Sprite2D
	var _timer := 0.0
	var _base := Vector2.ZERO
	var _time := randf() * 5.0
	var _grow := 0.0
	var _width := 100.0

	func setup(p_world: World, def: Dictionary, art: String) -> void:
		world = p_world
		id = str(def.id)
		kind = str(def.kind)
		_width = float(def.get("w", 100.0))
		position = Vector2(def.x, def.y)
		_base = position
		_body = StaticBody2D.new()
		_body.set_meta("surface", "wood" if kind == "lily" else "ice")
		_shape = CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(_width - 10.0, 14.0)
		_shape.shape = r
		_shape.position = Vector2(0, 7)
		_shape.one_way_collision = true
		_shape.disabled = true
		_body.add_child(_shape)
		add_child(_body)
		_spr = Sprite2D.new()
		match kind:
			"lily":
				_spr.texture = load(art + "lily_pad.png")
				_spr.scale = Vector2(_width / 150.0, 1.0)
				_spr.position = Vector2(0, 10)
			"crystal":
				_spr.texture = load(art + "crystal.png")
				_spr.scale = Vector2(_width / 150.0, 0.0)
				_spr.offset = Vector2(0, -110)
				_spr.position = Vector2(0, 30)
				_spr.rotation = PI
			"bell":
				_spr.visible = false
		_spr.z_index = 4 if kind == "lily" else -2
		add_child(_spr)
		Events.fired.connect(_on_event)
		if kind != "lily" and GameState.flag("%s_%s" % [kind, id]):
			_activate(false)
		elif kind == "lily":
			_spr.modulate.a = 0.35
			position.y = _base.y + 26.0

	func _on_event(event_name: String, data: Dictionary) -> void:
		if event_name != "song":
			return
		var d := Vector2(data.x, data.y).distance_to(global_position)
		if d < float(520.0 if kind == "lily" else 380.0):
			_activate(true)

	func _activate(announce: bool) -> void:
		match kind:
			"lily":
				_timer = 10.0
			_:
				if active:
					return
				GameState.set_flag("%s_%s" % [kind, id])
		var was_active := active
		active = true
		if kind != "bell":
			_shape.set_deferred("disabled", false)
		if not was_active and announce:
			FxPool.burst("sparkle", global_position, {"amount": 10, "color": Color(0.8, 0.95, 1.0)})
			if kind == "bell":
				AudioDirector.sfx("bell", global_position, {"volume": -2.0, "pitch": 1.0 + float(id.hash() % 5) * 0.06})
				Events.emit_event("bell_rung", {"id": id})
			elif kind == "crystal":
				AudioDirector.sfx("bell", global_position, {"volume": -10.0, "pitch": 1.6})

	func _process(delta: float) -> void:
		_time += delta
		match kind:
			"lily":
				if _timer > 0.0:
					_timer -= delta
					if _timer <= 0.0:
						active = false
						_shape.set_deferred("disabled", true)
				var up := 1.0 if active else 0.0
				position.y = lerpf(position.y, _base.y + (0.0 if active else 26.0) + sin(_time * 1.5) * 1.5, 1.0 - exp(-4.0 * delta))
				var blink := 1.0 if _timer > 2.5 or not active else (0.6 + 0.4 * sin(_time * 14.0))
				_spr.modulate.a = lerpf(_spr.modulate.a, (0.35 + 0.65 * up) * blink, 1.0 - exp(-6.0 * delta))
			"crystal":
				_grow = move_toward(_grow, 1.0 if active else 0.0, delta * 1.5)
				_spr.scale.y = -0.5 * _grow
		queue_redraw()

	func _draw() -> void:
		if kind != "bell":
			return
		var sway := sin(_time * (6.0 if active else 1.0)) * (0.25 if active else 0.04)
		draw_set_transform(Vector2(0, -70), sway, Vector2.ONE)
		var c := Color(0.85, 0.96, 1.0, 0.9) if active else Color(0.6, 0.66, 0.75, 0.85)
		draw_colored_polygon(PackedVector2Array([Vector2(-6, 0), Vector2(6, 0), Vector2(22, 46), Vector2(-22, 46)]), c)
		draw_circle(Vector2(0, 48), 5.0, c.darkened(0.2))
		draw_set_transform(Vector2.ZERO)
		draw_line(Vector2(0, -90), Vector2(0, -70), Color(0.4, 0.4, 0.5), 2.0)
		draw_rect(Rect2(-30, -96, 60, 6), Color(0.55, 0.6, 0.7))
		draw_line(Vector2(-28, -90), Vector2(-28, 0), Color(0.55, 0.6, 0.7), 4.0)
		draw_line(Vector2(28, -90), Vector2(28, 0), Color(0.55, 0.6, 0.7), 4.0)
		if active:
			for i in 3:
				var r := fmod(_time * 30.0 + i * 20.0, 60.0)
				draw_arc(Vector2(0, -40), 30.0 + r, -0.6, 0.6, 12, Color(0.85, 0.96, 1.0, 0.5 * (1.0 - r / 60.0)), 2.0)


class Lectern:
	extends Node2D
	## Il Grande Libro sul leggio della piazza: le pagine ritrovate tornano qui.
	var emote_height := 150.0
	var _time := 0.0
	var _glow := 0.0

	func setup(pos: Vector2) -> void:
		position = pos
		z_index = -1

	func play_anim(a: String) -> void:
		if a == "glow":
			_glow = 1.0

	func insert_page(from: Vector2) -> void:
		var page := Node2D.new()
		page.set_script(preload("res://src/world/floating_page.gd"))
		get_parent().add_child(page)
		await page.descend(from, global_position + Vector2(0, -110))
		_glow = 1.6
		AudioDirector.sfx("page_turn", global_position, {"volume": 0.0, "pitch": 0.9})
		FxPool.burst("sparkle", global_position + Vector2(0, -110), {"amount": 20})

	func _process(delta: float) -> void:
		_time += delta
		_glow = move_toward(_glow, 0.25, delta * 0.4)
		queue_redraw()

	func _draw() -> void:
		var wood := Color("#6a4632")
		draw_colored_polygon(PackedVector2Array([Vector2(-8, 0), Vector2(8, 0), Vector2(6, -90), Vector2(-6, -90)]), wood)
		draw_colored_polygon(PackedVector2Array([Vector2(-34, 2), Vector2(34, 2), Vector2(24, -8), Vector2(-24, -8)]), wood.darkened(0.2))
		draw_colored_polygon(PackedVector2Array([Vector2(-60, -84), Vector2(60, -84), Vector2(52, -104), Vector2(-52, -104)]), wood)
		var pages := 0
		for f in ["pagina_1_nel_libro", "pagina_2_nel_libro"]:
			if GameState.flag(f):
				pages += 1
		draw_colored_polygon(PackedVector2Array([Vector2(0, -102), Vector2(-56, -112), Vector2(-54, -134), Vector2(0, -126)]), Color("#f4ead8"))
		draw_colored_polygon(PackedVector2Array([Vector2(0, -102), Vector2(56, -112), Vector2(54, -134), Vector2(0, -126)]), Color("#efe2c8"))
		for i in 3:
			draw_line(Vector2(-46, -116 - i * 5), Vector2(-10, -112 - i * 5), Color(0.5, 0.4, 0.4, 0.4), 1.0)
		var glow := _glow + 0.15 * sin(_time * 2.0) + pages * 0.15
		draw_circle(Vector2(0, -122), 40.0, Color(1.0, 0.86, 0.55, 0.12 * glow))
		draw_circle(Vector2(0, -122), 22.0, Color(1.0, 0.9, 0.65, 0.18 * glow))


class Carp:
	extends Node2D
	## La Carpa Luna: dorme sotto il lago; svegliata, emerge e traghetta Tilde all'isola.
	var emote_height := 160.0
	var awake := false
	var _spr: Sprite2D
	var _time := 0.0
	var _surface := 0.0

	func setup(def: Dictionary) -> void:
		position = Vector2(def.x, def.y)
		_surface = float(def.surface)
		z_index = 4
		_spr = Sprite2D.new()
		_spr.texture = load("res://assets/art/characters/carpa/body.png")
		_spr.scale = Vector2(-0.7, 0.7)
		add_child(_spr)
		modulate.a = 0.4
		if GameState.flag("carpa_sveglia"):
			awake = true

	func play_anim(a: String) -> void:
		if a == "rise":
			awake = true
			var t := create_tween()
			t.tween_property(self, "position:y", _surface + 20.0, 2.5).set_trans(Tween.TRANS_SINE)
			t.parallel().tween_property(self, "modulate:a", 1.0, 2.0)
			z_index = 6
			AudioDirector.sfx("carp", global_position, {"volume": 0.0})
			FxPool.burst("splash", Vector2(global_position.x, _surface), {"amount": 16})

	func _process(delta: float) -> void:
		_time += delta
		_spr.rotation = sin(_time * 0.8) * 0.04
		_spr.position.y = sin(_time * 1.1) * 4.0
