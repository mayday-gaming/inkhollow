extends Node2D
## Prologo: una stanza a lume di candela e il Grande Libro sul tavolo.
## Il libro è disegnato in tempo reale: ogni pagina ruota sul dorso con prospettiva
## (il bordo libero si alza verso chi guarda) e si incurva mentre gira.
## Sequenza: la copertina si apre, le pagine si sfogliano sempre più in fretta,
## l'illustrazione di Primalba prende vita a strati, poi sbiadisce; sei pagine si
## staccano e volano via accartocciandosi; infine la camera si tuffa nel disegno,
## i cui strati si separano come la parallasse del bosco vero.

const WORLD := "res://scenes/world/world.tscn"
const ART := "res://assets/art/environments/primalba/"
const PAGE_W := 300.0
const PAGE_H := 400.0
const LIFT := 54.0
const SEG := 12

const LAYERS := [
	# texture, y, scala, x
	["sky.png", 0.0, 0.5, -190.0],
	["islands.png", 10.0, 0.3, -150.0],
	["mountains.png", 95.0, 0.32, -250.0],
	["hills.png", 150.0, 0.36, -280.0],
	["forest_far.png", 170.0, 0.36, -200.0],
	["forest_near.png", 140.0, 0.4, -300.0],
	["foreground.png", 250.0, 0.34, -320.0],
]

var _cam: Node2D             # contenitore mosso come una camera
var _book: Node2D            # origine al centro del dorso
var _under: Node2D           # pile di pagine ferme e testo a sinistra
var _over: Node2D            # pagine in movimento (sopra l'illustrazione)
var _fly_layer: Node2D       # pagine strappate in volo
var _pages: Array[Dictionary] = []
var _flyers: Array[Dictionary] = []
var _illus: Control
var _layers: Array[TextureRect] = []
var _layer_rise: Array[float] = []
var _desat: ShaderMaterial
var _candle: Sprite2D
var _time := 0.0
var _open := 0.0             # 0 chiuso (copertina al centro), 1 aperto (dorso al centro)
var _drain := 0.0
var _dive := 0.0
var _text_alpha := 0.0
var _glow := 0.0             # bagliore dorato del disegno vivo


func _ready() -> void:
	AudioDirector.play_theme("primalba", true)
	AudioDirector.panorama = false
	TimeOfDay.set_time(0.95)
	_cam = Node2D.new()
	add_child(_cam)
	_build_room()
	_book = Node2D.new()
	_book.position = Vector2(640.0 - PAGE_W * 0.5, 380)
	_book.modulate.a = 0.0
	_cam.add_child(_book)
	_under = _painter(_draw_under)
	_build_illustration()
	_over = _painter(_draw_over)
	_fly_layer = Node2D.new()
	_cam.add_child(_fly_layer)
	_fly_layer.draw.connect(_draw_flyers)
	# Pila: le prime quattro pagine restano a destra (sotto c'è Primalba), poi la copertina.
	for i in 9:
		_pages.append({"angle": 0.0, "front": Color("#f4ead8").darkened(0.015 * i), "back": Color("#efe3cc"), "cover": false})
	_pages.append({"angle": 0.0, "front": Color("#6b2a35"), "back": Color("#e9dcc2"), "cover": true})
	await get_tree().create_timer(0.4).timeout
	await Cinema.play("prologo", self)
	SceneRouter.goto(WORLD, 1.0)


func _painter(fn: Callable) -> Node2D:
	var n := Node2D.new()
	_book.add_child(n)
	n.draw.connect(fn)
	return n


func _build_room() -> void:
	var bg := ColorRect.new()
	bg.size = Vector2(2400, 1600)
	bg.position = Vector2(-560, -440)
	bg.color = Color("#160f1b")
	_cam.add_child(bg)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_candle = Sprite2D.new()
	_candle.texture = load("res://assets/art/fx/glow.png")
	_candle.position = Vector2(900, 330)
	_candle.scale = Vector2(7.0, 5.2)
	_candle.modulate = Color(1.0, 0.62, 0.32, 0.32)
	_candle.material = add
	_cam.add_child(_candle)
	var desk := Polygon2D.new()
	desk.polygon = PackedVector2Array([Vector2(80, 560), Vector2(1200, 560), Vector2(1440, 780), Vector2(-160, 780)])
	desk.vertex_colors = PackedColorArray([Color("#4a2e24"), Color("#4a2e24"), Color("#1f120d"), Color("#1f120d")])
	_cam.add_child(desk)
	var motes := Motes.new()
	_cam.add_child(motes)
	motes.position = Vector2(640, 360)


func _build_illustration() -> void:
	_illus = Control.new()
	_illus.clip_contents = true
	_illus.size = Vector2(PAGE_W - 44.0, PAGE_H - 56.0)
	_illus.position = Vector2(22, -PAGE_H * 0.5 + 28)
	_book.add_child(_illus)
	_desat = ShaderMaterial.new()
	_desat.shader = load("res://assets/shaders/desaturate.gdshader")
	for spec in LAYERS:
		var tr := TextureRect.new()
		tr.texture = load(ART + spec[0])
		tr.position = Vector2(spec[3], spec[1])
		tr.scale = Vector2.ONE * spec[2]
		tr.material = _desat
		tr.modulate.a = 0.0
		_illus.add_child(tr)
		_layers.append(tr)
		_layer_rise.append(0.0)


# --------------------------------------------------- azioni della timeline ---

func book_appear() -> void:
	var t := create_tween()
	t.tween_property(_book, "modulate:a", 1.0, 0.1 if Cinema.skipping else 1.8)
	t.parallel().tween_property(_book, "position:y", 380.0, 2.4).from(430.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(_cam, "scale", Vector2.ONE * 1.14, 7.0).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(_cam, "position", Vector2(640, 380) * -0.14, 7.0).set_trans(Tween.TRANS_SINE)


func book_open() -> void:
	var fast := Cinema.skipping
	AudioDirector.sfx("page_turn", Vector2.ZERO, {"volume": -2.0, "pitch": 0.7})
	var cover: Dictionary = _pages[-1]
	var t := create_tween()
	t.tween_method(_set_angle.bind(cover), 0.0, PI, 0.05 if fast else 1.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(self, "_open", 1.0, 0.05 if fast else 1.8).set_trans(Tween.TRANS_SINE)
	await t.finished
	# Si sfogliano le pagine, sempre più in fretta, fino a Primalba.
	var turning := range(_pages.size() - 2, 3, -1)
	for n in turning.size():
		var p: Dictionary = _pages[turning[n]]
		AudioDirector.sfx("page_turn", Vector2.ZERO, {"volume": -9.0, "pitch": randf_range(1.0, 1.35)})
		var d := 0.04 if fast else lerpf(0.85, 0.34, float(n) / maxf(turning.size() - 1, 1))
		var tp := create_tween()
		tp.tween_method(_set_angle.bind(p), 0.0, PI, d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await get_tree().create_timer(d * 0.5).timeout
	await get_tree().create_timer(0.05 if fast else 0.7).timeout
	# L'illustrazione prende vita a strati: prima il cielo, per ultimo il primo piano.
	AudioDirector.sfx("musicbox", Vector2.ZERO, {"volume": -8.0})
	var tl := create_tween()
	for i in _layers.size():
		var step := 0.02 if fast else 0.32
		tl.parallel().tween_property(_layers[i], "modulate:a", 1.0, 0.05 if fast else 0.9).set_delay(i * step)
		tl.parallel().tween_method(_set_rise.bind(i), 22.0, 0.0, 0.05 if fast else 1.2).set_delay(i * step).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tl.parallel().tween_property(self, "_text_alpha", 1.0, 0.05 if fast else 1.8)
	tl.parallel().tween_property(self, "_glow", 1.0, 0.05 if fast else 2.4)
	await tl.finished


func book_fade() -> void:
	# Il colore scola via, le parole sbiadiscono, il bagliore si spegne.
	var d := 0.05 if Cinema.skipping else 3.2
	var t := create_tween()
	t.tween_property(self, "_drain", 1.0, d).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(self, "_text_alpha", 0.2, d)
	t.parallel().tween_property(self, "_glow", 0.0, d)
	await t.finished


func pages_fly() -> void:
	# Sei pagine si staccano dal libro, si incurvano e volano via nel buio.
	for i in 6:
		var start := _book.position + Vector2(randf_range(-PAGE_W * 0.7, PAGE_W * 0.7), randf_range(-90, 30))
		_flyers.append({"pos": start, "vel": Vector2(randf_range(-240, 240), randf_range(-380, -260)),
			"rot": randf_range(-0.3, 0.3), "spin": randf_range(-2.2, 2.2), "curl": 0.0, "t": 0.0,
			"size": 1.0, "phase": randf() * TAU})
		AudioDirector.sfx("page_turn", Vector2.ZERO, {"volume": -5.0, "pitch": randf_range(0.85, 1.4)})
		if not Cinema.skipping:
			await get_tree().create_timer(0.3).timeout
	if not Cinema.skipping:
		await get_tree().create_timer(2.0).timeout


func dive_in() -> void:
	# La camera entra nell'illustrazione: gli strati si separano (i più vicini di più),
	# il colore ritorna e il disegno si fa bosco.
	var d := 0.2 if Cinema.skipping else 2.8
	var center := _book.position + _illus.position + _illus.size * 0.5
	var from_pos := _cam.position
	var from_scale := _cam.scale.x
	var t := create_tween()
	t.tween_property(self, "_drain", 0.0, minf(d, 1.4))
	t.parallel().tween_property(self, "_glow", 1.0, minf(d, 1.4))
	t.parallel().tween_property(self, "_dive", 1.0, d).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	t.parallel().tween_method(func(v: float) -> void:
		var s := lerpf(from_scale, 6.5, v)
		_cam.scale = Vector2.ONE * s
		_cam.position = from_pos.lerp(Vector2(640, 360) - center * s, v), 0.0, 1.0, d).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	await t.finished


func _set_angle(v: float, p: Dictionary) -> void:
	p.angle = v


func _set_rise(v: float, i: int) -> void:
	_layer_rise[i] = v


# ------------------------------------------------------------- aggiornamento ---

func _process(delta: float) -> void:
	_time += delta
	_candle.modulate.a = 0.3 + 0.04 * sin(_time * 7.0) * sin(_time * 2.3) + 0.03 * sin(_time * 13.0)
	_book.position.x = lerpf(640.0 - PAGE_W * 0.5, 640.0, _open)
	# Il disegno respira: gli strati ondeggiano in parallasse; nel tuffo si separano.
	for i in _layers.size():
		var depth := float(i) / float(_layers.size() - 1)
		var tr := _layers[i]
		var spec: Array = LAYERS[i]
		var k := 1.0 + _dive * (0.15 + depth * 1.6)
		var base := Vector2(float(spec[3]) + sin(_time * 0.4) * 7.0 * depth, float(spec[1]) + _layer_rise[i] + sin(_time * 0.9 + i) * 1.2 * depth)
		var mid := _illus.size * 0.5
		tr.position = mid + (base - mid) * k
		tr.scale = Vector2.ONE * float(spec[2]) * k
	_desat.set_shader_parameter("amount", _drain)
	for f in _flyers:
		f.t += delta
		f.vel += Vector2(sin(f.t * 2.4 + f.phase) * 180.0, -30.0) * delta
		f.vel *= 1.0 - 0.25 * delta
		f.pos += f.vel * delta
		f.rot += f.spin * delta
		f.curl = sin(f.t * 3.4 + f.phase) * minf(f.t, 1.0)
		f.size = maxf(1.0 - f.t * 0.16, 0.25)
	_under.queue_redraw()
	_over.queue_redraw()
	_fly_layer.queue_redraw()


# ------------------------------------------------------------------ disegno ---

func _draw_under() -> void:
	var ci := _under
	# Ombra sul tavolo, più larga quando il libro è aperto.
	var w := lerpf(PAGE_W * 0.5, PAGE_W, _open)
	var cx := lerpf(PAGE_W * 0.5, 0.0, _open)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(cx - w - 18, PAGE_H * 0.5 + 4), Vector2(cx + w + 18, PAGE_H * 0.5 + 4),
		Vector2(cx + w + 60, PAGE_H * 0.5 + 44), Vector2(cx - w - 60, PAGE_H * 0.5 + 44)]), Color(0, 0, 0, 0.4))
	# Spessore del blocco di pagine.
	for i in 5:
		var y := PAGE_H * 0.5 + 2.0 + i * 1.6
		ci.draw_line(Vector2(2, y), Vector2(PAGE_W - 2, y + 0.5), Color("#d8c8a8").darkened(i * 0.08), 1.6)
		if _open > 0.5:
			ci.draw_line(Vector2(-PAGE_W + 2, y + 0.5), Vector2(-2, y), Color("#d8c8a8").darkened(i * 0.08), 1.6)
	var right := 0
	var left := 0
	for p in _pages:
		if p.angle <= 0.0005:
			_page(ci, p, Vector2(0, -right * 0.7))
			right += 1
	for p in _pages:
		if p.angle >= PI - 0.0005:
			_page(ci, p, Vector2(0, -left * 0.7))
			left += 1
	if left > 0 and _text_alpha > 0.0:
		_left_text(ci, _text_alpha)
	# Cornice dorata attorno al disegno quando è vivo.
	if _glow > 0.01 and right > 0:
		var r := Rect2(_illus.position - Vector2(6, 6), _illus.size + Vector2(12, 12))
		ci.draw_rect(r.grow(4), Color(1.0, 0.8, 0.45, 0.10 * _glow), false, 8.0)
		ci.draw_rect(r, Color(0.78, 0.6, 0.32, 0.6), false, 2.0)


func _draw_over() -> void:
	var ci := _over
	for p in _pages:
		if p.angle > 0.0005 and p.angle < PI - 0.0005:
			_page(ci, p, Vector2.ZERO)
	# Piega del dorso, sempre sopra.
	ci.draw_rect(Rect2(-3, -PAGE_H * 0.5 - 2, 6, PAGE_H + 4), Color(0.22, 0.1, 0.12, 0.9 if _open > 0.1 else 0.0))
	var shade := Color(0, 0, 0, 0.18 * _open)
	ci.draw_rect(Rect2(0, -PAGE_H * 0.5, 14, PAGE_H), shade)
	ci.draw_rect(Rect2(-14, -PAGE_H * 0.5, 14, PAGE_H), shade)


## Pagina che ruota sul dorso (x=0). angle 0 = distesa a destra, PI = a sinistra.
## In volo il bordo libero si solleva verso chi guarda (prospettiva) e la carta
## si incurva: il bordo resta indietro rispetto al centro della pagina.
func _page(ci: CanvasItem, p: Dictionary, off: Vector2) -> void:
	var ang: float = p.angle
	var c := cos(ang)
	var s := sin(ang)
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for k in SEG + 1:
		var u := float(k) / SEG
		# Il bordo è in ritardo sulla rotazione: la pagina si curva.
		var lag := s * 0.45 * u * u * (1.0 if ang < PI * 0.5 else -1.0)
		var a2 := clampf(ang - lag, 0.0, PI)
		var x := u * PAGE_W * cos(a2)
		var lift := LIFT * sin(a2) * u
		var persp := 1.0 + 0.10 * sin(a2) * u       # più vicino = un po' più alto
		top.append(Vector2(x, -PAGE_H * 0.5 * persp - lift) + off)
		bot.append(Vector2(x, PAGE_H * 0.5 * persp - lift * 0.25) + off)
	var showing_front := ang < PI * 0.5
	var face: Color = p.front if showing_front else p.back
	for k in SEG:
		var u0 := float(k) / SEG
		# Luce dalla candela a destra: la pagina girata a metà prende ombra, il
		# bordo vicino al dorso è più scuro, la curva prende un riflesso.
		var dark := (1.0 - u0) * 0.10 + s * 0.22 * (1.0 - u0 * 0.5)
		var col := face.darkened(clampf(dark, 0.0, 0.6))
		if s > 0.2:
			col = col.lerp(Color(1.0, 0.93, 0.78), 0.12 * s * u0)
		_quad(ci, PackedVector2Array([top[k], top[k + 1], bot[k + 1], bot[k]]), col)
	# Bordo della carta.
	var edge := Color(0.55, 0.45, 0.36, 0.5) if not p.cover else Color(0.3, 0.1, 0.14, 0.9)
	ci.draw_polyline(top, edge, 1.2)
	ci.draw_polyline(bot, edge, 1.2)
	ci.draw_line(top[SEG], bot[SEG], edge, 1.2)
	if p.cover and showing_front:
		_cover_art(ci, top, bot)


func _cover_art(ci: CanvasItem, top: PackedVector2Array, bot: PackedVector2Array) -> void:
	var gold := Color("#d9b56a")
	var a := top[1].lerp(bot[1], 0.05)
	var b := top[SEG - 1].lerp(bot[SEG - 1], 0.05)
	var c := top[SEG - 1].lerp(bot[SEG - 1], 0.95)
	var d := top[1].lerp(bot[1], 0.95)
	ci.draw_polyline(PackedVector2Array([a, b, c, d, a]), gold, 3.0)
	var mid := SEG / 2
	var width := absf(top[SEG - 1].x - top[1].x)
	if width < 60.0:
		return
	# Il titolo si schiaccia con la copertina che si alza.
	var sx := width / (PAGE_W * 0.9)
	ci.draw_set_transform(top[mid].lerp(bot[mid], 0.45), 0.0, Vector2(sx, 1.0))
	var f := UiTheme.serif(700)
	ci.draw_string(f, Vector2(-PAGE_W * 0.4, 0), "Il Grande", HORIZONTAL_ALIGNMENT_CENTER, PAGE_W * 0.8, 40, Color(0.95, 0.83, 0.55))
	ci.draw_string(f, Vector2(-PAGE_W * 0.4, 50), "Libro", HORIZONTAL_ALIGNMENT_CENTER, PAGE_W * 0.8, 40, Color(0.95, 0.83, 0.55))
	ci.draw_circle(Vector2(0, 110), 16.0, Color(0.85, 0.68, 0.38, 0.9))
	ci.draw_circle(Vector2(0, 110), 9.0, Color("#6b2a35"))
	ci.draw_set_transform(Vector2.ZERO)


func _left_text(ci: CanvasItem, alpha: float) -> void:
	var ink := Color(0.32, 0.22, 0.22, alpha)
	var x0 := -PAGE_W + 36.0
	ci.draw_string(UiTheme.serif(700), Vector2(x0, -PAGE_H * 0.5 + 62), "Primalba", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, ink)
	for i in 9:
		var w := PAGE_W - 80.0 - (70.0 if i % 3 == 2 else 0.0)
		var y := -PAGE_H * 0.5 + 104.0 + i * 26.0
		ci.draw_line(Vector2(x0, y), Vector2(x0 + w, y), Color(0.4, 0.3, 0.3, 0.32 * alpha), 2.0)
	ci.draw_string(UiTheme.serif_italic(500), Vector2(x0, PAGE_H * 0.5 - 34), "dove il sole tramonta per primo", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, ink)


func _draw_flyers() -> void:
	for f in _flyers:
		var xf := Transform2D(float(f.rot), Vector2(f.pos))
		var w: float = 70.0 * f.size
		var h: float = 94.0 * f.size
		var curl: float = f.curl
		# Pagina come griglia 4x1 incurvata: il bordo destro si arrotola.
		var cols := 4
		for k in cols:
			var u0 := float(k) / cols
			var u1 := float(k + 1) / cols
			var p := PackedVector2Array()
			for uv: Vector2 in [Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1)]:
				var bend: float = curl * uv.x * uv.x
				var x: float = (-0.5 + uv.x) * w * (1.0 - absf(bend) * 0.35)
				var y: float = (-0.5 + uv.y) * h - bend * 26.0 * (uv.y - 0.5) * 2.0 - absf(bend) * 10.0
				p.append(xf * Vector2(x, y))
			var shade := clampf(0.05 + absf(curl) * u0 * 0.35, 0.0, 0.5)
			var col := Color("#efe2c8").darkened(shade)
			col.a = clampf(2.0 - f.t * 0.35, 0.0, 1.0)
			_quad(_fly_layer, p, col)
		# Un filo di bagliore: le pagine portano via la luce.
		var glow := Color(1.0, 0.8, 0.45, 0.25 * clampf(2.0 - f.t * 0.35, 0.0, 1.0))
		_fly_layer.draw_circle(xf * Vector2.ZERO, 30.0 * f.size, glow)


## Quadrilatero disegnato come primitiva: non fallisce quando la pagina è di taglio.
func _quad(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	ci.draw_primitive(pts, PackedColorArray([col, col, col, col]), PackedVector2Array())
