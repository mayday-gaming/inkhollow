class_name PauseMenu
extends CanvasLayer
## Pausa: la scena si ferma sotto un velo e la storia "attende".
## Pagine: principale, Opzioni (volumi e accessibilità), Laboratorio (ora e meteo).

var world: World
var _box: VBoxContainer
var _heading: Label
var _sub: Label
var _save_button: Button


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var panel := Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var veil := ColorRect.new()
	veil.color = Color(0.1, 0.05, 0.12, 0.66)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(veil)

	var outer := VBoxContainer.new()
	outer.position = Vector2(100, 40)
	outer.custom_minimum_size = Vector2(1080, 0)
	outer.add_theme_constant_override("separation", 4)
	panel.add_child(outer)
	_heading = Label.new()
	_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_heading.add_theme_font_override("font", UiTheme.serif_italic(600))
	_heading.add_theme_font_size_override("font_size", 56)
	outer.add_child(_heading)
	_sub = Label.new()
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.add_theme_font_override("font", UiTheme.serif_italic(500))
	_sub.add_theme_font_size_override("font_size", 24)
	_sub.modulate.a = 0.75
	outer.add_child(_sub)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 14)
	outer.add_child(spacer)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 4)
	outer.add_child(_box)


func open() -> void:
	visible = true
	get_tree().paused = true
	_show_main()


func close() -> void:
	visible = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		close()


func _page(heading: String, sub := "") -> void:
	_heading.text = heading
	_sub.text = sub
	_sub.visible = sub != ""
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()


func _show_main() -> void:
	_page(Data.text("pause.heading"))
	var first := MenuFactory.button(_box, Data.text("pause.resume"), close)
	_save_button = MenuFactory.button(_box, Data.text("pause.save"), _save)
	MenuFactory.button(_box, Data.text("pause.journal"), _show_journal)
	MenuFactory.button(_box, Data.text("pause.map"), _show_map)
	MenuFactory.button(_box, Data.text("pause.options"), _show_options)
	MenuFactory.button(_box, Data.text("pause.lab"), _show_lab)
	MenuFactory.button(_box, Data.text("pause.to_title"), _to_title)
	first.grab_focus()


func _show_map() -> void:
	_page(Data.text("pause.map"))
	var map := MapPage.new()
	map.current = world.area_id
	map.travel_requested.connect(func(area: String) -> void:
		close()
		world.travel(area, "map"))
	_box.add_child(map)
	var back := MenuFactory.button(_box, Data.text("pause.back"), _show_main)
	back.grab_focus()


func _show_journal() -> void:
	_page(Data.text("pause.journal"))
	var entries: Array = Quests.journal()
	if entries.is_empty():
		_caption(Data.text("pause.journal_empty"))
	for e in entries:
		var head := Label.new()
		head.text = "%s  ·  %s" % [e.title, Data.text("pause.done") if e.done else Data.text("pause.main" if e.kind == "main" else "pause.side")]
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.add_theme_font_override("font", UiTheme.serif(700))
		head.add_theme_font_size_override("font_size", 30)
		head.modulate.a = 0.55 if e.done else 1.0
		_box.add_child(head)
		if not e.done:
			_caption(str(e.step))
	var back := MenuFactory.button(_box, Data.text("pause.back"), _show_main)
	back.grab_focus()


func _caption(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", UiTheme.serif_italic(500))
	l.add_theme_font_size_override("font_size", 24)
	l.modulate.a = 0.85
	_box.add_child(l)


func _show_options() -> void:
	_page(Data.text("options.title"))
	var first := MenuFactory.slider(_box, Data.text("options.music"), "music_volume")
	MenuFactory.slider(_box, Data.text("options.sfx"), "sfx_volume")
	MenuFactory.toggle(_box, Data.text("options.reduce_motion"), "reduce_motion")
	MenuFactory.toggle(_box, Data.text("options.fullscreen"), "fullscreen")
	MenuFactory.button(_box, Data.text("pause.back"), _show_main)
	first.grab_focus()


func _show_lab() -> void:
	_page(Data.text("lab.heading"), Data.text("lab.subtitle"))
	var times: Dictionary = Data.load_json("res://data/text/it/ui.json").lab.times
	var names: Dictionary = Data.load_json("res://data/text/it/ui.json").lab.time_names
	var time_items := []
	for k in times:
		time_items.append([times[k], names[k]])
	var first: Array[Button] = MenuFactory.chips(_box, Data.text("lab.time"), time_items, _pick_time)
	var weathers: Dictionary = Data.load_json("res://data/text/it/ui.json").lab.weathers
	var weather_items := []
	for k in Weather.KINDS:
		weather_items.append([k, weathers[k]])
	MenuFactory.chips(_box, Data.text("lab.weather"), weather_items, _pick_weather)
	var stage_names: Dictionary = Data.load_json("res://data/text/it/ui.json").lab.stage_names
	var stage_items := []
	for k in stage_names:
		stage_items.append([k, stage_names[k]])
	MenuFactory.chips(_box, Data.text("lab.stages"), stage_items, _pick_stage)
	var fast := CheckButton.new()
	fast.text = Data.text("lab.speed")
	fast.alignment = HORIZONTAL_ALIGNMENT_CENTER
	fast.button_pressed = TimeOfDay.speed > 1.0
	fast.toggled.connect(func(on: bool) -> void: TimeOfDay.speed = 12.0 if on else 1.0)
	_box.add_child(fast)
	MenuFactory.button(_box, Data.text("pause.back"), _show_main)
	first[0].grab_focus()


func _pick_time(t: float) -> void:
	TimeOfDay.set_time(t)


func _pick_stage(stage: String) -> void:
	close()
	world.debug_stage(stage)


func _pick_weather(k: String) -> void:
	Weather.force(k, true)
	if k == "clear":
		Weather.wetness = 0.0
		Weather.cold = 0.0


func _save() -> void:
	world.save_now(false)
	_save_button.text = Data.text("pause.saved")


func _to_title() -> void:
	world.save_now(false)
	SceneRouter.goto("res://scenes/title/title.tscn")
