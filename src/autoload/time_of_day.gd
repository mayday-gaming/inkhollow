extends Node
## Ciclo giorno/notte. `time` va da 0 a 1 (0 = mezzanotte). I colori di cielo, luce
## ambiente, foschia e controluce si interpolano tra i keyframe di data/config/time_of_day.json.

signal phase_changed(phase: String)

var cfg: Dictionary
var time := 0.7
var day_length := 960.0
var speed := 1.0
var running := false          # avanza solo durante il gioco
var phase := ""

var _keys: Array = []
var _cache: Dictionary = {}
var _cache_time := -1.0


func _ready() -> void:
	cfg = Data.config("time_of_day")
	day_length = float(cfg.day_length_seconds)
	time = float(cfg.start_time)
	for k in cfg["keys"]:
		var key := {"t": float(k.t), "name": str(k.name)}
		for field in ["sky_top", "sky_mid", "sky_low", "ambient", "haze", "rim", "clouds"]:
			key[field] = Color(k[field])
		for field in ["haze_amount", "rim_strength", "stars", "lights"]:
			key[field] = float(k[field])
		_keys.append(key)


func _process(delta: float) -> void:
	if not running or get_tree().paused:
		return
	time = fmod(time + delta * speed / day_length, 1.0)


func set_time(t: float) -> void:
	time = fposmod(t, 1.0)
	_cache_time = -1.0


## Stato interpolato all'ora corrente (calcolato una volta per valore di `time`).
func sample() -> Dictionary:
	if is_equal_approx(_cache_time, time):
		return _cache
	var ia := 0
	for i in _keys.size():
		if _keys[i].t <= time:
			ia = i
	var a: Dictionary = _keys[ia]
	var b: Dictionary = _keys[(ia + 1) % _keys.size()]
	var span := fposmod(float(b.t) - float(a.t), 1.0)
	var f := fposmod(time - float(a.t), 1.0) / (span if span > 0.0 else 1.0)
	f = f * f * (3.0 - 2.0 * f)
	var out := {}
	for k in a:
		if a[k] is Color:
			out[k] = (a[k] as Color).lerp(b[k], f)
		elif a[k] is float:
			out[k] = lerpf(a[k], b[k], f)
	out["name"] = a.name if f < 0.5 else b.name
	if out.name != phase:
		phase = out.name
		phase_changed.emit(phase)
	_cache = out
	_cache_time = time
	return out


func is_night() -> bool:
	return float(sample().stars) > 0.6


## Avanzamento del sole sull'arco (0 all'alba, 1 al tramonto), -1 se è notte.
func sun_progress() -> float:
	var rise := float(cfg.sun.rise)
	var sunset := float(cfg.sun.set)
	if time < rise - 0.02 or time > sunset + 0.02:
		return -1.0
	return (time - rise) / (sunset - rise)


func moon_progress() -> float:
	var sunset := float(cfg.sun.set)
	var rise := float(cfg.sun.rise)
	var t := fposmod(time - sunset, 1.0)
	var len := fposmod(rise - sunset, 1.0)
	return t / len if t <= len else -1.0


## Posizione del sole/luna in coordinate schermo (1280x720).
static func arc_position(u: float) -> Vector2:
	return Vector2(lerpf(-80.0, 1360.0, u), 470.0 - sin(u * PI) * 390.0)


func sun_screen() -> Vector2:
	var u := sun_progress()
	return arc_position(clampf(u, 0.0, 1.0)) if u >= 0.0 else Vector2(640, 1200)


func moon_screen() -> Vector2:
	var u := moon_progress()
	return arc_position(clampf(u, 0.0, 1.0)) if u >= 0.0 else Vector2(640, 1200)


## Controluce per un personaggio: direzione verso la sorgente, colore e intensità.
## Più forte con il sole basso, più debole e fredda di notte con la luna.
func rim_light(_global_pos: Vector2) -> Dictionary:
	var s := sample()
	var from := Vector2(640, 470)
	var src := sun_screen() if sun_progress() >= 0.0 else moon_screen()
	var dir := (src - from).normalized() if src.y < 1000.0 else Vector2(0, -1)
	var strength: float = s.rim_strength * (1.0 - 0.6 * Weather.overcast())
	return {"dir": dir, "color": s.rim, "strength": strength}
