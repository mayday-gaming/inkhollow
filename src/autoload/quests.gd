extends CanvasLayer
## Imprese (quest) definite in data/quests/: passi che si completano con eventi, flag
## o contatori. Ogni avanzamento si annuncia con una piccola nota in alto a sinistra.

var defs: Dictionary = {}
var _note: VBoxContainer
var _head: Label
var _body: Label
var _tween: Tween


func _ready() -> void:
	layer = 26
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id in Data.load_json("res://data/quests/index.json"):
		defs[str(id)] = Data.load_json("res://data/quests/%s.json" % id)
	Events.fired.connect(_on_event)
	_note = VBoxContainer.new()
	_note.position = Vector2(40, 150)
	_note.modulate.a = 0.0
	add_child(_note)
	_head = Label.new()
	_head.add_theme_font_override("font", UiTheme.serif_italic(600))
	_head.add_theme_font_size_override("font_size", 24)
	_head.add_theme_color_override("font_color", UiTheme.ACCENT)
	_note.add_child(_head)
	_body = Label.new()
	_body.add_theme_font_override("font", UiTheme.serif(600))
	_body.add_theme_font_size_override("font_size", 30)
	_note.add_child(_body)


func _states() -> Dictionary:
	if not GameState.data.has("quests"):
		GameState.data["quests"] = {}
	return GameState.data["quests"]


func is_active(id: String) -> bool:
	var s: Dictionary = _states().get(id, {})
	return not s.is_empty() and not s.get("done", false)


func is_done(id: String) -> bool:
	return bool(_states().get(id, {}).get("done", false))


func start(id: String) -> void:
	if not defs.has(id) or _states().has(id):
		return
	_states()[id] = {"step": 0, "done": false}
	var d: Dictionary = defs[id]
	_announce("Nuova impresa" if d.kind == "main" else "Impresa secondaria", str(d.title))
	_check(id, "")


func current_step_text(id: String) -> String:
	var s: Dictionary = _states().get(id, {})
	if s.is_empty():
		return ""
	var steps: Array = defs[id].steps
	return "" if s.done else str(steps[int(s.step)].text)


## Elenco per la pagina "Imprese" della pausa: [{title, step, done, kind}].
func journal() -> Array:
	var out := []
	for id in _states():
		if defs.has(id):
			var s: Dictionary = _states()[id]
			out.append({"title": defs[id].title, "step": current_step_text(id), "done": s.done, "kind": defs[id].kind})
	return out


func _on_event(event_name: String, _data: Dictionary) -> void:
	for id in _states().keys():
		if is_active(id):
			_check(id, event_name)


func _check(id: String, event_name: String) -> void:
	var s: Dictionary = _states()[id]
	var steps: Array = defs[id].steps
	var advanced := false
	while not s.done and _satisfied(steps[int(s.step)].until, event_name):
		event_name = ""  # un evento fa avanzare al massimo un passo
		s.step = int(s.step) + 1
		advanced = true
		if s.step >= steps.size():
			_complete(id)
			return
	if advanced:
		_announce("Prossimo passo", str(steps[int(s.step)].text))


func _satisfied(until: Dictionary, event_name: String) -> bool:
	if until.has("event"):
		return event_name == str(until.event)
	if until.has("flag"):
		return bool(GameState.flag(str(until.flag)))
	if until.has("counter"):
		return GameState.counter(str(until.counter)) >= int(until.value)
	return false


func _complete(id: String) -> void:
	var s: Dictionary = _states()[id]
	s.done = true
	_announce("Impresa compiuta", str(defs[id].title))
	Events.emit_event("quest_done", {"id": id})
	var steps: Array = defs[id].get("on_complete", [])
	if not steps.is_empty():
		Cinema.run_steps(steps)


func _announce(head: String, body: String) -> void:
	_head.text = head
	_body.text = body
	AudioDirector.sfx("quest", Vector2.ZERO, {"volume": -8.0, "pitch": 1.0})
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_note, "modulate:a", 1.0, 0.6)
	_tween.tween_interval(3.6)
	_tween.tween_property(_note, "modulate:a", 0.0, 1.0)
