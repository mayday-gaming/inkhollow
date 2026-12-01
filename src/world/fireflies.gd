class_name Fireflies
extends Node2D
## Lucciole del ruscello: compaiono al buio e vagano pigre sull'acqua.
## Sorpresa (una volta sola per partita): se di notte ti fermi qui per un po',
## le lucciole si radunano e disegnano una volpe seduta, che muove la coda e ti
## guarda, prima di sciogliersi di nuovo nel buio.

const SURPRISE_ID := "volpe_di_lucciole"
const COUNT := 28
# Profilo di una volpe seduta (origine ai piedi): i primi 25 punti sono il contorno,
# percorso in ordine, poi l'occhio e due punti interni.
const FOX := [
	Vector2(12, 0), Vector2(14, -20), Vector2(18, -36), Vector2(28, -44), Vector2(37, -50),
	Vector2(25, -57), Vector2(21, -71), Vector2(14, -62), Vector2(8, -77), Vector2(2, -62),
	Vector2(-4, -44), Vector2(-14, -36), Vector2(-24, -24), Vector2(-30, -10), Vector2(-38, -4),
	Vector2(-52, -10), Vector2(-60, -22), Vector2(-58, -36), Vector2(-48, -42), Vector2(-42, -32),
	Vector2(-34, -18), Vector2(-26, 0), Vector2(-14, 0), Vector2(-2, 0), Vector2(6, 0),
	Vector2(17, -54), Vector2(-8, -20), Vector2(4, -26)]
const OUTLINE := 25
const EYE_INDEX := 25
const TAIL := [15, 16, 17, 18, 19]
const SCALE := 2.6

var zone := Rect2()
var world: World
var _bugs: Array[Dictionary] = []
var _time := 0.0
var _vis := 0.0
var _forming := 0.0          # 0 sciame, 1 volpe
var _playing := false
var _fox_center := Vector2.ZERO


func setup(def: Dictionary, p_world: World) -> void:
	world = p_world
	zone = Rect2(float(def.from), float(def.top), float(def.to) - float(def.from), float(def.bottom) - float(def.top))
	z_index = 7
	var tex: Texture2D = load("res://assets/art/fx/glow.png")
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for i in COUNT:
		var s := Sprite2D.new()
		s.texture = tex
		s.material = add
		s.scale = Vector2.ONE * randf_range(0.05, 0.08)
		s.modulate = Color(0.95, 1.0, 0.55, 0.0)
		add_child(s)
		var home := zone.position + Vector2(randf() * zone.size.x, randf() * zone.size.y)
		s.position = home
		_bugs.append({"sprite": s, "pos": home, "phase": randf() * TAU, "speed": randf_range(0.3, 0.8)})


func _process(delta: float) -> void:
	_time += delta
	var night := clampf((float(TimeOfDay.sample().stars) - 0.3) / 0.5, 0.0, 1.0) * (1.0 - Weather.rain_amount())
	_vis = move_toward(_vis, night, delta * 0.3)
	visible = _vis > 0.01
	if not visible:
		return
	_check_surprise()
	for i in _bugs.size():
		var b: Dictionary = _bugs[i]
		var t: float = _time * b.speed + b.phase
		var wander: Vector2 = b.pos + Vector2(sin(t) * 40.0 + sin(t * 2.3) * 12.0, cos(t * 0.8) * 18.0)
		var target := wander
		if _forming > 0.0:
			var p: Vector2 = FOX[i % FOX.size()] * SCALE
			if i in TAIL:
				p += Vector2(0, sin(_time * 2.5 + i * 0.4) * 5.0 * (float(TAIL.find(i)) / TAIL.size()))
			target = wander.lerp(_fox_center + p, _forming)
		var s: Sprite2D = b.sprite
		s.position = s.position.lerp(target, 1.0 - exp(-4.0 * delta))
		var blink := 0.55 + 0.45 * sin(_time * (1.5 + b.speed * 2.0) + b.phase * 3.0)
		var eye_boost := 1.0
		if _forming > 0.8 and i == EYE_INDEX:
			blink = 1.0 if fmod(_time, 3.0) > 0.15 else 0.1  # la volpe sbatte l'occhio
			eye_boost = 1.6
		s.modulate.a = _vis * lerpf(blink, 1.0, _forming * 0.7) * 0.9
		s.scale = Vector2.ONE * (0.065 * eye_boost * (1.0 + _forming * 0.4))
	queue_redraw()


## Mentre la volpe prende forma, fili di luce uniscono le lucciole come una costellazione.
func _draw() -> void:
	if _forming < 0.05:
		return
	var a := clampf((_forming - 0.4) / 0.6, 0.0, 1.0) * _vis * 0.55
	var col := Color(0.95, 1.0, 0.6, a)
	for i in OUTLINE:
		var p1: Vector2 = _bugs[i].sprite.position
		var p2: Vector2 = _bugs[(i + 1) % OUTLINE].sprite.position
		draw_line(p1, p2, col, 1.6, true)


func _check_surprise() -> void:
	if _playing or GameState.has_seen(SURPRISE_ID) or _vis < 0.8:
		return
	var p := world.player
	if zone.grow(80).has_point(p.global_position + Vector2(0, -40)) and p.idle_time > 2.5:
		_play()


func _play() -> void:
	_playing = true
	SurpriseDirector.note(SURPRISE_ID, "peak")
	_fox_center = Vector2(zone.get_center().x + 60.0, zone.end.y - 30.0)
	var p := world.player
	p.controls_enabled = false
	world.letterbox.show_bars(1.0)
	world.set_ui_hidden(SURPRISE_ID, true)
	world.camera.push_override(SURPRISE_ID, {"focus": _fox_center + Vector2(-60, -40), "focus_weight": 0.55, "zoom": 1.12, "speed": 0.5, "handheld": 0.5})
	AudioDirector.panorama = true
	var t := create_tween()
	t.tween_property(self, "_forming", 1.0, 3.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for i in 4:
		t.tween_callback(AudioDirector.note.bind(["do6", "mi6", "sol6", "do7"][i], -6.0))
		t.tween_interval(0.55)
	t.tween_interval(3.0)
	t.tween_property(self, "_forming", 0.0, 2.2).set_trans(Tween.TRANS_SINE)
	t.tween_callback(_finish)


func _finish() -> void:
	GameState.mark_seen(SURPRISE_ID)
	world.camera.pop_override(SURPRISE_ID)
	world.letterbox.hide_bars(1.0)
	world.set_ui_hidden(SURPRISE_ID, false)
	world.player.controls_enabled = true
	AudioDirector.panorama = false
	_playing = false
