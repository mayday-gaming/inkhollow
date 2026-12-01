class_name LivingCamera
extends Camera2D
## Camera "viva": insegue il personaggio con un leggero ritardo, guarda avanti nella
## direzione di marcia, respira con micro-movimenti da camera a mano e accetta
## richieste di regia (push-in, campo lungo, punti di interesse) tramite override.

var target: Player
var cfg: Dictionary
var limits := Rect2(-100000, -100000, 200000, 200000)
var center := Vector2.ZERO          # centro inquadratura, senza micro-movimenti

var _look := 0.0
var _anchor_y := 0.0
var _zoom := 1.0
var _time := 0.0
var _shake := 0.0
var _overrides: Dictionary = {}
var _order := 0


func _ready() -> void:
	cfg = Data.config("camera")
	process_priority = 10
	ignore_rotation = false
	position_smoothing_enabled = false
	_zoom = float(cfg.zoom)


## params: zoom (float), offset (Vector2), focus (Vector2, globale), focus_weight (0..1),
## speed (velocità di transizione), handheld (moltiplicatore micro-movimenti).
func push_override(id: String, params: Dictionary) -> void:
	_order += 1
	params["_order"] = _order
	_overrides[id] = params


func pop_override(id: String) -> void:
	_overrides.erase(id)


func has_override(id: String) -> bool:
	return _overrides.has(id)


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount * Settings.motion_scale())


func snap() -> void:
	_anchor_y = target.global_position.y
	_look = 0.0
	_zoom = _target_zoom(_active())
	center = _clamp(_desired(_active()))
	_apply(0.0)


func _active() -> Dictionary:
	var best: Dictionary = {}
	for id in _overrides:
		var o: Dictionary = _overrides[id]
		if best.is_empty() or o._order > best._order:
			best = o
	return best


func _target_zoom(o: Dictionary) -> float:
	return float(o.get("zoom", cfg.zoom))


func _desired(o: Dictionary) -> Vector2:
	var off: Vector2 = o.get("offset", Vector2.ZERO)
	var d := Vector2(target.global_position.x + _look, _anchor_y + float(cfg.vertical_offset)) + off
	if o.has("focus_node") and is_instance_valid(o.focus_node):
		var fp: Vector2 = (o.focus_node as Node2D).global_position + o.get("focus_offset", Vector2.ZERO)
		d = d.lerp(fp, float(o.get("focus_weight", 1.0)))
	elif o.has("focus"):
		d = d.lerp(o.focus, float(o.get("focus_weight", 1.0)))
	return d


func _process(delta: float) -> void:
	if target == null:
		return
	_time += delta
	var o := _active()
	var speed_scale := float(o.get("speed", 1.0))

	# Sguardo in avanti, proporzionale alla velocità.
	var vx := target.velocity.x
	var look_goal := float(target.facing) * float(cfg.lookahead) * clampf(absf(vx) / 220.0, 0.0, 1.0)
	_look = lerpf(_look, look_goal, 1.0 - exp(-float(cfg.lookahead_speed) * delta))

	# In verticale si segue il terreno, non ogni salto: la camera si muove solo se si sale
	# molto o si cade sotto il punto d'appoggio.
	var py := target.global_position.y
	var y_rate := float(cfg.follow_y)
	if target.state != Player.State.AIR:
		_anchor_y = lerpf(_anchor_y, py, 1.0 - exp(-8.0 * delta))
	elif py > _anchor_y:
		_anchor_y = py
		y_rate = float(cfg.fall_catchup)
	elif py < _anchor_y - float(cfg.air_band):
		_anchor_y = py + float(cfg.air_band)

	var desired := _clamp(_desired(o))
	center.x = lerpf(center.x, desired.x, 1.0 - exp(-float(cfg.follow_x) * speed_scale * delta))
	center.y = lerpf(center.y, desired.y, 1.0 - exp(-y_rate * speed_scale * delta))
	_zoom = lerpf(_zoom, _target_zoom(o), 1.0 - exp(-float(cfg.zoom_speed) * speed_scale * delta))
	center = _clamp(center)
	_apply(delta)


func _apply(delta: float) -> void:
	var o := _active()
	var motion := Settings.motion_scale() * float(o.get("handheld", 1.0))
	var f := float(cfg.handheld_frequency) * TAU
	var amp := float(cfg.handheld_amplitude) * motion
	var hand := Vector2(
		sin(_time * f) + 0.5 * sin(_time * f * 2.3 + 1.3),
		sin(_time * f * 1.37 + 2.0) + 0.5 * sin(_time * f * 2.9)) * amp
	_shake = move_toward(_shake, 0.0, delta * 30.0)
	var jolt := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	zoom = Vector2.ONE * _zoom
	rotation = sin(_time * f * 0.8) * float(cfg.handheld_rotation) * motion
	global_position = center + hand + jolt


func _clamp(p: Vector2) -> Vector2:
	var half := get_viewport_rect().size * 0.5 / _zoom
	var x := clampf(p.x, limits.position.x + half.x, limits.end.x - half.x) if limits.size.x > half.x * 2.0 else limits.get_center().x
	var y := clampf(p.y, limits.position.y + half.y, limits.end.y - half.y) if limits.size.y > half.y * 2.0 else limits.get_center().y
	return Vector2(x, y)
