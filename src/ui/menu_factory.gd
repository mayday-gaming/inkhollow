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
