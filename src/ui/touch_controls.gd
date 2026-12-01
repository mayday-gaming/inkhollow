class_name TouchControls
extends CanvasLayer
## Comandi touch semitrasparenti: compaiono solo su dispositivi touch
## e si dissolvono nei momenti cinematografici.

const ART := "res://assets/art/ui/"

var _root: Node2D
var _faded := false
var _tween: Tween
var _gated: Dictionary = {}   # pulsante -> flag che lo fa comparire


func _ready() -> void:
	layer = 30
	_root = Node2D.new()
	add_child(_root)
	_button("touch_left", Vector2(40, 540), "move_left")
	_button("touch_right", Vector2(200, 540), "move_right")
	_button("touch_up", Vector2(940, 560), "move_up", 0.75)
	_button("touch_jump", Vector2(1080, 520), "jump")
	_button("touch_pause", Vector2(1180, 24), "pause")
	_button("touch_interact", Vector2(950, 410), "interact", 0.62)
	_gated[_button("touch_paw", Vector2(1110, 380), "companion", 0.62)] = "lumo_amico"
	_gated[_button("touch_song", Vector2(800, 560), "song", 0.62)] = "ocarina"
	_refresh_gates()
	Events.fired.connect(func(e: String, _d: Dictionary) -> void:
		if e == "flag":
			_refresh_gates())
	visible = DisplayServer.is_touchscreen_available()
	InputHub.device_changed.connect(_on_device)


## Zampa e ocarina compaiono solo quando Tilde ha davvero un amico e una canzone.
func _refresh_gates() -> void:
	for b: TouchScreenButton in _gated:
		b.visible = bool(GameState.flag(_gated[b]))


func _button(tex: String, pos: Vector2, action: String, s := 1.0) -> TouchScreenButton:
	var b := TouchScreenButton.new()
	b.texture_normal = load(ART + tex + ".png")
	b.position = pos
	b.scale = Vector2.ONE * s
	b.action = action
	b.passby_press = action.begins_with("move_")
	var circle := CircleShape2D.new()
	circle.radius = b.texture_normal.get_width() * 0.5
	b.shape = circle
	b.shape_centered = true
	_root.add_child(b)
	return b


func _on_device(device: String) -> void:
	if device == "touch":
		visible = true


func set_faded(faded: bool) -> void:
	if faded == _faded:
		return
	_faded = faded
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_root, "modulate:a", 0.0 if faded else 1.0, 0.6)
