class_name UiTheme
extends RefCounted
## Tema dell'interfaccia: trasparente, caldo, serif per i titoli e font leggibile per i menu.

const SERIF := "res://assets/fonts/CormorantGaramond.ttf"
const SERIF_ITALIC := "res://assets/fonts/CormorantGaramond-Italic.ttf"
const SANS := "res://assets/fonts/Nunito.ttf"

const INK := Color("#fff3e6")
const INK_SOFT := Color(1.0, 0.95, 0.9, 0.7)
const ACCENT := Color("#ffc98f")

static var _fonts: Dictionary = {}


static func font(path: String, weight := 500) -> Font:
	var key := "%s@%d" % [path, weight]
	if _fonts.has(key):
		return _fonts[key]
	var fv := FontVariation.new()
	fv.base_font = load(path)
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	_fonts[key] = fv
	return fv


static func serif(weight := 600) -> Font:
	return font(SERIF, weight)


static func serif_italic(weight := 500) -> Font:
	return font(SERIF_ITALIC, weight)


static func sans(weight := 600) -> Font:
	return font(SANS, weight)


## Applica il tema a tutto il gioco, anche ai controlli dentro i CanvasLayer
## (che non ereditano il tema della finestra).
static func install() -> void:
	var base := ThemeDB.get_default_theme()
	base.merge_with(build())
	base.default_font = sans(600)
	base.default_font_size = 24
	ThemeDB.fallback_font = sans(600)
	ThemeDB.fallback_font_size = 24


static func build() -> Theme:
	var t := Theme.new()
	t.default_font = sans(600)
	t.default_font_size = 24
	t.set_color("font_color", "Label", INK)
	t.set_color("font_shadow_color", "Label", Color(0.15, 0.06, 0.12, 0.45))
	t.set_constant("shadow_offset_x", "Label", 0)
	t.set_constant("shadow_offset_y", "Label", 2)
	t.set_constant("shadow_outline_size", "Label", 6)

	for type in ["Button", "CheckButton"]:
		t.set_font("font", type, serif(600))
		t.set_font_size("font_size", type, 34)
		t.set_color("font_color", type, INK_SOFT)
		t.set_color("font_hover_color", type, INK)
		t.set_color("font_focus_color", type, ACCENT)
		t.set_color("font_pressed_color", type, ACCENT)
		t.set_color("font_hover_pressed_color", type, ACCENT)
		t.set_color("font_disabled_color", type, Color(1, 1, 1, 0.25))
		t.set_color("font_outline_color", type, Color(0.15, 0.06, 0.12, 0.55))
		t.set_constant("outline_size", type, 6)
		var empty := StyleBoxEmpty.new()
		empty.content_margin_top = 6
		empty.content_margin_bottom = 6
		empty.content_margin_left = 18
		empty.content_margin_right = 18
		for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
			t.set_stylebox(state, type, empty)
		var focus := StyleBoxFlat.new()
		focus.bg_color = Color(1, 0.85, 0.65, 0.12)
		focus.set_corner_radius_all(22)
		focus.draw_center = true
		t.set_stylebox("focus", type, focus)
	# Cursori dei volumi: binario sottile e pomello caldo.
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 0.9, 0.8, 0.25)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	track.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = ACCENT
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3
	fill.set_corner_radius_all(3)
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var knob := _knob(Color("#fff3e6"))
	t.set_icon("grabber", "HSlider", knob)
	t.set_icon("grabber_highlight", "HSlider", _knob(ACCENT))
	return t


static func _knob(c: Color) -> Texture2D:
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	for y in 24:
		for x in 24:
			var d := Vector2(x - 11.5, y - 11.5).length()
			img.set_pixel(x, y, Color(c.r, c.g, c.b, clampf(10.5 - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)
