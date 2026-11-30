extends Node2D
## Effetti particellari brevi (polvere, schizzi, scintille...) con object pooling:
## ogni tipo ha un piccolo insieme di emettitori riusati a rotazione, così non si
## crea né distrugge nulla durante il gioco e il frame rate resta stabile.

const POOL_SIZE := 8

var _pools: Dictionary = {}     # tipo -> Array[CPUParticles2D]
var _next: Dictionary = {}      # tipo -> indice del prossimo emettitore
var _mote: Texture2D
var _leaf: Texture2D


func _ready() -> void:
	z_index = 12
	_mote = load("res://assets/art/fx/mote.png")
	_leaf = load("res://assets/art/fx/leaf.png")
	# Due taglie per tipo (piccola e grande): la quantità di particelle resta fissa
	# per ogni emettitore, così riusarlo non rialloca nulla.
	for type in _presets():
		for size in ["s", "l"]:
			var list: Array[CPUParticles2D] = []
			for i in POOL_SIZE:
				var p := _make(type, size == "s")
				add_child(p)
				list.append(p)
			_pools[type + ":" + size] = list
			_next[type + ":" + size] = 0


## Lancia un effetto in una posizione globale. opts: amount (sceglie la taglia), direction (-1/1), color.
func burst(type: String, pos: Vector2, opts: Dictionary = {}) -> void:
	if not _pools.has(type + ":l"):
		push_warning("FxPool: effetto sconosciuto %s" % type)
		return
	var full: int = _presets()[type].amount
	var key := type + (":s" if int(opts.get("amount", full)) <= full / 2 else ":l")
	var list: Array = _pools[key]
	var p: CPUParticles2D = list[_next[key]]
	_next[key] = (_next[key] + 1) % list.size()
	p.emitting = false
	p.global_position = pos
	var dir := float(opts.get("direction", 0.0))
	var base: Vector2 = p.get_meta("direction")
	p.direction = Vector2(base.x + dir * 0.8, base.y).normalized()
	if opts.has("color"):
		p.color = opts.color
	else:
		p.color = p.get_meta("color")
	p.restart()


func _presets() -> Dictionary:
	return {
		"dust": {"amount": 6, "lifetime": 0.6, "dir": Vector2(0, -1), "spread": 70.0, "vel": [30.0, 90.0],
			"gravity": Vector2(0, 60), "scale": [0.35, 0.8], "color": Color(0.86, 0.74, 0.66, 0.6), "damping": 120.0},
		"splash": {"amount": 8, "lifetime": 0.55, "dir": Vector2(0, -1), "spread": 35.0, "vel": [120.0, 260.0],
			"gravity": Vector2(0, 900), "scale": [0.2, 0.45], "color": Color(0.85, 0.95, 1.0, 0.85), "damping": 0.0},
		"snow_puff": {"amount": 6, "lifetime": 0.7, "dir": Vector2(0, -1), "spread": 80.0, "vel": [30.0, 110.0],
			"gravity": Vector2(0, 120), "scale": [0.3, 0.7], "color": Color(1, 1, 1, 0.9), "damping": 80.0},
		"ice_glint": {"amount": 3, "lifetime": 0.5, "dir": Vector2(0, -1), "spread": 60.0, "vel": [20.0, 60.0],
			"gravity": Vector2.ZERO, "scale": [0.15, 0.3], "color": Color(0.8, 0.95, 1.0, 1.0), "damping": 60.0, "add": true},
		"sparkle": {"amount": 16, "lifetime": 1.1, "dir": Vector2(0, -1), "spread": 180.0, "vel": [40.0, 160.0],
			"gravity": Vector2(0, -20), "scale": [0.15, 0.4], "color": Color(1.0, 0.88, 0.6, 1.0), "damping": 90.0, "add": true},
		"petals": {"amount": 18, "lifetime": 2.2, "dir": Vector2(0, -1), "spread": 120.0, "vel": [80.0, 220.0],
			"gravity": Vector2(0, 90), "scale": [0.5, 0.9], "color": Color(1.0, 0.75, 0.78, 1.0), "damping": 40.0, "leaf": true},
	}


func _make(type: String, small: bool) -> CPUParticles2D:
	var d: Dictionary = _presets()[type]
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.9
	p.local_coords = false
	p.amount = maxi(int(ceil(d.amount * 0.4)), 2) if small else d.amount
	p.lifetime = d.lifetime
	p.direction = d.dir
	p.spread = d.spread
	p.initial_velocity_min = d.vel[0]
	p.initial_velocity_max = d.vel[1]
	p.gravity = d.gravity
	p.damping_min = d.damping
	p.damping_max = d.damping
	p.scale_amount_min = d.scale[0]
	p.scale_amount_max = d.scale[1]
	p.texture = _leaf if d.get("leaf", false) else _mote
	if d.get("leaf", false):
		p.angular_velocity_min = -200.0
		p.angular_velocity_max = 200.0
		p.angle_min = -180.0
		p.angle_max = 180.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = ramp
	p.color = d.color
	if d.get("add", false):
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		p.material = add
	p.set_meta("direction", d.dir)
	p.set_meta("color", d.color)
	return p
