class_name Motes
extends CPUParticles2D
## Pulviscolo luminoso che galleggia nella luce del tramonto, sempre attorno alla camera.
## Le particelle vivono in coordinate globali: muovendosi, le si attraversa.

var camera: Camera2D


func _ready() -> void:
	texture = load("res://assets/art/fx/mote.png")
	amount = 46
	lifetime = 9.0
	preprocess = 9.0
	local_coords = false
	emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	emission_rect_extents = Vector2(900, 520)
	direction = Vector2(-1, -0.2)
	spread = 40.0
	gravity = Vector2(0, -3)
	initial_velocity_min = 4.0
	initial_velocity_max = 16.0
	scale_amount_min = 0.12
	scale_amount_max = 0.42
	color = Color(1.0, 0.9, 0.7, 0.55)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.add_point(0.25, Color(1, 1, 1, 1))
	ramp.add_point(0.75, Color(1, 1, 1, 1))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0))
	color_ramp = ramp
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add
	z_index = 40


func _process(_delta: float) -> void:
	if camera:
		global_position = camera.global_position
