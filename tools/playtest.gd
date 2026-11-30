extends Node
## Playtest automatico (non esportato): guida il protagonista attraverso le meccaniche,
## stampa lo stato e salva screenshot in /tmp/shots. Fase 2: personaggio, ora, meteo.

var world: World
var t := 0.0
var steps: Array = []
var shot_dir := "/tmp/shots"
var _apex := 99999.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(shot_dir)
	UiTheme.install()
	for i in SaveSystem.SLOTS:
		if FileAccess.file_exists(SaveSystem.slot_path(i)):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveSystem.slot_path(i)))
	SceneRouter.fade_in(0.01)
	var title: Node = load("res://scenes/title/title.tscn").instantiate()
	add_child(title)
	await get_tree().create_timer(2.4).timeout
	await _shot("00_copertina")
	title.queue_free()
	GameState.new_game(2)
	world = load("res://scenes/world/world.tscn").instantiate()
	add_child(world)
	steps = [
		[0.5, "time", 0.70], [0.6, "weather", "clear"],
		[1.0, "shot", "01_tramonto"],
		[1.1, "press", "move_right"], [2.0, "shot", "02_cammina"],
		[2.1, "press", "run"], [3.0, "shot", "03_corsa"],
		[3.1, "press", "move_down"], [3.35, "shot", "04_scivolata"], [3.6, "release", "move_down"],
		[3.7, "release", "move_right"], [3.7, "press", "move_left"], [3.8, "shot", "05_sbandata"],
		[4.1, "release", "move_left"], [4.1, "release", "run"],
		[4.2, "jump"], [4.32, "shot", "06_salto"],
		[5.0, "time", 0.45], [5.0, "place", Vector2(760, 600)], [5.8, "shot", "07_giorno"],
		[6.0, "time", 0.95], [6.0, "place", Vector2(560, 600)], [7.0, "shot", "08_notte_lanterna"],
		[7.2, "place", Vector2(1450, 662)], [11.4, "shot", "09_volpe_forma"], [13.6, "shot", "10_volpe"],
		[19.0, "log", "dopo volpe"],
		[19.2, "time", 0.45], [19.2, "weather", "rain"], [19.3, "place", Vector2(3380, 345)],
		[22.5, "shot", "11_pioggia_fungo"],
		[22.6, "place", Vector2(3480, -40)], [22.6, "hold", "jump"], [22.7, "apex_reset"],
		[22.8, "press", "move_right"], [23.35, "release", "move_right"],
		[24.2, "release", "jump"], [24.3, "log", "dopo fungo"], [24.3, "apex_log"],
		[24.4, "place", Vector2(3640, -160)], [25.0, "log", "nota presa?"], [25.1, "shot", "12_nota"],
		[25.4, "weather", "snow"], [25.5, "place", Vector2(4470, 316)], [28.5, "shot", "13_neve_lago"],
		[28.6, "press", "move_right"], [30.6, "release", "move_right"], [30.7, "log", "attraversato ghiaccio"],
		[30.8, "shot", "14_riva"],
		[31.0, "weather", "clear"], [31.0, "cold", 0.0], [31.0, "weather", "wind"], [31.0, "wind_dir", 1.0],
		[33.0, "place", Vector2(4535, 330)], [33.1, "press", "move_right"], [33.1, "press", "run"],
		[33.35, "hold", "jump"], [34.4, "shot", "15_planata"], [36.2, "release", "jump"],
		[36.2, "release", "move_right"], [36.2, "release", "run"], [36.8, "log", "dopo planata"],
		[37.0, "weather", "fog"], [37.0, "time", 0.30], [37.1, "place", Vector2(2900, 380)],
		[39.5, "press", "move_right"], [39.8, "release", "move_right"], [44.0, "shot", "16_nebbia_amica"],
		[44.2, "weather", "clear"], [44.2, "time", 0.70],
		[44.3, "place", Vector2(1480, 500)], [45.0, "place", Vector2(1380, 430)], [45.7, "place", Vector2(1590, 390)],
		[46.9, "log", "canzone"], [46.9, "shot", "17_canzone"],
		[47.0, "place", Vector2(760, 600)], [69.0, "shot", "18_lettura"],
		[69.2, "pause"], [69.6, "lab"], [70.0, "shot", "19_laboratorio"],
		[70.1, "quit"],
	]


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_dir, name])


func _process(delta: float) -> void:
	if world == null:
		return
	t += delta
	if world.player:
		_apex = minf(_apex, world.player.global_position.y)
	while not steps.is_empty() and t >= steps[0][0]:
		var s: Array = steps.pop_front()
		match s[1]:
			"press":
				Input.action_press(s[2])
			"hold":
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
			"time": TimeOfDay.set_time(s[2])
			"weather": Weather.force(s[2], true)
			"cold": Weather.cold = s[2]
			"wind_dir": Weather.wind_dir = s[2]
			"apex_reset": _apex = 99999.0
			"apex_log": print("   apice raggiunto y=%.0f" % _apex)
			"shot":
				await _shot(s[2])
				_log(s[2])
			"log": _log(s[2])
			"pause": world.pause_menu.open()
			"lab": world.pause_menu._show_lab()
			"quit":
				print("note: ", GameState.data.notes, " visti: ", GameState.data.surprises_seen, " flag: ", GameState.data.flags)
				get_tree().quit()


func _log(label: String) -> void:
	var p := world.player
	print("[%5.2f] %-22s pos=(%.0f,%.0f) vel=(%.0f,%.0f) %s slide=%s skid=%s glide=%s surf=%s tempo=%.2f meteo=%s fps=%d" % [t, label,
		p.global_position.x, p.global_position.y, p.velocity.x, p.velocity.y, Player.State.keys()[p.state],
		p.sliding, p.skidding, p.gliding, p.surface, TimeOfDay.time, Weather.kind, Engine.get_frames_per_second()])
