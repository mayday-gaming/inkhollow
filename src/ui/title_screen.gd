extends Node2D
## Copertina: il bosco di Primalba scorre piano alle spalle del titolo.

const WORLD_SCENE := "res://scenes/world/world.tscn"

var _cam: Camera2D
var _menu: VBoxContainer
var _ui: Control


func _ready() -> void:
	var def := Data.area(GameState.START_AREA)
	GameState.slot = -1
	TimeOfDay.running = false
	TimeOfDay.set_time(0.71)
	Weather.force("clear", true)
	Weather.wetness = 0.0
	Weather.cold = 0.0
	Weather.rainbow = 0.0
	AudioDirector.play_theme(GameState.START_AREA, true)
	var art := str(def.art)
	var sky := PaintedSky.new()
	add_child(sky)
	sky.build(def.sky, art)

	_cam = Camera2D.new()
	_cam.global_position = Vector2(900, float(def.camera.rest_y))
	add_child(_cam)
	_cam.make_current()

	var parallax := ParallaxRig.new()
	add_child(parallax)
	parallax.build(def.parallax, art, float(def.camera.rest_y))
	parallax.camera = _cam
	var tod := TimeOfDay.sample()
	parallax.set_atmosphere(tod.haze, tod.haze_amount, Color.WHITE, 0.0)

	var motes := Motes.new()
	motes.camera = _cam
	add_child(motes)

	var vignette_layer := CanvasLayer.new()
	vignette_layer.layer = 5
	var vignette := ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vmat := ShaderMaterial.new()
	vmat.shader = load("res://assets/shaders/vignette.gdshader")
	vmat.set_shader_parameter("intensity", 0.7)
	vignette.material = vmat
	vignette_layer.add_child(vignette)
	add_child(vignette_layer)

	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_ui)

	# Un velo morbido dietro al testo, perché il menu si legga anche sul bosco chiaro.
	var shade := TextureRect.new()
	shade.texture = load("res://assets/art/fx/glow.png")
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.position = Vector2(140, -40)
	shade.size = Vector2(1000, 760)
	shade.modulate = Color(0.12, 0.05, 0.12, 0.62)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(shade)

	var title := _label(Data.text("title.name"), UiTheme.serif(600), 104, Vector2(0, 92))
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color(0.25, 0.1, 0.2, 0.35))
	_label(Data.text("title.tagline"), UiTheme.serif_italic(500), 32, Vector2(0, 218))
	var hint := _label(Data.text("title.hint_touch") if DisplayServer.is_touchscreen_available() else Data.text("title.hint_keys"),
		UiTheme.sans(600), 18, Vector2(0, 662))
	hint.modulate.a = 0.7

	_menu = VBoxContainer.new()
	_menu.custom_minimum_size = Vector2(760, 0)
	_menu.position = Vector2(260, 318)
	_menu.alignment = BoxContainer.ALIGNMENT_BEGIN
	_menu.add_theme_constant_override("separation", 2)
	_ui.add_child(_menu)
	_show_main()

	_ui.modulate.a = 0.0
	create_tween().tween_property(_ui, "modulate:a", 1.0, 1.6).set_delay(0.3)


func _process(delta: float) -> void:
	_cam.global_position.x += 18.0 * delta


func _label(text: String, font: Font, size: int, pos: Vector2) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.position = pos
	l.size = Vector2(1280, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(l)
	return l


func _clear() -> void:
	for c in _menu.get_children():
		_menu.remove_child(c)
		c.queue_free()


func _caption(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", UiTheme.serif_italic(500))
	l.add_theme_font_size_override("font_size", 30)
	_menu.add_child(l)


func _show_main() -> void:
	_clear()
	var first: Button
	var latest := SaveSystem.latest_slot()
	if latest >= 0:
		first = MenuFactory.button(_menu, Data.text("title.continue"), _continue.bind(latest))
	var b := MenuFactory.button(_menu, Data.text("title.new"), _show_slots)
	if first == null:
		first = b
	MenuFactory.button(_menu, Data.text("title.options"), _show_options)
	if not OS.has_feature("web") and not OS.has_feature("mobile"):
		MenuFactory.button(_menu, Data.text("title.quit"), get_tree().quit)
	first.grab_focus()


func _show_slots() -> void:
	_clear()
	_caption(Data.text("title.choose_slot"))
	var first: Button
	for i in SaveSystem.SLOTS:
		var info := SaveSystem.slot_info(i)
		var label := Data.text("title.slot_empty")
		if not info.is_empty():
			label = Data.text("title.slot_used", [Data.text("areas." + str(info.area)), SaveSystem.format_time(info.play_time)])
		var b := MenuFactory.button(_menu, "%d.  %s" % [i + 1, label], _pick_slot.bind(i, not info.is_empty()))
		if first == null:
			first = b
	MenuFactory.button(_menu, Data.text("title.back"), _show_main)
	first.grab_focus()


func _pick_slot(i: int, used: bool) -> void:
	if not used:
		_start_new(i)
		return
	_clear()
	_caption(Data.text("title.overwrite"))
	var no := MenuFactory.button(_menu, Data.text("title.overwrite_no"), _show_slots)
	MenuFactory.button(_menu, Data.text("title.overwrite_yes"), _start_new.bind(i))
	no.grab_focus()


func _show_options() -> void:
	_clear()
	var first := MenuFactory.slider(_menu, Data.text("options.music"), "music_volume")
	MenuFactory.slider(_menu, Data.text("options.sfx"), "sfx_volume")
	MenuFactory.toggle(_menu, Data.text("options.reduce_motion"), "reduce_motion")
	MenuFactory.toggle(_menu, Data.text("options.fullscreen"), "fullscreen")
	MenuFactory.button(_menu, Data.text("title.back"), _show_main)
	first.grab_focus()


func _start_new(i: int) -> void:
	GameState.new_game(i)
	SaveSystem.save_slot(i)
	SceneRouter.goto("res://scenes/prologue/prologue.tscn", 0.8)


func _continue(i: int) -> void:
	var d := SaveSystem.load_slot(i)
	if d.is_empty():
		_show_main()
		return
	GameState.adopt(i, d)
	SceneRouter.goto(WORLD_SCENE, 0.8)
