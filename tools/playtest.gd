extends Node
## Playtest automatico del capitolo 1 (non esportato). Gioca la storia dall'inizio alla
## fine con input simulati, fa avanzare dialoghi e scelte, scatta screenshot in /tmp/shots
## e alla fine stampa lo stato di quest, flag, note, amicizia e direttore delle sorprese.

var world: World
var shot_dir := "/tmp/shots"
var _n := 0
var _auto := true
var _choice_pref := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(shot_dir)
	UiTheme.install()
	Settings.values["text_speed"] = 3.0
	for i in SaveSystem.SLOTS:
		if FileAccess.file_exists(SaveSystem.slot_path(i)):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveSystem.slot_path(i)))
	SceneRouter.fade_in(0.01)
	GameState.new_game(2)
	world = load("res://scenes/world/world.tscn").instantiate()
	add_child(world)
	_run()


func _process(_delta: float) -> void:
	if not _auto:
		return
	# Fa avanzare dialoghi e sceglie le opzioni come farebbe un giocatore paziente.
	if Dialogue.visible and Dialogue.get("_waiting"):
		Dialogue.advanced.emit()
	if Dialogue._choices.get_child_count() > 0 and Engine.get_process_frames() % 30 == 0:
		var i := mini(_choice_pref, Dialogue._choices.get_child_count() - 1)
		Dialogue.chosen.emit(i)
	if Narrator._choices.get_child_count() > 0 and Engine.get_process_frames() % 30 == 0:
		Narrator.choice_made.emit(0)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	_n += 1
	get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [shot_dir, _n, name])
	_log(name)


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _until(cond: Callable, timeout := 60.0, shots_prefix := "", every := 3.0) -> bool:
	var t := 0.0
	var next_shot := 1.0
	while not cond.call():
		await get_tree().process_frame
		t += get_process_delta_time()
		if shots_prefix != "" and t > next_shot:
			next_shot += every
			await _shot(shots_prefix)
		if t > timeout:
			print("   !! timeout in attesa (", shots_prefix, ")")
			return false
	return true


func _scene_done(id: String) -> bool:
	return (GameState.data.scenes_seen as Array).has(id) and not Cinema.playing


func _press(a: String) -> void:
	Input.action_press(a)
	var ev := InputEventAction.new()
	ev.action = a
	ev.pressed = true
	Input.parse_input_event(ev)


func _release(a: String) -> void:
	Input.action_release(a)
	var ev := InputEventAction.new()
	ev.action = a
	ev.pressed = false
	Input.parse_input_event(ev)


func _tap(a: String) -> void:
	_press(a)
	await _wait(0.12)
	_release(a)


func _talk() -> void:
	await _tap("interact")
	if not await _until(func() -> bool: return Dialogue.active, 4):
		print("   interazione ignorata: cinema=%s dialogo=%s narratore=%s controlli=%s" % [Cinema.playing, Dialogue.active, Narrator.blocking, world.player.controls_enabled])
	await _until(func() -> bool: return not Dialogue.active, 40)
	await _wait(0.5)


func _place(x: float) -> void:
	world.player.place(Vector2(x, world.builder.ground_y(x) - 4.0))
	world.camera.snap()
	await _wait(0.3)


func _run() -> void:
	TimeOfDay.set_time(0.70)
	Weather.force("clear", true)
	await _wait(1.6)
	await _shot("risveglio_inizio")
	await _until(func() -> bool: return _scene_done("risveglio"), 60, "risveglio", 4.0)
	await _shot("dopo_risveglio")

	# Nonna Ghianda, prima volta
	await _place(800)
	_press("move_right")
	await _wait(0.5)
	_release("move_right")
	await _talk()
	_log("nonna_prima")

	# Verso il ruscello: incontro con Lumo
	await _place(1050)
	_press("move_right")
	await _until(func() -> bool: return Cinema.playing, 10)
	_release("move_right")
	_choice_pref = 1
	await _until(func() -> bool: return _scene_done("incontro_volpe"), 90, "incontro", 3.0)
	_choice_pref = 0
	await _wait(1.0)
	await _shot("lumo_amico")

	# Carezza
	await _wait(1.5)
	world.lumo.global_position = world.player.global_position + Vector2(40, 0)
	await _tap("interact")
	await _wait(0.6)
	await _shot("carezza")
	await _wait(1.0)

	# Rimbalzo sul fungo: il narratore sbaglia colore
	world.player.place(Vector2(1985, 300))
	await _until(func() -> bool: return Narrator._choices.get_child_count() > 0 or Narrator.speaking, 6)
	await _wait(0.6)
	await _shot("narratore_sbaglia")
	await _until(func() -> bool: return world.player.controls_enabled and not Narrator.speaking, 20)

	# Pianoro: Bruno e il bosco sbiadito
	await _place(2380)
	await _wait(1.0)
	await _talk()
	_log("bruno")
	_press("move_right")
	await _until(func() -> bool: return Cinema.playing, 10)
	_release("move_right")
	await _until(func() -> bool: return _scene_done("bosco_sbiadito"), 90, "bosco_sbiadito", 3.0)

	# Attraversare il burrone accanto a Lumo
	await _wait(1.0)
	await _shot("burrone_prima")
	var start_respawns := 0
	var t := 0.0
	_press("move_right")
	while world.player.global_position.x < 3060.0 and t < 25.0:
		await _tap("jump")
		await _wait(0.42)
		t += 0.54
		if world.player.global_position.y > 700:
			start_respawns += 1
	_release("move_right")
	await _shot("burrone_dopo")
	print("   burrone attraversato: x=%.0f in %.1fs, cadute=%d" % [world.player.global_position.x, t, start_respawns])

	# Il guardiano
	await _place(3800)
	_press("move_right")
	await _until(func() -> bool: return Cinema.playing, 10)
	_release("move_right")
	await _until(func() -> bool: return _scene_done("guardiano"), 90, "guardiano", 2.5)

	# Tre lanterne: una di Tilde, due di Lumo
	await _place(4100)
	await _tap("interact")
	await _wait(1.0)
	await _shot("lanterna_tilde")
	await _place(3760)
	await _wait(1.0)
	await _tap("companion")
	await _until(func() -> bool: return GameState.flag("braciere_tana"), 12, "lumo_tana", 1.2)
	await _wait(2.5)
	await _place(4180)
	await _wait(1.2)
	await _tap("companion")
	await _until(func() -> bool: return GameState.flag("braciere_ramo"), 12, "lumo_ramo", 1.0)
	await _until(func() -> bool: return Cinema.playing, 8)
	await _until(func() -> bool: return _scene_done("pagina_ritrovata"), 120, "pagina", 2.0)
	await _wait(1.5)
	await _shot("mondo_ricolorato")

	# Quest secondarie
	await _place(840)
	await _wait(0.8)
	await _talk()
	for x in [[1480.0, 500.0], [1380.0, 430.0], [1590.0, 390.0]]:
		world.player.place(Vector2(x[0], x[1]))
		await _wait(0.7)
	await _wait(1.0)
	await _place(840)
	await _wait(0.8)
	await _talk()
	_log("ruscello")
	for p in [Vector2(1880, 300), Vector2(2110, 220), Vector2(5250, 280)]:
		world.player.place(p)
		await _wait(0.6)
	await _place(2400)
	await _wait(0.8)
	await _talk()
	_log("lettere")

	# Le dieci sorprese, una dopo l'altra (forzando le condizioni adatte)
	var setups := {
		"pioggia_petali": [0.45, "clear"], "farfalle_lumo": [0.95, "clear"], "cervo_di_nebbia": [0.3, "fog"],
		"lettera_al_vento": [0.5, "wind"], "balena_di_nuvole": [0.5, "clear"], "stella_desiderio": [0.95, "clear"],
		"lumo_sbadiglia": [0.6, "clear"], "volo_di_gru": [0.45, "clear"], "coniglio_cilindro": [0.5, "clear"],
		"arcobaleno_lumo": [0.5, "clear"]}
	await _place(3400)
	for id in setups:
		TimeOfDay.set_time(setups[id][0])
		Weather.force(setups[id][1], true)
		if id == "arcobaleno_lumo":
			Weather.rainbow = 1.0
		world.lumo.global_position = world.player.global_position + Vector2(-70, 0)
		var ev := {}
		for e in SurpriseDirector.cfg.events:
			if e.id == id:
				ev = e
		var done := [false]
		_play_surprise(ev, done)
		await _wait(2.5 if id != "cervo_di_nebbia" and id != "balena_di_nuvole" else 6.0)
		await _shot("sorpresa_" + id)
		await _until(func() -> bool: return done[0], 30)
	print("   direttore: scelta spontanea con condizioni attuali -> ", SurpriseDirector.choose(true).get("id", "(nessuna, pausa minima)"))

	print("\n== STATO FINALE ==")
	print("quest: ", GameState.data.quests)
	print("note: ", GameState.data.notes)
	print("scene viste: ", GameState.data.scenes_seen)
	print("amicizia: ", GameState.data.companion)
	print("contatori: ", GameState.data.counters)
	print("flag: ", GameState.data.flags.keys())
	print("narratore errori: ", GameState.data.narrator.mistakes)
	get_tree().quit()


func _play_surprise(ev: Dictionary, done: Array) -> void:
	await SurpriseDirector.play(ev)
	done[0] = true


func _log(label: String) -> void:
	var p := world.player
	print("[%6.1f] %-24s pos=(%.0f,%.0f) lumo=(%.0f,%.0f %s) cinema=%s fps=%d" % [float(GameState.data.play_time), label,
		p.global_position.x, p.global_position.y, world.lumo.global_position.x, world.lumo.global_position.y,
		Lumo.State.keys()[world.lumo.state], Cinema.current, Engine.get_frames_per_second()])
