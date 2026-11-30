class_name ParallaxRig
extends Node2D
## Parallasse profonda: ogni livello scorre a una frazione della camera (x e y separate),
## si ripete orizzontalmente senza cuciture e segue anche lo zoom.
## Ogni livello riceve una foschia proporzionale alla distanza (colore dall'ora del giorno);
## i livelli "fog" sono banchi di nebbia la cui densità arriva dal meteo.
## Gli "attachment" sono oggetti agganciati a un livello (es. la finestra del castello)
## che restano sulla ripetizione visibile della texture.

const VIEW := Vector2(1280, 720)
const MIN_ZOOM := 0.7

var camera: Camera2D
var layers: Array[Dictionary] = []


func build(defs: Array, art_path: String, rest_y: float) -> void:
	var layer_shader: Shader = load("res://assets/shaders/painted_layer.gdshader")
	var fog_shader: Shader = load("res://assets/shaders/fog_bank.gdshader")
	for def in defs:
		var tex_path := str(def.texture)
		var tex: Texture2D = load(tex_path if tex_path.begins_with("res://") else art_path + tex_path)
		var s := Vector2(float(def.scroll[0]), float(def.scroll[1]))
		var sc := Vector2(def.scale[0], def.scale[1]) if def.has("scale") else Vector2.ONE
		var node := Node2D.new()
		node.name = str(def.id)
		node.z_index = int(def.get("z", 0))
		add_child(node)
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.centered = false
		spr.region_enabled = true
		spr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		spr.scale = sc
		var w := float(tex.get_width()) * sc.x
		var copies := int(ceil((VIEW.x / MIN_ZOOM + w) / w)) + 1
		spr.region_rect = Rect2(0, 0, tex.get_width() * copies, tex.get_height())
		# Posizione verticale scelta perché, a riposo, il livello stia a `screen_y` sullo schermo.
		spr.position.y = float(def.screen_y) - VIEW.y * 0.5 + rest_y * s.y
		var mat := ShaderMaterial.new()
		var fog := bool(def.get("fog", false))
		mat.shader = fog_shader if fog else layer_shader
		if fog:
			mat.set_shader_parameter("drift", float(def.get("drift", 0.004)))
		var depth := clampf(1.0 - s.x, 0.0, 1.0)
		if def.has("sway"):
			mat.set_shader_parameter("sway", float(def.sway))
		spr.material = mat
		node.add_child(spr)
		layers.append({"id": str(def.id), "node": node, "sprite": spr, "scroll": s, "w": w, "attachments": [],
			"mat": mat, "fog": fog, "depth": depth, "opacity": float(def.get("opacity", 1.0))})


func layer(id: String) -> Dictionary:
	for l in layers:
		if l.id == id:
			return l
	return {}


func attach(layer_id: String, item: Node2D, local: Vector2) -> void:
	var l := layer(layer_id)
	if l.is_empty():
		push_error("ParallaxRig: livello %s inesistente" % layer_id)
		return
	l.node.add_child(item)
	l.attachments.append({"node": item, "local": local})
	_update_layer(l, _center(), _zoom())


## Foschia e nebbia: chiamato ogni frame da chi governa l'atmosfera.
func set_atmosphere(haze_color: Color, haze_amount: float, fog_color: Color, fog_density: float) -> void:
	for l in layers:
		var mat: ShaderMaterial = l.mat
		if l.fog:
			mat.set_shader_parameter("fog_color", fog_color)
			mat.set_shader_parameter("density", fog_density * float(l.opacity))
		else:
			mat.set_shader_parameter("haze_color", haze_color)
			mat.set_shader_parameter("haze", haze_amount * pow(float(l.depth), 1.3) * 1.6 + fog_density * 0.3 * float(l.depth))


func _center() -> Vector2:
	return camera.global_position if camera else VIEW * 0.5


func _zoom() -> float:
	return camera.zoom.x if camera else 1.0


func _process(_delta: float) -> void:
	var c := _center()
	var z := _zoom()
	for l in layers:
		_update_layer(l, c, z)


func _update_layer(l: Dictionary, c: Vector2, z: float) -> void:
	var s: Vector2 = l.scroll
	l.node.position = c * (Vector2.ONE - s)
	var local_cx := c.x * s.x
	var w: float = l.w
	var spr: Sprite2D = l.sprite
	spr.position.x = floor((local_cx - VIEW.x * 0.5 / z) / w) * w
	for a in l.attachments:
		var k := roundf((local_cx - a.local.x) / w)
		a.node.position = Vector2(a.local.x + k * w, spr.position.y + a.local.y)
