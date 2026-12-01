class_name MapPage
extends Control
## La mappa come una pagina del Grande Libro: i luoghi visitati sono dipinti, quelli
## ancora da scoprire sono schizzi a matita. Dai luoghi visitati si può viaggiare.

signal travel_requested(area: String)

var story: Dictionary
var current := ""
var _time := 0.0
var _font: Font


func _ready() -> void:
	story = Data.load_json("res://data/story.json")
	_font = UiTheme.serif(600)
	custom_minimum_size = Vector2(1080, 520)
	var visited: Array = GameState.data.get("visited", [])
	for m in story.map:
		if visited.has(m.area) and m.area != current:
			var b := Button.new()
			b.text = "Vai"
			b.add_theme_font_size_override("font_size", 24)
			b.position = Vector2(m.pos[0] - 34, m.pos[1] + 34)
			b.pressed.connect(func() -> void: travel_requested.emit(str(m.area)))
			add_child(b)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var paper := Color("#f1e4c8")
	draw_rect(Rect2(20, 10, 1040, 500), paper)
	draw_rect(Rect2(20, 10, 1040, 500), Color("#b89a6a"), false, 4.0)
	var visited: Array = GameState.data.get("visited", [])
	var pts: Array = []
	for m in story.map:
		pts.append(Vector2(m.pos[0], m.pos[1]))
	for i in range(pts.size() - 1):
		_dashed(pts[i], pts[i + 1], Color(0.45, 0.35, 0.3, 0.6))
	for i in story.map.size():
		var m: Dictionary = story.map[i]
		var p: Vector2 = pts[i]
		var seen := visited.has(m.area)
		var col := Color("#7a9a5a") if seen else Color(0.5, 0.48, 0.5, 0.5)
		if m.area == "lago" and seen:
			col = Color("#6a9ac4")
		if m.area == "fungaia" and seen:
			col = Color("#d0704f")
		draw_circle(p, 26.0, col)
		draw_arc(p, 26.0, 0.0, TAU, 32, Color(0.3, 0.22, 0.2, 0.8 if seen else 0.35), 2.0)
		if m.area == current:
			draw_arc(p, 34.0 + sin(_time * 3.0) * 3.0, 0.0, TAU, 32, Color("#e08a3a"), 3.0)
		var label := str(m.name) if seen else "?"
		var w := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(_font, p + Vector2(-w * 0.5, -36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.25, 0.18, 0.16, 1.0 if seen else 0.5))
		if int(m.chapter) > 0:
			var ch := "Capitolo %d" % int(m.chapter)
			var w2 := _font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_string(_font, p + Vector2(-w2 * 0.5, 50 if not seen else 74), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.3, 0.22, 0.2, 0.7))
	draw_string(UiTheme.serif_italic(500), Vector2(40, 495), "I luoghi a matita sono ancora da scrivere.", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.35, 0.28, 0.25, 0.8))


func _dashed(a: Vector2, b: Vector2, c: Color) -> void:
	var n := int(a.distance_to(b) / 14.0)
	for i in n:
		if i % 2 == 0:
			draw_line(a.lerp(b, float(i) / n), a.lerp(b, float(i + 1) / n), c, 3.0)
