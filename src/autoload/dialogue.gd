extends CanvasLayer
## Dialoghi: riquadro in basso con ritratto, nome, testo a macchina da scrivere e una
## voce "bla-bla" intonata per ogni personaggio. Supporta scelte e varianti.
## I dialoghi vivono in data/dialogues/*.json, i personaggi in data/characters.json.

signal advanced
signal chosen(index: int)

const CHARS_PER_SECOND := 42.0

var active := false
var characters: Dictionary = {}
var dialogues: Dictionary = {}

var _panel: PanelContainer
var _portrait: TextureRect
var _name: Label
var _text: RichTextLabel
var _more: Label
var _choices: VBoxContainer
var _typing := false
var _waiting := false
var _skip_all := false
var _time := 0.0


func _ready() -> void:
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS
	characters = Data.load_json("res://data/characters.json")
	for f in ["primalba"]:
		var d: Dictionary = Data.load_json("res://data/dialogues/%s.json" % f)
		dialogues.merge(d)
	_build()
	visible = false


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.position = Vector2(150, 520)
	_panel.custom_minimum_size = Vector2(980, 170)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.07, 0.13, 0.86)
	sb.set_corner_radius_all(22)
	sb.border_color = Color(1, 0.85, 0.65, 0.28)
	sb.set_border_width_all(2)
	sb.content_margin_left = 22
	sb.content_margin_right = 26
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	_panel.add_child(row)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(120, 120)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_portrait)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	row.add_child(col)
	_name = Label.new()
	_name.add_theme_font_override("font", UiTheme.serif(700))
	_name.add_theme_font_size_override("font_size", 30)
	col.add_child(_name)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.custom_minimum_size = Vector2(780, 84)
	_text.add_theme_font_override("normal_font", UiTheme.sans(600))
	_text.add_theme_font_size_override("normal_font_size", 25)
	_text.add_theme_color_override("default_color", Color("#fff3e6"))
	col.add_child(_text)
	_more = Label.new()
	_more.text = "▾"
	_more.position = Vector2(1090, 650)
	_more.add_theme_font_size_override("font_size", 28)
	add_child(_more)
	_choices = VBoxContainer.new()
	_choices.position = Vector2(700, 300)
	_choices.custom_minimum_size = Vector2(430, 0)
	_choices.alignment = BoxContainer.ALIGNMENT_END
	_choices.add_theme_constant_override("separation", 6)
	add_child(_choices)


func _process(delta: float) -> void:
	_time += delta
	_more.visible = _waiting
	_more.position.y = 650.0 + sin(_time * 5.0) * 3.0


## Esegue un dialogo per id: righe (con varianti), scelte, azioni finali.
func run(id: String) -> void:
	var d: Dictionary = dialogues.get(id, {})
	if d.is_empty():
		push_error("Dialogue: dialogo inesistente %s" % id)
		return
	var lines: Array = d.get("lines", [])
	for v in d.get("variants", []):
		if Conditions.check(v.get("when", {})):
			lines = v.lines
	for l in lines:
		await line(str(l.who), str(l.text))
	var then: Array = d.get("then", [])
	var choices: Array = d.get("choices", [])
	if not choices.is_empty():
		var texts: Array[String] = []
		for c in choices:
			texts.append(str(c.text))
		var idx := await choose(texts)
		var c: Dictionary = choices[idx]
		if c.has("then"):
			await Cinema.run_steps(c.then)
		if c.has("next"):
			await run(str(c.next))
			return
	close()
	if not then.is_empty():
		await Cinema.run_steps(then)


## Chi sta parlando adesso e quando è uscita l'ultima sillaba: le marionette
## muovono la bocca a tempo.
var speaker := ""
var blip_msec := 0


func is_speaking(who: String) -> bool:
	return active and _typing and speaker == who


## Una sola battuta. Ritorna quando il giocatore la fa avanzare.
func line(who: String, text: String) -> void:
	var ch: Dictionary = characters.get(who, {})
	speaker = who
	active = true
	visible = true
	_skip_all = false
	_name.text = str(ch.get("name", who.capitalize()))
	_name.add_theme_color_override("font_color", Color(ch.get("color", "#ffe2b0")))
	_portrait.texture = load(ch.portrait) if ch.has("portrait") else null
	_portrait.visible = _portrait.texture != null
	_text.text = Narrator.format(text)
	_text.visible_characters = 0
	_typing = true
	_waiting = false
	var total := _text.get_total_character_count()
	var shown := 0.0
	var voice := "voice_" + str(ch.get("voice", "tilde"))
	var base_pitch := float(ch.get("pitch", 1.0))
	var last_blip := -10
	while _typing and not Cinema.skipping:
		shown += get_process_delta_time() * CHARS_PER_SECOND * float(Settings.get_value("text_speed"))
		var n := int(shown)
		if n != _text.visible_characters:
			_text.visible_characters = n
			var c := _text.get_parsed_text().substr(clampi(n - 1, 0, total), 1)
			if n - last_blip >= 2 and c.strip_edges() != "" and not c in [".", ",", "!", "?", "…"]:
				last_blip = n
				blip_msec = Time.get_ticks_msec()
				AudioDirector.sfx(voice, Vector2.ZERO, {"volume": -11.0, "pitch": base_pitch * randf_range(0.9, 1.12)})
		if n >= total:
			_typing = false
		await get_tree().process_frame
	_text.visible_characters = -1
	if Cinema.skipping:
		return
	_waiting = true
	await advanced
	_waiting = false


## Mostra le scelte e ritorna l'indice scelto.
func choose(options: Array[String]) -> int:
	active = true
	visible = true
	_waiting = false
	if Cinema.skipping:
		return 0
	for c in _choices.get_children():
		c.queue_free()
	var first: Button
	for i in options.size():
		var b := Button.new()
		b.text = options[i]
		b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.add_theme_font_override("font", UiTheme.serif_italic(600))
		b.add_theme_font_size_override("font_size", 32)
		b.mouse_entered.connect(b.grab_focus)
		b.pressed.connect(func() -> void: chosen.emit(i))
		_choices.add_child(b)
		if first == null:
			first = b
	first.grab_focus()
	var idx: int = await chosen
	for c in _choices.get_children():
		c.queue_free()
	AudioDirector.sfx("page_turn", Vector2.ZERO, {"volume": -14.0})
	return idx


func close() -> void:
	visible = false
	active = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _choices.get_child_count() > 0:
		return
	var press: bool = event.is_action_pressed("jump") or event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") \
		or (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if not press:
		return
	get_viewport().set_input_as_handled()
	if _typing:
		_typing = false
	elif _waiting:
		advanced.emit()
