class_name AreaBuilder
extends RefCounted
## Costruisce un'area a partire dal suo file JSON: terreno, piattaforme, funghi,
## rampicanti, acqua, pietre-segnalibro, decorazioni e zone di camera.

var world: World
var def: Dictionary
var art: String
var ground: PackedVector2Array
var checkpoints: Array[Checkpoint] = []
var grass_lines: Array[Line2D] = []
var tufts: Array[Sprite2D] = []
var ledge_sprites: Array[Sprite2D] = []


func _init(p_world: World, p_def: Dictionary) -> void:
	world = p_world
	def = p_def
	art = str(def.art)
	for p in def.ground:
		ground.append(Vector2(p[0], p[1]))


## Altezza del terreno in x (interpolazione lineare tra i punti del profilo).
func ground_y(x: float) -> float:
	for i in range(ground.size() - 1):
		var a := ground[i]
		var b := ground[i + 1]
		if x >= a.x and x <= b.x:
			return lerpf(a.y, b.y, (x - a.x) / maxf(b.x - a.x, 0.001))
	return ground[-1].y


func build(level: Node2D) -> void:
	_build_ground(level)
	_build_walls(level)
	for l in def.get("ledges", []):
		_ledge(level, float(l[0]), float(l[1]), float(l[2]), str(l[3]) if l.size() > 3 else "")
	for m in def.get("mushrooms", []):
		var mush := Mushroom.new()
		mush.art_path = art
		mush.position = Vector2(float(m.x), ground_y(float(m.x)) + 4.0)
		mush.scale = Vector2.ONE * float(m.get("scale", 1.0))
		level.add_child(mush)
	for sp in def.get("sprouts", []):
		var sprout := Mushroom.new()
		sprout.art_path = art
		sprout.grows_with_rain = true
		sprout.max_scale = float(sp.get("scale", 1.4))
		sprout.position = Vector2(float(sp.x), ground_y(float(sp.x)) + 4.0)
		level.add_child(sprout)
	for x in def.get("lanterns", []):
		var lantern := LanternPost.new()
		level.add_child(lantern)
		lantern.setup(float(x), ground_y(float(x)), art)
	for n in def.get("notes", []):
		var note := MelodyNote.new()
		level.add_child(note)
		note.setup(n)
	for v in def.get("vines", []):
		var vine := Vine.new()
		level.add_child(vine)
		vine.setup(v, art)
	for w in def.get("water", []):
		var water := WaterZone.new()
		level.add_child(water)
		water.setup(w, ground_y)
	for c in def.get("checkpoints", []):
		var cp := Checkpoint.new()
		level.add_child(cp)
		cp.setup(c, ground_y(float(c.x)) + 4.0, art)
		checkpoints.append(cp)
	_build_tufts(level)
	for p in def.get("props", []):
		var s := Sprite2D.new()
		s.texture = load(art + str(p.texture))
		s.centered = false
		s.offset = Vector2(-s.texture.get_width() * 0.5, -s.texture.get_height())
		s.position = Vector2(float(p.x), ground_y(float(p.x)) + float(p.get("offset_y", 0)))
		s.z_index = int(p.get("z", -1))
		level.add_child(s)


## Creature e presenze che hanno bisogno del protagonista già in scena.
func build_life(level: Node2D) -> void:
	for x in def.get("shy_spots", []):
		var wisp := FogWisp.new()
		level.add_child(wisp)
		wisp.setup(Vector2(float(x), ground_y(float(x)) - 110.0), world.player)
	if def.has("fireflies"):
		var ff := Fireflies.new()
		level.add_child(ff)
		ff.setup(def.fireflies, world)
	for snd in def.get("sounds", []):
		var p := AudioStreamPlayer2D.new()
		var stream: AudioStreamOggVorbis = load("res://assets/audio/ambience/%s.ogg" % snd.stream)
		stream.loop = true
		p.stream = stream
		p.position = Vector2(snd.x, snd.y)
		p.volume_db = float(snd.get("volume", 0.0))
		p.max_distance = 1100.0
		p.bus = "Ambience"
		p.autoplay = true
		level.add_child(p)


func build_zones(level: Node2D) -> void:
	for z in def.get("camera_zones", []):
		var zone := CameraZone.new()
		level.add_child(zone)
		zone.setup(z, world.camera, -2000.0, 1200.0)
	if def.has("belvedere"):
		var b := Belvedere.new()
		level.add_child(b)
		b.setup(def.belvedere, world, -2000.0, 1200.0)


func _build_ground(level: Node2D) -> void:
	var poly := PackedVector2Array(ground)
	poly.append(Vector2(ground[-1].x, 1600))
	poly.append(Vector2(ground[0].x, 1600))

	var body := StaticBody2D.new()
	body.collision_layer = 1
	var col := CollisionPolygon2D.new()
	col.polygon = poly
	body.add_child(col)
	level.add_child(body)

	var dirt := Polygon2D.new()
	dirt.polygon = poly
	dirt.texture = load(art + "dirt.png")
	dirt.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	dirt.z_index = -5
	dirt.color = Color(0.82, 0.72, 0.74)
	level.add_child(dirt)

	# Bordo erboso solo sui tratti percorribili (le pareti restano di terra).
	var run := PackedVector2Array()
	for i in ground.size():
		var steep := i > 0 and absf(ground[i].y - ground[i - 1].y) > absf(ground[i].x - ground[i - 1].x) * 3.0
		if steep and run.size() > 1:
			_grass_line(level, run)
			run = PackedVector2Array()
		if steep:
			run = PackedVector2Array()
		run.append(ground[i] + Vector2(0, -4))
	if run.size() > 1:
		_grass_line(level, run)


func _grass_line(level: Node2D, pts: PackedVector2Array) -> void:
	var line := Line2D.new()
	line.points = pts
	line.width = 30.0
	line.texture = load(art + "grass_strip.png")
	line.texture_mode = Line2D.LINE_TEXTURE_TILE
	line.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.z_index = -4
	level.add_child(line)
	grass_lines.append(line)


func _build_walls(level: Node2D) -> void:
	for x in def.get("walls", []):
		var body := StaticBody2D.new()
		var shape := CollisionShape2D.new()
		var seg := SegmentShape2D.new()
		seg.a = Vector2(float(x), -3000)
		seg.b = Vector2(float(x), 1600)
		shape.shape = seg
		body.add_child(shape)
		level.add_child(body)


func add_ledge(level: Node2D, cx: float, top: float, width: float) -> void:
	_ledge(level, cx, top, width)


func _ledge(level: Node2D, cx: float, top: float, width: float, note := "") -> void:
	var body := StaticBody2D.new()
	body.position = Vector2(cx, top)
	body.set_meta("surface", "wood")
	if note != "":
		body.set_meta("note", note)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(width - 16.0, 16.0)
	shape.shape = rect
	shape.position = Vector2(0, 8)
	shape.one_way_collision = true
	body.add_child(shape)
	var spr := Sprite2D.new()
	spr.texture = load(art + "ledge.png")
	spr.scale = Vector2(width / spr.texture.get_width(), 1.0)
	spr.position = Vector2(0, 20)
	spr.z_index = -3
	body.add_child(spr)
	ledge_sprites.append(spr)
	if note != "":
		body.set_meta("sprite", spr)
	level.add_child(body)


func _build_tufts(level: Node2D) -> void:
	var tex: Texture2D = load(art + "tuft.png")
	var shader: Shader = load("res://assets/shaders/wind_sway.gdshader")
	var i := 0
	for x in def.get("tufts", []):
		var s := Sprite2D.new()
		s.texture = tex
		s.offset = Vector2(0, -tex.get_height() * 0.5 + 6)
		s.position = Vector2(float(x), ground_y(float(x)))
		s.scale = Vector2(1.0 if i % 2 == 0 else -1.0, 1.0) * (0.8 + 0.4 * fmod(float(x) * 0.618, 1.0))
		s.z_index = 2 if i % 3 == 0 else -2
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("strength", 0.06)
		mat.set_shader_parameter("speed", 1.6)
		mat.set_shader_parameter("frequency", 2.0)
		mat.set_shader_parameter("phase", float(x) * 0.01)
		s.material = mat
		level.add_child(s)
		tufts.append(s)
		i += 1
