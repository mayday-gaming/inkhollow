class_name WeatherFx
extends Node2D
## Effetti visivi del meteo attorno alla camera: pioggia, neve, foglie nel vento.
## Gli emettitori sono pochi e sempre gli stessi: cambia solo quanto emettono.

var camera: Camera2D
var _rain: CPUParticles2D
var _snow: CPUParticles2D
var _leaves: CPUParticles2D


func _ready() -> void:
	z_index = 30
	_rain = _emitter("res://assets/art/fx/raindrop.png", 260, 0.9)
	_rain.direction = Vector2(0, 1)
	_rain.spread = 3.0
	_rain.initial_velocity_min = 900.0
	_rain.initial_velocity_max = 1150.0
	_rain.gravity = Vector2(0, 600)
	_rain.scale_amount_min = 0.7
	_rain.scale_amount_max = 1.2
	_rain.color = Color(0.85, 0.9, 1.0, 0.55)
	_rain.particle_flag_align_y = true

	_snow = _emitter("res://assets/art/fx/mote.png", 180, 7.0)
	_snow.direction = Vector2(0, 1)
	_snow.spread = 25.0
	_snow.initial_velocity_min = 30.0
	_snow.initial_velocity_max = 70.0
	_snow.gravity = Vector2(0, 18)
	_snow.scale_amount_min = 0.18
	_snow.scale_amount_max = 0.45
	_snow.color = Color(1, 1, 1, 0.9)

	_leaves = _emitter("res://assets/art/fx/leaf.png", 26, 4.5)
	_leaves.direction = Vector2(1, -0.1)
	_leaves.spread = 20.0
	_leaves.initial_velocity_min = 220.0
	_leaves.initial_velocity_max = 380.0
	_leaves.gravity = Vector2(0, 30)
	_leaves.angular_velocity_min = -240.0
	_leaves.angular_velocity_max = 240.0
	_leaves.scale_amount_min = 0.5
	_leaves.scale_amount_max = 0.9
	_leaves.color = Color(0.72, 0.8, 0.45, 1.0)


func _emitter(tex: String, amount: int, lifetime: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = load(tex)
	p.amount = amount
	p.lifetime = lifetime
	p.local_coords = false
	p.emitting = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(1100, 20)
	p.position = Vector2(0, -480)
	add_child(p)
	return p


func _process(_delta: float) -> void:
	if camera == null:
		return
	global_position = camera.global_position
	var wind := Weather.wind_vector().x
	_drive(_rain, Weather.rain_amount())
	_rain.direction = Vector2(wind * 0.35, 1).normalized()
	_drive(_snow, Weather.snow_amount())
	_snow.gravity = Vector2(wind * 90.0, 18)
	_drive(_leaves, Weather.wind_strength() * (1.0 - Weather.snow_amount()))
	var side := -1.0 if wind >= 0.0 else 1.0
	_leaves.position = Vector2(side * 900.0, -120)
	_leaves.emission_rect_extents = Vector2(20, 320)
	_leaves.direction = Vector2(signf(wind) if wind != 0.0 else 1.0, -0.15)


func _drive(p: CPUParticles2D, amount: float) -> void:
	var on := amount > 0.05
	if on != p.emitting:
		p.emitting = on
	p.modulate.a = clampf(amount * 1.2, 0.0, 1.0)
	p.speed_scale = 1.0
