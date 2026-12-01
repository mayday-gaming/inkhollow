extends Node2D
## Prologo: una stanza in penombra, il Grande Libro su un leggio. Il narratore lo apre,
## le pagine sbiadiscono e volano via, la camera entra nell'illustrazione.

const WORLD := "res://scenes/world/world.tscn"
const ART := "res://assets/art/environments/primalba/"

var _book: Node2D
var _inside: Array[Node2D] = []
var _cover: Node2D
var _page_art: Control
var _desat: ShaderMaterial
var _room: Node2D
var _time := 0.0


func _ready() -> void:
	AudioDirector.play_theme("primalba", true)
	AudioDirector.panorama = false
	TimeOfDay.set_time(0.95)
	_room = Node2D.new()
	add_child(_room)
	var bg := ColorRect.new()
	bg.size = Vector2(1280, 720)
	bg.color = Color("#1b1220")
	_room.add_child(bg)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var candle := Sprite2D.new()
	candle.texture = load("res://assets/art/fx/glow.png")
	candle.position = Vector2(640, 380)
	candle.scale = Vector2(5.5, 3.6)
	candle.modulate = Color(1.0, 0.65, 0.35, 0.35)
	candle.material = add
	_room.add_child(candle)
	var desk := Polygon2D.new()
	desk.polygon = PackedVector2Array([Vector2(160, 600), Vector2(1120, 600), Vector2(1280, 720), Vector2(0, 720)])
	desk.color = Color("#3a2520")
	_room.add_child(desk)
	var motes := Motes.new()
	_room.add_child(motes)
	motes.position = Vector2(640, 360)

	_book = Node2D.new()
	_book.position = Vector2(498, 380)  # chiuso: la copertina sta al centro
	_book.modulate.a = 0.0
	_room.add_child(_book)
	# Pagine (sotto la copertina)
	for side in [-1, 1]:
		var page := Polygon2D.new()
		page.polygon = PackedVector2Array([Vector2(0, -175), Vector2(side * 270, -185), Vector2(side * 275, 185), Vector2(0, 175)])
		page.color = Color("#f4ead8")
		_book.add_child(page)
		if side == -1:
			_inside.append(page)
	for i in 7:
		var l := Line2D.new()
		l.points = PackedVector2Array([Vector2(-240, -130 + i * 38), Vector2(-40, -130 + i * 38)])
		l.width = 2.0
		l.default_color = Color(0.45, 0.35, 0.35, 0.35)
		_book.add_child(l)
		_inside.append(l)
	_page_art = Control.new()
	_page_art.position = Vector2(30, -160)
	_page_art.size = Vector2(225, 320)
	_page_art.clip_contents = true
	_desat = ShaderMaterial.new()
	_desat.shader = load("res://assets/shaders/desaturate.gdshader")
	for spec in [["sky.png", Vector2(-420, 0), 0.5], ["islands.png", Vector2(-120, 20), 0.33], ["hills.png", Vector2(-260, 110), 0.4],
			["forest_near.png", Vector2(-200, 140), 0.36], ["foreground.png", Vector2(-300, 250), 0.3]]:
		var tr := TextureRect.new()
		tr.texture = load(ART + spec[0])
		tr.position = spec[1]
		tr.scale = Vector2.ONE * spec[2]
		tr.material = _desat
		_page_art.add_child(tr)
	_book.add_child(_page_art)
	_cover = Node2D.new()
	_book.add_child(_cover)
	var cover := Polygon2D.new()
	cover.polygon = PackedVector2Array([Vector2(0, -190), Vector2(285, -195), Vector2(290, 195), Vector2(0, 190)])
	cover.color = Color("#6b2a35")
	_cover.add_child(cover)
	var frame := Line2D.new()
	frame.points = PackedVector2Array([Vector2(24, -160), Vector2(262, -164), Vector2(266, 164), Vector2(24, 160), Vector2(24, -160)])
	frame.width = 3.0
	frame.default_color = Color("#d9b56a")
	_cover.add_child(frame)
	var title := Label.new()
	title.text = "Il Grande\nLibro"
	title.position = Vector2(30, -70)
	title.size = Vector2(230, 140)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", UiTheme.serif(700))
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color("#f0d08a"))
	_cover.add_child(title)
	_cover.position = Vector2.ZERO
	_page_art.visible = false
	for n in _inside:
		n.visible = false

	await get_tree().create_timer(0.4).timeout
	await Cinema.play("prologo", self)
	SceneRouter.goto(WORLD, 1.2)


func book_appear() -> void:
	var t := create_tween()
	t.tween_property(_book, "modulate:a", 1.0, 0.1 if Cinema.skipping else 1.6)
	t.parallel().tween_property(_book, "position:y", 360.0, 2.0).from(400.0).set_trans(Tween.TRANS_SINE)


func book_open() -> void:
	# La copertina ruota sul dorso: a metà giro sparisce e appaiono le pagine.
	AudioDirector.sfx("page_turn", Vector2.ZERO, {"volume": -2.0, "pitch": 0.8})
	var half := 0.03 if Cinema.skipping else 0.6
	var t := create_tween()
	t.tween_property(_cover, "scale:x", 0.0, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(_book, "position:x", 640.0, half * 2.0).set_trans(Tween.TRANS_SINE)
	await t.finished
	_cover.visible = false
	for n in _inside:
		n.visible = true
	_page_art.visible = true
	_page_art.modulate.a = 0.0
	var t2 := create_tween()
	t2.tween_property(_page_art, "modulate:a", 1.0, half * 1.5)
	await t2.finished


func book_fade() -> void:
	var t := create_tween()
	t.tween_method(func(v: float) -> void: _desat.set_shader_parameter("amount", v), 0.0, 0.85, 0.05 if Cinema.skipping else 2.6)
	await t.finished


func pages_fly() -> void:
	for i in 6:
		var page := Polygon2D.new()
		page.polygon = PackedVector2Array([Vector2(-34, -46), Vector2(34, -46), Vector2(34, 46), Vector2(-34, 46)])
		page.color = Color("#efe2c8")
		page.position = _book.position + Vector2(randf_range(-80, 140), randf_range(-40, 40))
		_room.add_child(page)
		var dest := Vector2(randf_range(-200, 1480), randf_range(-260, -120))
		var t := create_tween()
		t.tween_property(page, "position", dest, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(page, "rotation", randf_range(-6.0, 6.0), 2.6)
		t.parallel().tween_property(page, "scale", Vector2(0.4, 0.4), 2.6)
		t.tween_callback(page.queue_free)
		AudioDirector.sfx("page_turn", Vector2.ZERO, {"volume": -8.0, "pitch": randf_range(0.9, 1.3)})
		if not Cinema.skipping:
			await get_tree().create_timer(0.22).timeout
	if not Cinema.skipping:
		await get_tree().create_timer(1.4).timeout


func dive_in() -> void:
	var target := _book.position + Vector2(142, 0)
	var t := create_tween()
	t.tween_method(func(v: float) -> void: _desat.set_shader_parameter("amount", v), 0.85, 0.0, 1.2)
	t.parallel().tween_property(_room, "scale", Vector2.ONE * 6.0, 2.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(_room, "position", Vector2(640, 360) - target * 6.0, 2.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	await t.finished


func _process(delta: float) -> void:
	_time += delta
