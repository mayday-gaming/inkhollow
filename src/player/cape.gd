class_name Cape
extends Node2D
## Mantellina in tessuto: una catena Verlet resa come striscia di poligoni che si
## allarga e si assottiglia. Sente inerzia, vento e la "portanza" della planata.
## Disegnata con draw_primitive (non Polygon2D): ricostruire un Polygon2D a ogni frame
## genera errori di buffer su WebGL.

const SEGMENTS := 7
const SEGMENT_LENGTH := 8.5
const WIDTH_TOP := 26.0
const WIDTH_BOTTOM := 15.0

var anchor: Node2D
var lift := 0.0           # 0..1, impostato dal rig durante la planata
var facing := 1.0

var _pos := PackedVector2Array()
var _prev := PackedVector2Array()
var _time := 0.0
var _left := PackedVector2Array()
var _right := PackedVector2Array()
var _cl := PackedColorArray()
var _cr := PackedColorArray()


func _ready() -> void:
	top_level = true
	_reset()


func _reset() -> void:
	var a := anchor.global_position if anchor else Vector2.ZERO
	_pos.resize(SEGMENTS)
	_prev.resize(SEGMENTS)
	for i in SEGMENTS:
		_pos[i] = a + Vector2(0, i * SEGMENT_LENGTH)
		_prev[i] = _pos[i]


func _physics_process(delta: float) -> void:
	if anchor == null:
		return
	_time += delta
	var a := anchor.global_position
	if a.distance_to(_pos[0]) > 200.0:
		_reset()
	var wind := Weather.wind_vector() * 700.0
	var flutter := Vector2(sin(_time * 3.1) * 25.0, sin(_time * 2.2) * 10.0)
	var glide := Vector2(-facing * 900.0, -1200.0) * lift
	var acc := (Vector2(0, 700) + wind + flutter + glide) * delta * delta
	_pos[0] = a
	for i in range(1, SEGMENTS):
		var p := _pos[i]
		var vel := (p - _prev[i]) * 0.94
		_prev[i] = p
		_pos[i] = p + vel + acc
	for _iter in 4:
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
	_rebuild()


func _rebuild() -> void:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var cols_l := PackedColorArray()
	var cols_r := PackedColorArray()
	var light := Color("#5f9189")
	var dark := Color("#2f4f50")
	for i in SEGMENTS:
		var t := float(i) / float(SEGMENTS - 1)
		var tangent := (_pos[mini(i + 1, SEGMENTS - 1)] - _pos[maxi(i - 1, 0)]).normalized()
		var n := Vector2(-tangent.y, tangent.x)
		var w := lerpf(WIDTH_TOP, WIDTH_BOTTOM, t) * 0.5
		# Orlo leggermente ondulato in fondo.
		var hem := sin(_time * 4.0 + t * 6.0) * 1.5 * t
		left.append(_pos[i] + n * (w + hem))
		right.append(_pos[i] - n * w)
		cols_l.append(light.lerp(dark, t * 0.6))
		cols_r.append(dark.lerp(dark.darkened(0.2), t))
	_left = left
	_right = right
	_cl = cols_l
	_cr = cols_r
	queue_redraw()


func _draw() -> void:
	# Due triangoli per segmento: niente triangolazione, quindi nessun errore anche
	# quando la stoffa si ripiega su se stessa (da seduti).
	for i in range(_left.size() - 1):
		draw_primitive(PackedVector2Array([_left[i], _right[i], _left[i + 1]]), PackedColorArray([_cl[i], _cr[i], _cl[i + 1]]), PackedVector2Array())
		draw_primitive(PackedVector2Array([_right[i], _right[i + 1], _left[i + 1]]), PackedColorArray([_cr[i], _cr[i + 1], _cl[i + 1]]), PackedVector2Array())
