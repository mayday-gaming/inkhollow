class_name World
extends Node2D
## Scena di gioco: monta l'area dal suo JSON, il protagonista, la camera, la parallasse
## e gli strati di interfaccia. Governa l'atmosfera (luce dell'ora, foschia, nebbia,
## neve) e gestisce pausa, autosave e ripartenze gentili.

static var current: World

var area_id := ""
var area_def: Dictionary
var builder: AreaBuilder
var player: Player
var camera: LivingCamera
var parallax: ParallaxRig
var letterbox: Letterbox
var fx_layer: CanvasLayer
var touch: TouchControls
var pause_menu: PauseMenu
var toast: Toast
var location_title: LocationTitle

var weather_fx: WeatherFx
var ambient: CanvasModulate
var sky: PaintedSky
var level: Node2D
var lumo: Lumo
var fade_post: FadePost
var chapter: ChapterTitle
var surprise_events: SurpriseEvents
var actors: Dictionary = {}
var ink_ledges: Array = []
var braziers: Array = []
var fox_spots: Array = []
var npcs: Array = []
var song_targets: Array = []
var pending_bridges: Array = []

var _ui_hidden: Dictionary = {}
var _respawning := false
var _snow_caps: Array[Line2D] = []
var _song: Array = []


func _ready() -> void:
	current = self
	if not GameState.is_active():
		GameState.new_game(0)  # avvio diretto della scena dall'editor
	area_id = str(GameState.data.get("area", GameState.START_AREA))
	area_def = Data.area(area_id)
	var saved_world: Dictionary = GameState.data.get("world", {})
	TimeOfDay.set_time(float(saved_world.get("time", TimeOfDay.cfg.start_time)))
	if saved_world.has("weather"):
		Weather.from_dict(saved_world.weather)
	TimeOfDay.running = true
	Weather.running = true
	AudioDirector.play_theme(area_id)

	ambient = CanvasModulate.new()
	add_child(ambient)

	sky = PaintedSky.new()
	add_child(sky)
	sky.build(area_def.sky, str(area_def.art))

	parallax = ParallaxRig.new()
	parallax.z_index = 0
	add_child(parallax)
	parallax.build(area_def.parallax, str(area_def.art), float(area_def.camera.rest_y))

	level = Node2D.new()
	level.name = "Level"
	add_child(level)
	builder = AreaBuilder.new(self, area_def)
	builder.build(level)

	player = Player.new()
	player.name = "Player"
	level.add_child(player)

	camera = LivingCamera.new()
	camera.target = player
	var lim: Dictionary = area_def.camera.limits
	camera.limits = Rect2(lim.left, lim.top, float(lim.right) - float(lim.left), float(lim.bottom) - float(lim.top))
	add_child(camera)
	camera.make_current()
	parallax.camera = camera

	var motes := Motes.new()
	motes.camera = camera
	add_child(motes)
	weather_fx = WeatherFx.new()
	weather_fx.camera = camera
	add_child(weather_fx)

	_build_screen_layers()
	builder.build_zones(level)
	builder.build_life(level)
	_build_snow_caps(level)
	for cp in builder.checkpoints:
		cp.activated.connect(_on_checkpoint)

	actors["hero"] = player
	actors["tilde"] = player
	StoryObjects.build(self, level, area_def, builder)
	AreaLinks.build(self, level, area_def, builder)
	var visited: Array = GameState.data.get("visited", [])
	if not visited.has(area_id):
		visited.append(area_id)
	GameState.data["visited"] = visited
	_build_lumo()
	fade_post = FadePost.new()
	add_child(fade_post)
	fade_post.setup(self, area_def)
	surprise_events = SurpriseEvents.new()
	surprise_events.world = self
	add_child(surprise_events)
	Events.fired.connect(_on_event)
	player.jumped.connect(_on_jumped)

	var arriving := str(GameState.data.get("entry", ""))
	_place_player_from_save()
	if lumo.is_friend():
		lumo.global_position = Vector2(player.global_position.x - 70.0, builder.ground_y(player.global_position.x - 70.0))
	camera.snap()
	SurpriseDirector.running = true
	if arriving != "":
		location_title.show_title(Data.text(str(area_def.name_key)), str(area_def.get("subtitle", "")), 0.5)
		return
	_start_story()


## Inizio: la prima volta parte il risveglio; tornando a una partita, il narratore saluta.
func _start_story() -> void:
	await get_tree().create_timer(0.4).timeout
	if area_id == "primalba" and not (GameState.data.get("scenes_seen", []) as Array).has("risveglio"):
		player.place(Vector2(area_def.spawn[0], area_def.spawn[1]))
		camera.snap()
		Cinema.play("risveglio")
	else:
		location_title.show_title(Data.text(str(area_def.name_key)), str(area_def.get("subtitle", "")), 0.6)
		await get_tree().create_timer(2.5).timeout
		Narrator.event("ritorno", true)


func _build_lumo() -> void:
	lumo = Lumo.new()
	level.add_child(lumo)
	var home: Array = area_def.get("lumo_home", [1700, 566])
	lumo.setup(self, Vector2(home[0], builder.ground_y(float(home[0]))))
	actors["lumo"] = lumo
	if GameState.flag("lumo_amico"):
		lumo.join()


## Viaggio verso un'altra area (uscite, mappa): salva e ricarica la scena di gioco.
func travel(target_area: String, entry: String) -> void:
	if _respawning:
		return
	_respawning = true
	player.controls_enabled = false
	save_now(false)
	GameState.data["area"] = target_area
	GameState.data["entry"] = entry
	GameState.data["player"] = {}
	SaveSystem.autosave()
	SceneRouter.goto("res://scenes/world/world.tscn", 0.6)


func actor(id: String) -> Node2D:
	return actors.get(id)


func in_faded_zone(x: float) -> bool:
	return fade_post != null and fade_post.zone_strength > 0.0 and x > fade_post.zone.x and x < fade_post.zone.y


# ------------------------------------------------- azioni per le cutscene ---

func lumo_join() -> void:
	lumo.join()
	GameState.remember("incontro")


func ink_pulse() -> void:
	for l in ink_ledges:
		l.pulse()


func owl_recolor() -> void:
	await actors["owl"].recolor()


func page_descend() -> void:
	var page := Node2D.new()
	page.set_script(preload("res://src/world/floating_page.gd"))
	level.add_child(page)
	await page.descend(actors["owl"].global_position + Vector2(0, -110), player.global_position + Vector2(0, -95))


func recolor_wave() -> void:
	await fade_post.wave(actors["owl"].global_position.x if actors.has("owl") else player.global_position.x)
	for l in ink_ledges:
		l.make_real()


func chapter_title(text: String, sub: String) -> void:
	await chapter.show_chapter(text, sub)


## Costruisce i ponti la cui condizione è diventata vera (es. dopo una pagina).
func refresh_bridges() -> void:
	for b in pending_bridges.duplicate():
		if Conditions.check(b.get("when", {})):
			builder.add_ledge(level, float(b.x), float(b.y), float(b.w))
			pending_bridges.erase(b)
			FxPool.burst("dust", Vector2(float(b.x), float(b.y)), {"amount": 14})


## Una pagina scende dall'alto fino a Tilde (capitolo 2, il campanile dell'isola).
func page_from_sky() -> void:
	var page := Node2D.new()
	page.set_script(preload("res://src/world/floating_page.gd"))
	level.add_child(page)
	await page.descend(player.global_position + Vector2(180, -320), player.global_position + Vector2(0, -95))


## Onda di colore che parte da Tilde.
func recolor_here() -> void:
	await fade_post.wave(player.global_position.x)


## Il Grande Libro riceve la pagina che Tilde ha in mano.
func book_insert() -> void:
	await actors["libro"].insert_page(player.global_position + Vector2(0, -90))
	await fade_post.wave(actors["libro"].global_position.x, 3.0)


## La Carpa Luna porta Tilde e Lumo dall'ultimo pontile all'isola.
func carp_ride() -> void:
	var carp: Node2D = actors["carpa"]
	var start := Vector2(5330, 452)
	var end_x := 6060.0
	carp.global_position = Vector2(5350, 470)
	player.set_physics_process(false)
	lumo.scripted_move(lumo.global_position.x, 1.0, true)
	var t := 0.0
	var dur := 0.3 if Cinema.skipping else 7.0
	while t < dur:
		t += get_process_delta_time()
		var k := t / dur
		k = k * k * (3.0 - 2.0 * k)
		carp.global_position = Vector2(lerpf(5350.0, end_x, k), 470.0 + sin(t * 1.6) * 6.0)
		player.global_position = carp.global_position + Vector2(-20, -36)
		lumo.global_position = carp.global_position + Vector2(-90, -30)
		player.sitting = true
		await get_tree().process_frame
	player.global_position = Vector2(6150, builder.ground_y(6150) - 4.0)
	lumo.global_position = Vector2(6090, builder.ground_y(6110))
	player.sitting = false
	player.velocity = Vector2.ZERO
	player.set_physics_process(true)
	lumo.release()
	GameState.set_flag("carpa_sveglia")


func give_note(id: String) -> void:
	var notes: Array = GameState.data.get("notes", [])
	if notes.has(id):
		return
	notes.append(id)
	GameState.data["notes"] = notes
	AudioDirector.sfx("note_pickup", Vector2.ZERO, {"volume": -2.0})
	FxPool.burst("sparkle", player.global_position + Vector2(0, -80), {"amount": 16})
	toast.say(Data.text("toast.note") % [notes.size(), int(Data.config("melody").total)])
	Events.emit_event("nota")


# ---------------------------------------------------- eventi e narratore ---

func _on_jumped() -> void:
	if not GameState.flag("primo_salto"):
		GameState.data["flags"]["primo_salto"] = true
		Narrator.event("primo_salto", true)


func _on_event(event_name: String, data: Dictionary) -> void:
	match event_name:
		"bounce":
			if not Cinema.playing:
				Narrator.mistake("fungo_blu")
		"checkpoint":
			if GameState.flag("lumo_amico") and randf() < 0.6:
				Narrator.mistake("nome_volpe")
			else:
				Narrator.event("checkpoint")
		"respawn": Narrator.event("caduta", true)
		"nota": Narrator.event("nota", true)
		"guardiano_visto": GameState.set_flag("guardiano_visto")
		"bell_rung":
			var all_rung := true
			for t in song_targets:
				if t.kind == "bell" and not t.active:
					all_rung = false
			if all_rung and not GameState.flag("carpa_sveglia"):
				Events.emit_event("campane_suonate")
				await get_tree().create_timer(1.5).timeout
				Cinema.play("carpa_luna")
		"bracieri_accesi":
			await get_tree().create_timer(1.2).timeout
			Cinema.play("pagina_ritrovata")
		"glide":
			if not GameState.flag("prima_planata"):
				GameState.data["flags"]["prima_planata"] = true
				Narrator.event("planata", true)
		"slide":
			if not GameState.flag("prima_scivolata"):
				GameState.data["flags"]["prima_scivolata"] = true
				Narrator.event("scivolata", true)
		"quest_done":
			if data.get("id", "") == "ruscello_canterino":
				pass


func _on_weather_changed(kind: String) -> void:
	var key: String = {"rain": "pioggia", "snow": "neve", "wind": "vento", "fog": "nebbia"}.get(kind, "")
	if key != "":
		get_tree().create_timer(2.5).timeout.connect(Narrator.event.bind(key))


func _on_phase(phase: String) -> void:
	if phase == "notte" or phase == "alba":
		Narrator.event(phase)


func _build_screen_layers() -> void:
	var vignette_layer := CanvasLayer.new()
	vignette_layer.layer = 5
	var vignette := ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vmat := ShaderMaterial.new()
	vmat.shader = load("res://assets/shaders/vignette.gdshader")
	vmat.set_shader_parameter("tint", Color(area_def.palette.get("vignette", "#2a1a2e")))
	vignette.material = vmat
	vignette_layer.add_child(vignette)
	add_child(vignette_layer)

	fx_layer = CanvasLayer.new()
	fx_layer.layer = 15
	add_child(fx_layer)

	letterbox = Letterbox.new()
	add_child(letterbox)

	var overlay := CanvasLayer.new()
	overlay.layer = 25
	add_child(overlay)
	location_title = LocationTitle.new()
	overlay.add_child(location_title)
	toast = Toast.new()
	overlay.add_child(toast)
	chapter = ChapterTitle.new()
	overlay.add_child(chapter)

	touch = TouchControls.new()
	add_child(touch)

	pause_menu = PauseMenu.new()
	pause_menu.world = self
	add_child(pause_menu)


func _place_player_from_save() -> void:
	var d := GameState.data
	var entry := str(d.get("entry", ""))
	if entry != "":
		d["entry"] = ""
		var e: Array = area_def.get("entries", {}).get(entry, area_def.spawn)
		player.place(Vector2(e[0], builder.ground_y(float(e[0])) - 4.0), int(e[2]) if e.size() > 2 else 1)
		return
	var cp: Dictionary = d.get("checkpoint", {})
	for c in builder.checkpoints:
		if cp.get("area", "") == area_id and cp.get("id", "") == c.checkpoint_id:
			c.set_active(true, false)
	var saved: Dictionary = d.get("player", {})
	if not saved.is_empty() and d.get("area", "") == area_id:
		player.place(Vector2(saved.x, saved.y), int(saved.get("facing", 1)))
	elif not cp.is_empty() and cp.get("area", "") == area_id:
		player.place(Vector2(cp.x, cp.y), 1)
	else:
		player.place(Vector2(area_def.spawn[0], area_def.spawn[1]), 1)


func _enter_tree() -> void:
	Weather.changed.connect(_on_weather_changed)
	Weather.rainbow_started.connect(func() -> void: Narrator.event("arcobaleno"))
	TimeOfDay.phase_changed.connect(_on_phase)


func _exit_tree() -> void:
	SurpriseDirector.running = false
	Weather.changed.disconnect(_on_weather_changed)
	TimeOfDay.phase_changed.disconnect(_on_phase)
	for c in Weather.rainbow_started.get_connections():
		Weather.rainbow_started.disconnect(c.callable)
	TimeOfDay.running = false
	Weather.running = false
	AudioDirector.panorama = false


func _build_snow_caps(level: Node2D) -> void:
	for g in builder.grass_lines:
		var cap := Line2D.new()
		cap.points = g.points
		for i in cap.points.size():
			cap.set_point_position(i, cap.points[i] + Vector2(0, -2))
		cap.width = 18.0
		cap.default_color = Color("#eef4ff")
		cap.begin_cap_mode = Line2D.LINE_CAP_ROUND
		cap.end_cap_mode = Line2D.LINE_CAP_ROUND
		cap.joint_mode = Line2D.LINE_JOINT_ROUND
		cap.z_index = -3
		cap.modulate.a = 0.0
		level.add_child(cap)
		_snow_caps.append(cap)


## Luce ambiente dell'ora, foschia e nebbia sui livelli, neve che si posa.
func _update_atmosphere() -> void:
	var s := TimeOfDay.sample()
	var oc := Weather.overcast()
	ambient.color = (s.ambient as Color).lerp(Color(0.66, 0.69, 0.78), oc * 0.45)
	var fog := Weather.fog_density()
	var fog_color := (s.haze as Color).lerp(Color(0.92, 0.93, 0.96), 0.45)
	parallax.set_atmosphere(s.haze, float(s.haze_amount) + oc * 0.12, fog_color, fog)
	var snow := smoothstep(0.15, 0.6, Weather.cold)
	for cap in _snow_caps:
		cap.modulate.a = snow
	var frost := Color(1, 1, 1).lerp(Color(0.9, 0.95, 1.05), snow)
	for t in builder.tufts:
		t.modulate = frost
	for l in builder.ledge_sprites:
		l.modulate = frost


func _process(delta: float) -> void:
	_update_atmosphere()
	GameState.data["play_time"] = float(GameState.data.get("play_time", 0.0)) + delta
	if player.global_position.y > float(area_def.kill_y) and not _respawning:
		_respawn()


func _unhandled_input(event: InputEvent) -> void:
	var busy := Cinema.playing or Dialogue.active or Narrator.blocking
	if event.is_action_pressed("pause") and not get_tree().paused and not busy:
		get_viewport().set_input_as_handled()
		pause_menu.open()
	elif event.is_action_pressed("interact") and not busy and player.controls_enabled:
		get_viewport().set_input_as_handled()
		_interact()
	elif event.is_action_pressed("song") and not busy and player.controls_enabled and GameState.flag("ocarina"):
		get_viewport().set_input_as_handled()
		player.play_song()
	elif event.is_action_pressed("companion") and not busy and player.controls_enabled and lumo.is_friend():
		get_viewport().set_input_as_handled()
		_command_lumo()


## E / Y: parla con chi è vicino, accende una lanterna, accarezza Lumo.
func _interact() -> void:
	var p := player.global_position
	for n in npcs:
		if n.near_player():
			var id: String = n.dialogue_id()
			if id != "":
				player.controls_enabled = false
				set_ui_hidden("dialogue", true)
				await Dialogue.run(id)
				Dialogue.close()
				set_ui_hidden("dialogue", false)
				player.controls_enabled = true
			return
	for b in braziers:
		if b.can_player_light() and b.global_position.distance_to(p) < 110.0:
			b.light()
			return
	if lumo.is_friend() and lumo.global_position.distance_to(p) < 90.0 and player.is_on_floor():
		player.set_pose("pet")
		lumo.pet()
		await get_tree().create_timer(1.3).timeout
		player.set_pose("none")


## Q / LB: Lumo va dove Tilde non arriva.
func _command_lumo() -> void:
	var best: Node2D = null
	var best_d := 560.0
	for s in fox_spots:
		var d: float = s.global_position.distance_to(player.global_position)
		if s.active() and d < best_d:
			best = s
			best_d = d
	if best:
		lumo.go_to(best)
	else:
		lumo.play_anim("sniff")
		lumo.bark("comando_vuoto", true)
		await get_tree().create_timer(1.2).timeout
		if lumo.anim == "sniff":
			lumo.play_anim("none")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		save_now(false)


## Registra posizione e stato e scrive lo slot corrente.
func save_now(announce := true) -> void:
	if player == null:
		return
	GameState.set_player(area_id, player.global_position, player.facing)
	GameState.data["world"] = {"time": TimeOfDay.time, "weather": Weather.to_dict()}
	if SaveSystem.autosave() and announce:
		toast.say(Data.text("toast.autosave"))


func set_ui_hidden(reason: String, hidden: bool) -> void:
	if hidden:
		_ui_hidden[reason] = true
	else:
		_ui_hidden.erase(reason)
	touch.set_faded(not _ui_hidden.is_empty())


func _on_checkpoint(cp: Checkpoint) -> void:
	for c in builder.checkpoints:
		if c != cp and c.active:
			c.set_active(false)
	cp.set_active(true)
	GameState.set_checkpoint(area_id, cp.checkpoint_id, cp.global_position)
	save_now(false)
	toast.say(Data.text("toast.checkpoint"))
	Events.emit_event("checkpoint")


## Mai game over: si torna all'ultima pietra-segnalibro con una dissolvenza.
func _respawn() -> void:
	_respawning = true
	player.controls_enabled = false
	await SceneRouter.fade_out(0.45)
	var cp: Dictionary = GameState.data.get("checkpoint", {})
	var pos := Vector2(area_def.spawn[0], area_def.spawn[1])
	if cp.get("area", "") == area_id:
		pos = Vector2(cp.x, cp.y)
	player.place(pos, player.facing)
	camera.snap()
	player.controls_enabled = true
	Events.emit_event("respawn")
	await SceneRouter.fade_in(0.6)
	_respawning = false


## Ripartenza gentile da un punto preciso (es. la riva del laghetto), con una riga di testo.
func soft_respawn(pos: Vector2, message := "") -> void:
	if _respawning:
		return
	_respawning = true
	player.controls_enabled = false
	await SceneRouter.fade_out(0.5)
	player.place(pos, player.facing)
	camera.snap()
	player.controls_enabled = true
	if message != "":
		toast.say(message)
	await SceneRouter.fade_in(0.7)
	_respawning = false


## Le piattaforme sopra il ruscello suonano: nell'ordine giusto cantano una melodia.
func on_note_ledge(body: Node) -> void:
	var note := str(body.get_meta("note"))
	AudioDirector.note(note, -4.0)
	var spr: Sprite2D = body.get_meta("sprite")
	spr.modulate = Color(1.4, 1.3, 1.0)
	create_tween().tween_property(spr, "modulate", Color.WHITE, 0.8)
	FxPool.burst("sparkle", body.global_position + Vector2(0, -8), {"amount": 6})
	var def: Dictionary = area_def.get("song", {})
	if def.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	_song.append({"note": note, "t": now})
	_song = _song.filter(func(e: Dictionary) -> bool: return now - float(e.t) < 5.0)
	var seq: Array = def.sequence
	if _song.size() >= seq.size():
		var tail := _song.slice(_song.size() - seq.size())
		var ok := true
		for i in seq.size():
			if tail[i].note != seq[i]:
				ok = false
		if ok:
			_song.clear()
			await get_tree().create_timer(0.45).timeout
			AudioDirector.sfx("fanfare", Vector2.ZERO, {"volume": -2.0, "pitch": 1.0})
			FxPool.burst("petals", player.global_position + Vector2(0, -60), {"amount": 18})
			Events.emit_event("canzone")
			if not GameState.flag(str(def.flag)):
				GameState.set_flag(str(def.flag))
				toast.say(Data.text("toast.song"))


## Laboratorio: salta a una tappa del capitolo (imposta i flag e la posizione).
func debug_stage(stage: String) -> void:
	var seen: Array = GameState.data["scenes_seen"]
	var steps := {
		"inizio": [[], [], 400.0],
		"lumo": [["risveglio"], [], 1100.0],
		"burrone": [["risveglio", "incontro_volpe"], ["lumo_amico"], 2480.0],
		"guardiano": [["risveglio", "incontro_volpe", "bosco_sbiadito"], ["lumo_amico"], 3780.0],
	}
	var st: Array = steps.get(stage, steps.inizio)
	for sid in st[0]:
		if not seen.has(sid):
			seen.append(sid)
	for f in st[1]:
		GameState.set_flag(f)
	Quests.start("capitolo1")
	for ev in ["lumo_amico", "bosco_sbiadito_visto"]:
		if (stage == "burrone" and ev == "lumo_amico") or stage == "guardiano":
			Events.emit_event(ev)
	if GameState.flag("lumo_amico"):
		lumo.join()
	var x: float = st[2]
	await SceneRouter.fade_out(0.3)
	player.place(Vector2(x, builder.ground_y(x) - 4.0))
	lumo.global_position = Vector2(x - 70.0, builder.ground_y(x - 70.0))
	camera.snap()
	await SceneRouter.fade_in(0.4)
