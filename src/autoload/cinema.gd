extends CanvasLayer
## Motore delle cutscene e direttore cinematografico.
## Ogni scena è un file in data/cutscenes/ con una timeline di azioni (camera, battute,
## narratore, movimenti, animazioni, musica, meteo, effetti...). Le azioni possono avere
## condizioni ("when") per creare varianti, e le scelte saltano a etichette.
## Tutto in tempo reale, senza video: si entra e si esce dal gioco senza stacchi.
## Tenendo premuto Pausa la scena si salta (lo stato finale viene comunque applicato).
## Il direttore evita che le scene-evento arrivino troppo ravvicinate.

signal finished(id: String)

const SKIP_HOLD := 0.8
const EVENT_GAP := 75.0

var playing := false
var current := ""
var skipping := false
var ctx: Object

var _skip_hold := 0.0
var _hint: Label
var _last_end := -1000.0


func _ready() -> void:
	layer = 42
	process_mode = Node.PROCESS_MODE_ALWAYS
	_hint = Label.new()
	_hint.text = "Tieni premuto per saltare…"
	_hint.position = Vector2(900, 672)
	_hint.size = Vector2(350, 30)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.add_theme_font_override("font", UiTheme.serif_italic(500))
	_hint.add_theme_font_size_override("font_size", 22)
	_hint.modulate.a = 0.0
	add_child(_hint)


## Le scene-evento (non di storia) rispettano una pausa minima tra l'una e l'altra.
func allows_event() -> bool:
	return not playing and _now() - _last_end > EVENT_GAP


func _now() -> float:
	return float(GameState.data.get("play_time", 0.0))


func play(id: String, context: Object = null) -> void:
	if playing:
		return
	var def: Dictionary = Data.load_json("res://data/cutscenes/%s.json" % id)
	if def.is_empty():
		return
	playing = true
	current = id
	skipping = false
	_skip_hold = 0.0
	ctx = context if context != null else World.current
	await run_steps(def.steps)
	_restore()
	var seen: Array = GameState.data.get("scenes_seen", [])
	if not seen.has(id):
		seen.append(id)
	playing = false
	skipping = false
	current = ""
	_last_end = _now()
	_hint.modulate.a = 0.0
	finished.emit(id)


func _restore() -> void:
	Dialogue.close()
	if ctx is World:
		var w: World = ctx
		w.camera.pop_override("cinema")
		w.letterbox.hide_bars(0.6)
		w.player.controls_enabled = true
		w.player.set_pose("none")
		w.set_ui_hidden("cinema", false)
		AudioDirector.panorama = false


func _process(delta: float) -> void:
	if not playing:
		return
	if Input.is_action_pressed("pause") and not skipping:
		_skip_hold += delta
		_hint.modulate.a = clampf(_skip_hold / SKIP_HOLD * 2.0, 0.0, 1.0)
		if _skip_hold >= SKIP_HOLD:
			skipping = true
			Narrator.cancel()
			Dialogue.advanced.emit()
	else:
		_skip_hold = 0.0
		_hint.modulate.a = move_toward(_hint.modulate.a, 0.0, delta * 2.0)


## Esegue una lista di azioni (anche fuori dalle cutscene: dialoghi e quest la usano).
func run_steps(steps: Array) -> void:
	var labels := {}
	for i in steps.size():
		if steps[i].has("label"):
			labels[str(steps[i].label)] = i
	var i := 0
	while i < steps.size():
		var s: Dictionary = steps[i]
		i += 1
		if s.has("label") or not Conditions.check(s.get("when", {})):
			continue
		var jump: Variant = await _exec(s)
		var next_is_line := i < steps.size() and str(steps[i].get("do", "")) in ["say", "choice"]
		if str(s.get("do", "")) == "say" and not next_is_line:
			Dialogue.close()
		if jump is String and labels.has(jump):
			i = labels[jump]


func _wait(t: float) -> void:
	var left := t
	while left > 0.0 and not skipping:
		left -= get_process_delta_time()
		await get_tree().process_frame


func _exec(s: Dictionary) -> Variant:
	var w: World = ctx as World if ctx is World else World.current
	match str(s.get("do", "")):
		"wait":
			await _wait(float(s.t))
		"lock":
			if w:
				w.player.controls_enabled = false
				w.set_ui_hidden("cinema", true)
		"unlock":
			if w:
				w.player.controls_enabled = true
				w.set_ui_hidden("cinema", false)
		"letterbox":
			if w:
				var t := 0.01 if skipping else float(s.get("t", 0.9))
				if bool(s.on):
					w.letterbox.show_bars(t)
				else:
					w.letterbox.hide_bars(t)
		"camera":
			if w:
				var p := {"zoom": float(s.get("zoom", 1.0)), "speed": 20.0 if skipping else float(s.get("speed", 1.0)),
					"handheld": float(s.get("handheld", 1.0))}
				var off: Array = s.get("offset", [0, 0])
				var target: Variant = s.get("focus", "hero")
				if target is Array:
					p.focus = Vector2(target[0], target[1]) + Vector2(off[0], off[1])
				else:
					p.focus_node = actor(str(target))
					p.focus_offset = Vector2(off[0], off[1])
				p.focus_weight = float(s.get("focus_weight", 1.0))
				w.camera.push_override("cinema", p)
		"camera_release":
			if w:
				w.camera.pop_override("cinema")
		"shake":
			if w:
				w.camera.shake(float(s.amount))
		"narrate":
			var text: String = Narrator.pick(str(s.event)) if s.has("event") else str(s.text)
			if skipping:
				pass
			elif bool(s.get("wait", true)):
				await Narrator.say(text)
			else:
				Narrator.say_async(text)
		"say":
			if not skipping:
				await Dialogue.line(str(s.who), str(s.text))
		"choice":
			var texts: Array[String] = []
			for o in s.options:
				texts.append(str(o.text))
			var idx := await Dialogue.choose(texts)
			Dialogue.close()
			return str(s.options[idx].get("goto", ""))
		"move":
			await _move(s)
		"anim":
			var a := actor(str(s.who))
			if a and a.has_method("play_anim"):
				a.play_anim(str(s.name))
			elif a is Player:
				(a as Player).set_pose(str(s.name))
		"emote":
			var a := actor(str(s.who))
			if a:
				EmoteBubble.pop(a, str(s.icon))
		"sfx":
			AudioDirector.sfx(str(s.name), Vector2.ZERO, {"volume": float(s.get("volume", -4.0)), "pitch": float(s.get("pitch", 1.0))})
		"note":
			AudioDirector.note(str(s.name))
		"music":
			AudioDirector.panorama = bool(s.get("panorama", false))
		"weather":
			Weather.force(str(s.kind), true)
		"time":
			TimeOfDay.set_time(float(s.t))
		"flag":
			GameState.set_flag(str(s.name), s.get("value", true))
		"event":
			Events.emit_event(str(s.name), s.get("data", {}))
		"quest":
			Quests.start(str(s.start))
		"give_note":
			if w:
				w.give_note(str(s.id))
		"fx":
			var at: Variant = s.get("at", "hero")
			var pos := Vector2(at[0], at[1]) if at is Array else (actor(str(at)).global_position + Vector2(0, -50) if actor(str(at)) else Vector2.ZERO)
			var opts := {"amount": int(s.get("amount", 10))}
			if s.has("color"):
				opts.color = Color(s.color)
			FxPool.burst(str(s.type), pos, opts)
		"title":
			if w:
				w.location_title.show_title(Data.text(str(w.area_def.name_key)), str(w.area_def.get("subtitle", "")), 0.2)
		"chapter_title":
			if ctx.has_method("chapter_title"):
				await ctx.chapter_title(str(s.text), str(s.get("sub", "")))
		"call":
			var args: Array = s.get("args", [])
			if ctx.has_method(str(s.method)):
				if bool(s.get("wait", false)):
					await ctx.callv(str(s.method), args)
				else:
					ctx.callv(str(s.method), args)
		_:
			push_warning("Cinema: azione sconosciuta %s" % s.get("do", "?"))
	return null


func _move(s: Dictionary) -> void:
	var a := actor(str(s.who))
	if a == null:
		return
	var to: Variant = s.to
	var x: float
	if to is String and "+" in to:
		var parts: PackedStringArray = (to as String).split("+")
		x = actor(parts[0]).global_position.x + float(parts[1])
	elif to is String and "-" in to:
		var parts: PackedStringArray = (to as String).split("-")
		x = actor(parts[0]).global_position.x - float(parts[1])
	else:
		x = float(to)
	var wait := bool(s.get("wait", false))
	if a is Player:
		var p: Player = a
		if skipping:
			p.place(Vector2(x, p.global_position.y - 10))
			return
		p.auto_walk(x)
		if wait:
			while p.auto_walking():
				await get_tree().process_frame
	elif a.has_method("scripted_move"):
		a.scripted_move(x, float(s.get("speed", 160.0)), skipping)
		if wait and not skipping:
			while a.is_moving():
				await get_tree().process_frame


func actor(id: String) -> Node2D:
	if ctx == null:
		return null
	if ctx.has_method("actor"):
		return ctx.actor(id)
	return null
