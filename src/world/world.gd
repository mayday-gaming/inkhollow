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

	var sky := PaintedSky.new()
	add_child(sky)
	sky.build(area_def.sky, str(area_def.art))

	parallax = ParallaxRig.new()
	parallax.z_index = 0
	add_child(parallax)
	parallax.build(area_def.parallax, str(area_def.art), float(area_def.camera.rest_y))

	var level := Node2D.new()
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

	_place_player_from_save()
	camera.snap()
	location_title.show_title(Data.text(str(area_def.name_key)), str(area_def.get("subtitle", "")), 1.0)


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

	touch = TouchControls.new()
	add_child(touch)

	pause_menu = PauseMenu.new()
	pause_menu.world = self
	add_child(pause_menu)


func _place_player_from_save() -> void:
	var d := GameState.data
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


func _exit_tree() -> void:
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
	if event.is_action_pressed("pause") and not get_tree().paused:
		get_viewport().set_input_as_handled()
		pause_menu.open()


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
			if not GameState.flag(str(def.flag)):
				GameState.set_flag(str(def.flag))
				toast.say(Data.text("toast.song"))
