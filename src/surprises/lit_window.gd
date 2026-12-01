class_name LitWindowSurprise
extends Node
## Sorpresa "La finestra accesa".
## Fermandosi al belvedere, la camera si allontana; nel castello sull'isola più lontana
## si accende una finestrella e un uccellino di carta vola attraverso tutti i livelli
## di profondità fino a passare davanti alla camera. Succede una volta sola; da quel
## momento la finestra resta accesa per sempre. Saltabile premendo salto.

var id := "finestra_accesa"
var running := false
var world: World
var _window: Node2D
var _tween: Tween
var _bird: PaperBird


func setup(p_world: World, def: Dictionary) -> void:
	world = p_world
	id = str(def.get("id", id))
	set_process_unhandled_input(true)
	_window = _make_window()
	world.parallax.attach(str(def.layer), _window, Vector2(def.window[0], def.window[1]))
	_window.modulate.a = 1.0 if seen() else 0.0


func seen() -> bool:
	return GameState.has_seen(id)


func play() -> void:
	running = true
	SurpriseDirector.note(id, "peak")
	world.player.controls_enabled = false
	world.letterbox.show_bars(1.2)
	world.camera.push_override(id, {"zoom": 0.78, "offset": Vector2(-60, -190), "speed": 0.32, "handheld": 0.5})
	_tween = create_tween()
	_tween.tween_interval(3.4)
	_tween.tween_callback(_light_window)
	_tween.tween_interval(2.4)
	_tween.tween_callback(_release_bird)
	_tween.tween_interval(7.2)
	_tween.tween_callback(_finish)


func _light_window() -> void:
	var t := create_tween()
	t.tween_property(_window, "modulate:a", 0.7, 0.25)
	t.tween_property(_window, "modulate:a", 0.15, 0.2)
	t.tween_property(_window, "modulate:a", 0.85, 0.35)
	t.tween_property(_window, "modulate:a", 0.55, 0.25)
	t.tween_property(_window, "modulate:a", 1.0, 0.8).set_trans(Tween.TRANS_SINE)


func _release_bird() -> void:
	_bird = PaperBird.new()
	world.fx_layer.add_child(_bird)
	_bird.fly(_window.get_global_transform_with_canvas().origin, 6.8)


func _finish() -> void:
	if not running:
		return
	running = false
	GameState.mark_seen(id)
	SaveSystem.autosave()
	world.camera.pop_override(id)
	world.camera.push_override("panorama", {"zoom": 0.84, "offset": Vector2(0, -90), "speed": 0.35, "handheld": 0.6})
	world.letterbox.hide_bars(1.2)
	world.player.controls_enabled = true


func _unhandled_input(event: InputEvent) -> void:
	if running and event.is_action_pressed("jump"):
		get_viewport().set_input_as_handled()
		if _tween:
			_tween.kill()
		_window.modulate.a = 1.0
		if is_instance_valid(_bird):
			_bird.queue_free()
		_finish()


func _make_window() -> Node2D:
	var n := Node2D.new()
	var pane := ColorRect.new()
	pane.color = Color("#ffd27a")
	pane.size = Vector2(5, 8)
	pane.position = Vector2(-2.5, -4)
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.add_child(pane)
	var glow := Sprite2D.new()
	glow.texture = load("res://assets/art/fx/glow.png")
	glow.scale = Vector2.ONE * 0.22
	glow.modulate = Color(1.0, 0.8, 0.45, 0.9)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = add
	n.add_child(glow)
	return n
