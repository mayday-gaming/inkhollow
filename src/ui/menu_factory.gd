class_name MenuFactory
extends RefCounted
## Piccoli costruttori di voci di menu coerenti tra copertina e pausa.

static func button(parent: Control, label: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


static func toggle(parent: Control, label: String, setting: String) -> CheckButton:
	var c := CheckButton.new()
	c.text = label
	c.alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.button_pressed = bool(Settings.get_value(setting))
	c.focus_mode = Control.FOCUS_ALL
	c.mouse_entered.connect(c.grab_focus)
	c.toggled.connect(func(on: bool) -> void: Settings.set_value(setting, on))
	parent.add_child(c)
	return c


## Riga "etichetta + cursore" per i volumi (0..1), navigabile anche con frecce e gamepad.
static func slider(parent: Control, label: String, setting: String) -> HSlider:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(190, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.add_theme_font_override("font", UiTheme.serif(600))
	l.add_theme_font_size_override("font_size", 32)
	l.add_theme_color_override("font_color", UiTheme.INK_SOFT)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = float(Settings.get_value(setting))
	s.custom_minimum_size = Vector2(300, 44)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_ALL
	s.mouse_entered.connect(s.grab_focus)
	s.value_changed.connect(func(v: float) -> void: Settings.set_value(setting, v))
	row.add_child(s)
	parent.add_child(row)
	return s


## Riga di pulsanti piccoli affiancati (per il Laboratorio).
static func chips(parent: Control, title: String, items: Array, on_pick: Callable) -> Array[Button]:
	var cap := Label.new()
	cap.text = title
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_theme_font_override("font", UiTheme.serif_italic(500))
	cap.add_theme_font_size_override("font_size", 26)
	parent.add_child(cap)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	var out: Array[Button] = []
	for it in items:
		var b := Button.new()
		b.text = str(it[1])
		b.add_theme_font_size_override("font_size", 28)
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_entered.connect(b.grab_focus)
		b.pressed.connect(on_pick.bind(it[0]))
		row.add_child(b)
		out.append(b)
	return out
