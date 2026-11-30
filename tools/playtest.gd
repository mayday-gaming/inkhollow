extends Node
## Playtest automatico (non esportato): guida il protagonista attraverso le meccaniche
## della Fase 1, stampa lo stato e salva screenshot in /tmp/shots.

var world: World
var t := 0.0
var steps: Array = []
var shot_dir := "/tmp/shots"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(shot_dir)
	UiTheme.install()
	for i in SaveSystem.SLOTS:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveSystem.slot_path(i)))
	SceneRouter.fade_in(0.01)
	var title: Node = load("res://scenes/title/title.tscn").instantiate()
	add_child(title)
	await get_tree().create_timer(2.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot_dir + "/00_copertina.png")
	title.queue_free()
	GameState.new_game(2)
	world = load("res://scenes/world/world.tscn").instantiate()
	add_child(world)
	steps = [
		[0.6, "shot", "01_arrivo"],
		[1.0, "press", "move_right"],
		[2.2, "shot", "02_cammina"],
		[2.3, "press", "run"],
		[3.2, "shot", "03_corsa"],
		[3.4, "jump"],
		[3.55, "shot", "04_salto"],
		[4.4, "release", "run"],
		[4.4, "release", "move_right"],
		[4.5, "place", Vector2(1430, 600)],
		[5.6, "shot", "05_ruscello"],
		[5.7, "place", Vector2(1985, 300)],
		[6.05, "log", "dopo rimbalzo"],
		[6.2, "shot", "06_fungo"],
		[7.6, "place", Vector2(2160, 560)],
		[8.0, "press", "move_right"],
		[8.3, "release", "move_right"],
		[8.4, "press", "move_up"],
		[9.0, "shot", "07_arrampicata"],
		[10.4, "release", "move_up"],
		[10.5, "log", "dopo arrampicata"],
		[10.6, "place", Vector2(2580, 380)],
		[10.7, "press", "move_right"],
		[11.4, "release", "move_right"],
		[11.8, "log", "checkpoint"],
		[12.0, "place", Vector2(4100, 246)],
		[14.0, "shot", "08_seduto"],
		[19.0, "shot", "09_finestra"],
		[22.2, "shot", "10_uccellino"],
		[24.3, "shot", "11_uccellino_vicino"],
		[25.6, "shot", "12_uccellino_davanti"],
		[28.4, "log", "fine sorpresa"],
		[28.5, "shot", "13_panorama"],
		[28.8, "press", "move_left"],
		[29.8, "release", "move_left"],
		[30.8, "shot", "14_ripresa"],
		[30.9, "press", "pause"],
		[31.0, "release", "pause"],
		[31.6, "shot", "15_pausa"],
		[31.7, "quit"],
	]

func _process(delta: float) -> void:
	if world == null:
		return
	t += delta
	while not steps.is_empty() and t >= steps[0][0]:
		var s: Array = steps.pop_front()
		match s[1]:
			"press":
				Input.action_press(s[2])
				var ev := InputEventAction.new()
				ev.action = s[2]
				ev.pressed = true
				Input.parse_input_event(ev)
			"release": Input.action_release(s[2])
			"jump":
				Input.action_press("jump")
				await get_tree().create_timer(0.18).timeout
				Input.action_release("jump")
			"place":
				world.player.place(s[2])
				world.camera.snap()
			"shot":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_dir, s[2]])
				_log(s[2])
			"log": _log(s[2])
			"quit":
				var f := FileAccess.file_exists(SaveSystem.slot_path(2))
				print("SAVE slot 2 exists: ", f, " seen: ", GameState.data.surprises_seen, " checkpoint: ", GameState.data.checkpoint)
				get_tree().quit()

func _log(label: String) -> void:
	var p := world.player
	print("[%5.2f] %-20s pos=(%.0f,%.0f) vel=(%.0f,%.0f) state=%s sit=%s zoom=%.2f fps=%d" % [t, label, p.global_position.x, p.global_position.y, p.velocity.x, p.velocity.y, Player.State.keys()[p.state], p.sitting, world.camera.zoom.x, Engine.get_frames_per_second()])
