class_name Scarf
extends Line2D
## Coda di sciarpa con fisica a corda (Verlet): segue il collo, sente gravità,
## inerzia e il vento del meteo. Il protagonista ne ha due, di lunghezza diversa.

var anchor: Node2D
var segments := 10
var segment_length := 7.0
var base_width := 8.0
var wind_scale := 1.0
var phase := 0.0
var colors := [Color("#f07a5e"), Color("#c4473d")]

var _pos := PackedVector2Array()
var _prev := PackedVector2Array()
var _time := 0.0


func _ready() -> void:
	top_level = true
	width = base_width
	joint_mode = Line2D.LINE_JOINT_ROUND
	begin_cap_mode = Line2D.LINE_CAP_ROUND
	end_cap_mode = Line2D.LINE_CAP_BOX
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1.0))
	curve.add_point(Vector2(0.8, 0.85))
	curve.add_point(Vector2(1, 0.6))
	width_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, colors[0])
	grad.set_color(1, colors[1])
	gradient = grad
	_reset()


func _reset() -> void:
	var a := anchor.global_position if anchor else Vector2.ZERO
	_pos.resize(segments)
	_prev.resize(segments)
	for i in segments:
		_pos[i] = a + Vector2(-i * segment_length, i * 2.0)
		_prev[i] = _pos[i]
	points = _pos


func _physics_process(delta: float) -> void:
	if anchor == null:
		return
	_time += delta
	var a := anchor.global_position
	if a.distance_to(_pos[0]) > 200.0:
		_reset()
	var breeze := Vector2(-28.0 + sin(_time * 1.7 + phase) * 40.0 + sin(_time * 0.53) * 22.0, sin(_time * 2.3 + phase) * 30.0)
	var wind := Weather.wind_vector() * 900.0 * wind_scale
	var acc := (Vector2(0, 640) + breeze + wind) * delta * delta
	_pos[0] = a
	for i in range(1, segments):
		var p := _pos[i]
		var vel := (p - _prev[i]) * 0.965
		_prev[i] = p
		_pos[i] = p + vel + acc
	for _iter in 5:
		_pos[0] = a
		for i in range(1, segments):
			var d := _pos[i] - _pos[i - 1]
			var len := d.length()
			if len > 0.0001:
				var diff := (len - segment_length) / len
				if i == 1:
					_pos[i] -= d * diff
				else:
					_pos[i - 1] += d * diff * 0.5
					_pos[i] -= d * diff * 0.5
	points = _pos
