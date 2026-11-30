class_name Scarf
extends Line2D
## Sciarpa con fisica a corda (Verlet): segue il collo, sente gravità, inerzia e una brezza.

const SEGMENTS := 10
const SEGMENT_LENGTH := 7.0
const GRAVITY := Vector2(0, 520)

var anchor: Node2D
var _pos := PackedVector2Array()
var _prev := PackedVector2Array()
var _time := 0.0


func _ready() -> void:
	top_level = true
	width = 8.0
	default_color = Color("#e2674f")
	joint_mode = Line2D.LINE_JOINT_ROUND
	begin_cap_mode = Line2D.LINE_CAP_ROUND
	end_cap_mode = Line2D.LINE_CAP_ROUND
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1.0))
	curve.add_point(Vector2(0.75, 0.8))
	curve.add_point(Vector2(1, 0.45))
	width_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color("#f07a5e"))
	grad.set_color(1, Color("#c4473d"))
	gradient = grad
	_reset()


func _reset() -> void:
	var a := anchor.global_position if anchor else Vector2.ZERO
	_pos.resize(SEGMENTS)
	_prev.resize(SEGMENTS)
	for i in SEGMENTS:
		_pos[i] = a + Vector2(-i * SEGMENT_LENGTH, 0)
		_prev[i] = _pos[i]
	points = _pos


func _physics_process(delta: float) -> void:
	if anchor == null:
		return
	_time += delta
	var a := anchor.global_position
	if a.distance_to(_pos[0]) > 200.0:
		_reset()
	var wind := Vector2(-60.0 + sin(_time * 1.7) * 45.0 + sin(_time * 0.53) * 30.0, sin(_time * 2.3) * 14.0)
	var acc := (GRAVITY + wind) * delta * delta
	_pos[0] = a
	for i in range(1, SEGMENTS):
		var p := _pos[i]
		var vel := (p - _prev[i]) * 0.965
		_prev[i] = p
		_pos[i] = p + vel + acc
	for _iter in 5:
		_pos[0] = a
		for i in range(1, SEGMENTS):
			var d := _pos[i] - _pos[i - 1]
			var len := d.length()
			if len > 0.0001:
				var diff := (len - SEGMENT_LENGTH) / len
				if i == 1:
					_pos[i] -= d * diff
				else:
					_pos[i - 1] += d * diff * 0.5
					_pos[i] -= d * diff * 0.5
	points = _pos
