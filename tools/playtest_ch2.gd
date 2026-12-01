extends "res://tools/playtest.gd"
## Playtest automatico del ritorno al Borgo e del capitolo 2 (non esportato).
## Il nodo si sposta sotto la radice, così sopravvive ai viaggi tra le aree.

var driver := false


func _ready() -> void:
	if driver:
		_run()
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	shot_dir = "/tmp/shots2"
	DirAccess.make_dir_recursive_absolute(shot_dir)
	UiTheme.install()
	Settings.values["text_speed"] = 3.0
	for i in SaveSystem.SLOTS:
		if FileAccess.file_exists(SaveSystem.slot_path(i)):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveSystem.slot_path(i)))
	SceneRouter.fade_in(0.01)
	GameState.new_game(2)
	# Stato di fine capitolo 1.
	for f in ["lumo_amico", "pagina_1", "guardiano_visto"]:
		GameState.set_flag(f)
	GameState.data["area"] = "primalba"
	GameState.data["entry"] = "da_borgo"
	call_deferred("_start")


func _start() -> void:
	var d: Node = get_script().new()
	d.set("driver", true)
	d.process_mode = Node.PROCESS_MODE_ALWAYS
	d.set("shot_dir", shot_dir)
	var tree := get_tree()
	tree.root.add_child(d)
	tree.change_scene_to_file("res://scenes/world/world.tscn")


func _world() -> World:
	await _until(func() -> bool: return get_tree().current_scene is World and get_tree().current_scene.is_node_ready(), 20)
	await _wait(0.8)
	world = get_tree().current_scene
	return world


func _travel_to(area: String) -> void:
	var old := get_tree().current_scene
	await _until(func() -> bool: return get_tree().current_scene != old and get_tree().current_scene is World, 15)
	await _world()
	_log("arrivo " + area + " (area=" + world.area_id + ")")


func _walk(dir: String, until_x: float, timeout := 20.0) -> void:
	_press(dir)
	await _until(func() -> bool:
		var x := world.player.global_position.x
		return Cinema.playing or (x >= until_x if dir == "move_right" else x <= until_x), timeout)
	_release(dir)


func _run() -> void:
	await _world()
	TimeOfDay.set_time(0.5)
	Weather.force("clear", true)
	await _shot("primalba_fine_cap1")
	# Verso est: l'uscita per il Borgo.
	await _place(5480)
	_press("move_right")
	await _travel_to("fungaia")
	_release("move_right")
	await _until(func() -> bool: return Cinema.playing, 8)
	await _until(func() -> bool: return _scene_done("borgo_arrivo"), 120, "borgo_arrivo", 3.0)
	await _shot("borgo_dopo")
	print("   pagina_1_nel_libro=", GameState.flag("pagina_1_nel_libro"), " quest=", GameState.data.quests)
	# Al lago.
	await _place(3060)
	_press("move_right")
	await _travel_to("lago")
	_release("move_right")
	await _until(func() -> bool: return _scene_done("lago_arrivo"), 90, "lago_arrivo", 3.0)
	await _place(1100)
	await _talk()
	_log("ondina")
	await _place(2500)
	await _walk("move_right", 2700)
	await _until(func() -> bool: return _scene_done("ocarina"), 90, "ocarina", 3.0)
	print("   ocarina=", GameState.flag("ocarina"))
	# Ninfee: suona dalla riva, poi da ogni ninfea.
	await _place(2780)
	for x in [2950.0, 3120.0, 3290.0, 3460.0, 3630.0]:
		await _tap("song")
		await _wait(0.5)
		var lily: Node = null
		for t in world.song_targets:
			if t.kind == "lily" and absf(t.global_position.x - x) < 5.0:
				lily = t
		world.player.place(Vector2(x, 560))
		world.camera.snap()
		await _wait(0.7)
		if x == 3290.0:
			await _shot("ninfee")
		print("   ninfea x=%.0f attiva=%s -> player y=%.0f on_floor=%s" % [x, lily.active, world.player.global_position.y, world.player.is_on_floor()])
	await _place(3860)
	await _wait(0.5)
	print("   ninfee_attraversate=", GameState.flag("evt_ninfee_attraversate"))
	# Scala di cristallo e campana 1.
	await _place(3940)
	await _tap("song")
	await _wait(1.2)
	await _shot("cristalli")
	print("   cristalli: ", GameState.flag("crystal_s1"), GameState.flag("crystal_s2"), " campana1=", GameState.flag("bell_campana1"))
	await _place(4300)
	await _wait(2.0)
	await _tap("song")
	await _wait(1.0)
	print("   campana1=", GameState.flag("bell_campana1"))
	# Ponte di cristallo e campana 3 (Lumo).
	await _place(4520)
	await _wait(2.0)
	await _tap("song")
	await _wait(1.2)
	print("   ponte: ", GameState.flag("crystal_p1"), GameState.flag("crystal_p2"), GameState.flag("crystal_p3"))
	world.player.place(Vector2(4700, 380))
	world.camera.snap()
	await _wait(1.0)
	world.lumo.global_position = world.player.global_position + Vector2(-40, 0)
	await _wait(0.6)
	await _tap("companion")
	await _until(func() -> bool: return GameState.flag("bell_campana3"), 12, "lumo_campana", 1.0)
	print("   campana3=", GameState.flag("bell_campana3"))
	await _place(5000)
	await _wait(2.0)
	await _tap("song")
	await _until(func() -> bool: return Cinema.playing, 6)
	await _until(func() -> bool: return _scene_done("carpa_luna"), 120, "carpa", 2.0)
	print("   carpa_sveglia=", GameState.flag("carpa_sveglia"), " pos=", world.player.global_position)
	await _shot("isola")
	await _walk("move_right", 6350)
	await _until(func() -> bool: return _scene_done("pagina_2"), 120, "pagina2", 3.0)
	print("   pagina_2=", GameState.flag("pagina_2"))
	# Ritorno al Borgo.
	await _place(6500)
	_press("move_right")
	await _travel_to("fungaia")
	_release("move_right")
	await _place(1250)
	await _until(func() -> bool: return Cinema.playing, 8)
	await _until(func() -> bool: return _scene_done("libro_pagina_2"), 120, "libro2", 3.0)
	await _shot("fine_cap2")
	print("\n== STATO FINALE ==")
	print("quest: ", GameState.data.quests)
	print("scene viste: ", GameState.data.scenes_seen)
	print("note: ", GameState.data.notes)
	print("flag: ", GameState.data.flags.keys())
	get_tree().quit()
