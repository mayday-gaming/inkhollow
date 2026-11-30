extends Node
## Meteo: un tipo alla volta (sereno, pioggia, vento, nebbia, neve) con intensità che
## sale e scende dolcemente. Accumula "bagnato" con la pioggia e "freddo" con la neve,
## che il mondo usa per far crescere funghi e gelare l'acqua.

signal changed(kind: String)
signal rainbow_started
signal shooting_star

const KINDS := ["clear", "rain", "wind", "fog", "snow"]

var cfg: Dictionary
var kind := "clear"
var intensity := 0.0
var wetness := 0.0
var cold := 0.0
var rainbow := 0.0
var wind_dir := 1.0
var running := false

var _phase := "hold"          # "rise", "hold", "fall"
var _timer := 0.0
var _time := 0.0
var _star_timer := 20.0


func _ready() -> void:
	cfg = Data.config("weather")
	_timer = float(cfg.first_change_after)


func _process(delta: float) -> void:
	_time += delta
	RenderingServer.global_shader_parameter_set("wind_strength", wind_strength())
	if not running or get_tree().paused:
		return
	var ramp := 1.0 / float(cfg.ramp_seconds)
	match _phase:
		"rise":
			intensity = move_toward(intensity, 1.0, ramp * delta)
			if intensity >= 1.0:
				_phase = "hold"
		"hold":
			_timer -= delta
			if _timer <= 0.0:
				_phase = "fall"
		"fall":
			intensity = move_toward(intensity, 0.0, ramp * delta)
			if intensity <= 0.0:
				if kind == "rain" and TimeOfDay.sun_progress() > 0.05 and randf() < float(cfg.rainbow_chance):
					rainbow = 1.0
					rainbow_started.emit()
				_begin(_pick_next())

	wetness = clampf(wetness + (float(cfg.wetness_rate) * rain_amount() - float(cfg.dry_rate) * (1.0 - rain_amount())) * delta, 0.0, 1.0)
	cold = clampf(cold + (float(cfg.cold_rate) * snow_amount() - float(cfg.thaw_rate) * (1.0 - snow_amount())) * delta, 0.0, 1.0)
	rainbow = maxf(rainbow - delta / float(cfg.rainbow_seconds), 0.0)

	if TimeOfDay.is_night() and overcast() < 0.3:
		_star_timer -= delta
		if _star_timer <= 0.0:
			_star_timer = randf_range(cfg.shooting_star_interval[0], cfg.shooting_star_interval[1])
			shooting_star.emit()


func _pick_next() -> String:
	var weights := {}
	var total := 0.0
	var night := TimeOfDay.is_night()
	for k in cfg.kinds:
		var w := float(cfg.kinds[k].weight)
		if night:
			w *= float(cfg.night_weights.get(k, 1.0))
		if k == kind:
			w *= 0.35  # raramente due volte di fila
		weights[k] = w
		total += w
	var r := randf() * total
	for k in weights:
		r -= weights[k]
		if r <= 0.0:
			return k
	return "clear"


func _begin(k: String) -> void:
	kind = k
	_phase = "rise"
	var d: Array = cfg.kinds[k].duration
	_timer = randf_range(float(d[0]), float(d[1]))
	if k == "wind":
		wind_dir = 1.0 if randf() < 0.5 else -1.0
	changed.emit(kind)


## Imposta subito un tipo di meteo (usato dal Laboratorio e dal caricamento).
func force(k: String, immediate := true) -> void:
	_begin(k)
	if immediate:
		intensity = 1.0 if k != "clear" else 0.0
		_phase = "hold"
		if k == "rain":
			wetness = maxf(wetness, 0.75)
		if k == "snow":
			cold = maxf(cold, 0.8)


func amount(k: String) -> float:
	return intensity if kind == k else 0.0


func rain_amount() -> float:
	return amount("rain")


func snow_amount() -> float:
	return amount("snow")


func fog_density() -> float:
	var morning := 0.35 * clampf(1.0 - absf(TimeOfDay.time - 0.27) / 0.06, 0.0, 1.0)
	return maxf(amount("fog"), morning)


func snow_cover() -> float:
	return cold


## Quanto il cielo è coperto (scurisce la luce e attenua il controluce).
func overcast() -> float:
	return maxf(rain_amount() * 0.85, maxf(snow_amount() * 0.6, amount("fog") * 0.5))


## Vento orizzontale: una brezza costante leggera più le raffiche del tipo "vento".
func wind_vector() -> Vector2:
	var gust := 0.75 + 0.25 * sin(_time * 0.9) * sin(_time * 0.37 + 1.0)
	var strong := amount("wind") * gust * wind_dir
	var weather_push := (rain_amount() * 0.25 + snow_amount() * 0.15) * wind_dir
	return Vector2(strong + weather_push, 0.0)


func wind_strength() -> float:
	return clampf(absf(wind_vector().x), 0.0, 1.0)


func to_dict() -> Dictionary:
	return {"kind": kind, "intensity": intensity, "wetness": wetness, "cold": cold, "timer": _timer, "phase": _phase, "wind_dir": wind_dir}


func from_dict(d: Dictionary) -> void:
	if d.is_empty():
		return
	kind = str(d.get("kind", "clear"))
	intensity = float(d.get("intensity", 0.0))
	wetness = float(d.get("wetness", 0.0))
	cold = float(d.get("cold", 0.0))
	_timer = float(d.get("timer", 60.0))
	_phase = str(d.get("phase", "hold"))
	wind_dir = float(d.get("wind_dir", 1.0))
