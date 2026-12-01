extends CanvasLayer
## Il Narratore: una voce in terza persona che racconta quello che fai.
## Frasi contestuali da data/narrator/it.json, mai ripetute finché ce ne sono di nuove.
## Ogni tanto sbaglia la storia e puoi correggerlo (o lasciar correre).

signal line_done
signal choice_made(index: int)

const CHARS_PER_SECOND := 34.0

var cfg: Dictionary
var speaking := false
var blocking := false          # sta aspettando il giocatore (cutscene o errore da correggere)

var _label: RichTextLabel
var _shade: TextureRect
var _choices: HBoxContainer
var _gen := 0
var _typing := false
var _hold := 0.0
var _last_event := -1000.0
var _cancel := false


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	cfg = Data.load_json("res://data/narrator/%s.json" % Data.language)
	_shade = TextureRect.new()
	_shade.texture = load("res://assets/art/fx/glow.png")
	_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shade.stretch_mode = TextureRect.STRETCH_SCALE
	_shade.position = Vector2(140, -150)
	_shade.size = Vector2(1000, 330)
	_shade.modulate = Color(0.08, 0.04, 0.1, 0.0)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	_label = RichTextLabel.new()
	_label.bbcode_enabled = true
	_label.fit_content = true
	_label.scroll_active = false
	_label.position = Vector2(190, 34)
	_label.size = Vector2(900, 120)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("normal_font", UiTheme.serif_italic(600))
	_label.add_theme_font_size_override("normal_font_size", 31)
	_label.add_theme_color_override("default_color", Color("#fff3e6"))
	_label.add_theme_color_override("font_outline_color", Color(0.12, 0.05, 0.12, 0.75))
	_label.add_theme_constant_override("outline_size", 7)
	_label.modulate.a = 0.0
	add_child(_label)
	_choices = HBoxContainer.new()
	_choices.position = Vector2(240, 150)
	_choices.custom_minimum_size = Vector2(800, 0)
	_choices.alignment = BoxContainer.ALIGNMENT_CENTER
	_choices.add_theme_constant_override("separation", 30)
	add_child(_choices)


## Pronuncia una frase e ritorna quando è stata letta (premere un tasto accelera).
func say(text: String, blocking_mode := true) -> void:
	var gen := _gen
	while speaking:
		await line_done
	if gen != _gen:
		return  # la scena è stata saltata mentre questa frase aspettava il suo turno
	speaking = true
	blocking = blocking_mode
	_cancel = false
	_label.text = "[center]%s[/center]" % format(text)
	_label.visible_characters = 0
	_typing = true
	var t := create_tween()
	t.tween_property(_label, "modulate:a", 1.0, 0.3)
	t.parallel().tween_property(_shade, "modulate:a", 0.55, 0.4)
	var total := _label.get_total_character_count()
	var shown := 0.0
	while _typing and not _cancel:
		shown += get_process_delta_time() * CHARS_PER_SECOND * float(Settings.get_value("text_speed"))
		_label.visible_characters = int(shown)
		if _label.visible_characters >= total:
			_typing = false
		await get_tree().process_frame
	_label.visible_characters = -1
	_hold = 1.4 + total * 0.035
	while _hold > 0.0 and not _cancel:
		_hold -= get_process_delta_time()
		await get_tree().process_frame
	var out := create_tween()
	out.tween_property(_label, "modulate:a", 0.0, 0.35)
	out.parallel().tween_property(_shade, "modulate:a", 0.0, 0.4)
	await out.finished
	speaking = false
	blocking = false
	line_done.emit()


## Come say(), ma senza fermare il gioco e senza attendere.
func say_async(text: String) -> void:
	say(text, false)


## Interrompe la frase in corso (salto della cutscene).
func cancel() -> void:
	_cancel = true
	_gen += 1


## Frase contestuale per un evento: una variante non ancora usata. Rispetta una pausa
## minima tra un commento e l'altro, così il narratore non diventa chiacchierone.
func event(key: String, important := false) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if not important and (now - _last_event < float(cfg.cooldown) or speaking):
		return false
	var text := pick(key)
	if text == "":
		return false
	_last_event = now
	say_async(text)
	return true


func pick(key: String) -> String:
	var variants: Array = cfg.events.get(key, [])
	var valid: Array[int] = []
	for i in variants.size():
		var v: Variant = variants[i]
		if v is Dictionary and not Conditions.check(v.get("when", {})):
			continue
		valid.append(i)
	if valid.is_empty():
		return ""
	var used_all: Dictionary = GameState.data.get("narrator", {}).get("used", {})
	var used: Array = used_all.get(key, [])
	var fresh := valid.filter(func(i: int) -> bool: return not used.has(i))
	if fresh.is_empty():
		var last: int = used[-1] if not used.is_empty() else -1
		used.clear()
		fresh = valid.filter(func(i: int) -> bool: return i != last) if valid.size() > 1 else valid
	var idx: int = fresh[randi() % fresh.size()]
	used.append(idx)
	used_all[key] = used
	if GameState.data.has("narrator"):
		GameState.data["narrator"]["used"] = used_all
	var v: Variant = variants[idx]
	return str(v.text) if v is Dictionary else str(v)


## Il narratore sbaglia: il giocatore può correggerlo o lasciar correre.
func mistake(id: String) -> void:
	var done: Array = GameState.data.get("narrator", {}).get("mistakes", [])
	if done.has(id) or not cfg.mistakes.has(id):
		return
	done.append(id)
	var waited := 0.0
	while speaking and waited < 8.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
	if speaking or Cinema.playing or Dialogue.active:
		done.erase(id)  # riproverà alla prossima occasione
		return
	var m: Dictionary = cfg.mistakes[id]
	var world := World.current
	if world:
		world.player.controls_enabled = false
	await say(str(m.line))
	_label.text = "[center]%s[/center]" % format(str(m.line))
	_label.modulate.a = 1.0
	_shade.modulate.a = 0.55
	var fix := _choice_button(str(m.fix), 0)
	_choice_button(str(m.accept), 1)
	fix.grab_focus()
	blocking = true
	var pick_idx: int = await choice_made
	for c in _choices.get_children():
		c.queue_free()
	_label.modulate.a = 0.0
	_shade.modulate.a = 0.0
	await say(str(m.fix_reply if pick_idx == 0 else m.accept_reply))
	Events.emit_event("narratore_corretto" if pick_idx == 0 else "narratore_assecondato", {"id": id})
	if world:
		world.player.controls_enabled = true


func _choice_button(text: String, idx: int) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", UiTheme.serif_italic(600))
	b.add_theme_font_size_override("font_size", 28)
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(func() -> void: choice_made.emit(idx))
	_choices.add_child(b)
	return b


func format(text: String) -> String:
	var cmd_lumo := "tocca la zampa" if InputHub.last_device == "touch" else ("premi LB" if InputHub.last_device == "pad" else "premi Q")
	var cmd_interact := "tocca la mano" if InputHub.last_device == "touch" else ("premi Y" if InputHub.last_device == "pad" else "premi E")
	var cmd_song := "tocca la nota" if InputHub.last_device == "touch" else ("premi B" if InputHub.last_device == "pad" else "premi R")
	return text.replace("{cmd_song}", cmd_song).replace("{nome}", "Tilde").replace("{lumo}", "Lumo").replace("{cmd_lumo}", cmd_lumo).replace("{cmd_interact}", cmd_interact)


func _unhandled_input(event: InputEvent) -> void:
	if not speaking or not blocking:
		return
	var press: bool = event.is_action_pressed("jump") or event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") \
		or (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if not press:
		return
	get_viewport().set_input_as_handled()
	if _typing:
		_typing = false
	else:
		_hold = 0.0
