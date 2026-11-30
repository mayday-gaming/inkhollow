class_name ParallaxRig
extends Node2D
## Parallasse profonda: ogni livello scorre a una frazione della camera (x e y separate),
## si ripete orizzontalmente senza cuciture e segue anche lo zoom.
## Gli "attachment" sono oggetti agganciati a un livello (es. la finestra del castello)
## che restano sulla ripetizione visibile della texture.

const VIEW := Vector2(1280, 720)
const MIN_ZOOM := 0.7

var camera: Camera2D
var layers: Array[Dictionary] = []


func build(defs: Array, art_path: String, rest_y: float) -> void:
	for def in defs:
		var tex: Texture2D = load(art_path + str(def.texture))
		var s := Vector2(float(def.scroll[0]), float(def.scroll[1]))
		var node := Node2D.new()
		node.name = str(def.id)
		node.z_index = int(def.get("z", 0))
		add_child(node)
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.centered = false
		spr.region_enabled = true
		spr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		var w := float(tex.get_width())
		var copies := int(ceil((VIEW.x / MIN_ZOOM + w) / w)) + 1
		spr.region_rect = Rect2(0, 0, w * copies, tex.get_height())
		# Posizione verticale scelta perché, a riposo, il livello stia a `screen_y` sullo schermo.
		spr.position.y = float(def.screen_y) - VIEW.y * 0.5 + rest_y * s.y
		if def.has("shader"):
			var mat := ShaderMaterial.new()
			mat.shader = load("res://assets/shaders/%s.gdshader" % def.shader)
			for k in def.get("shader_params", {}):
				mat.set_shader_parameter(k, def.shader_params[k])
			spr.material = mat
		node.add_child(spr)
		layers.append({"id": str(def.id), "node": node, "sprite": spr, "scroll": s, "w": w, "attachments": []})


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
