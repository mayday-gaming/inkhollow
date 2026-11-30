class_name PauseMenu
extends CanvasLayer
## Pausa: la scena si ferma sotto un velo e la storia "attende".

var world: World
var _panel: Control
var _first: Button
var _save_button: Button


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_panel)
	var veil := ColorRect.new()
	veil.color = Color(0.1, 0.05, 0.12, 0.62)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(veil)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(620, 0)
	box.position = Vector2(330, 150)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	_panel.add_child(box)

	var heading := Label.new()
	heading.text = Data.text("pause.heading")
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_override("font", UiTheme.serif_italic(600))
	heading.add_theme_font_size_override("font_size", 56)
	box.add_child(heading)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 18)
	box.add_child(spacer)

	_first = MenuFactory.button(box, Data.text("pause.resume"), close)
	_save_button = MenuFactory.button(box, Data.text("pause.save"), _save)
	MenuFactory.toggle(box, Data.text("options.reduce_motion"), "reduce_motion")
	MenuFactory.toggle(box, Data.text("options.fullscreen"), "fullscreen")
	MenuFactory.button(box, Data.text("pause.to_title"), _to_title)


func open() -> void:
	visible = true
	_save_button.text = Data.text("pause.save")
	get_tree().paused = true
	_first.grab_focus()


func close() -> void:
	visible = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		close()


func _save() -> void:
	world.save_now(false)
	_save_button.text = Data.text("pause.saved")


func _to_title() -> void:
	world.save_now(false)
	SceneRouter.goto("res://scenes/title/title.tscn")
