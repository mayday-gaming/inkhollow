class_name World
extends Node2D
## Scena di gioco: monta l'area dal suo JSON, il protagonista, la camera, la parallasse
## e gli strati di interfaccia. Gestisce pausa, autosave e ripartenze gentili.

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

var _ui_hidden: Dictionary = {}
var _respawning := false


func _ready() -> void:
	current = self
	if not GameState.is_active():
		GameState.new_game(0)  # avvio diretto della scena dall'editor
	area_id = str(GameState.data.get("area", GameState.START_AREA))
	area_def = Data.area(area_id)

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

	_build_screen_layers()
	builder.build_zones(level)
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


func _process(delta: float) -> void:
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
