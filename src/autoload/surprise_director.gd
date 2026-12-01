extends Node
## Direttore delle sorprese.
## Tiene traccia di cosa hai già visto e sceglie un evento adatto al momento (ora,
## meteo, storia, compagno, ritmo). Alterna momenti tranquilli e picchi di meraviglia,
## non ripete una sorpresa finché non hai visto quasi tutte le altre, e lascia spazio:
## mai due sorprese troppo vicine, mai durante scene, dialoghi o momenti delicati.

var cfg: Dictionary
var running := false
var _tick := 0.0
var _busy := false


func _ready() -> void:
	cfg = Data.load_json("res://data/surprises.json")


func _state() -> Dictionary:
	if not GameState.data.has("director") or (GameState.data.director as Dictionary).is_empty():
		GameState.data["director"] = {"cycle": [], "counts": {}, "last_any": -1000.0, "last_peak": -1000.0, "last_intensity": "peak"}
	return GameState.data.director


func _now() -> float:
	return float(GameState.data.get("play_time", 0.0))


## Registra una sorpresa "scritta a mano" (es. la finestra accesa) per il ritmo.
func note(id: String, intensity := "peak") -> void:
	var st := _state()
	st.last_any = _now()
	st.last_intensity = intensity
	if intensity == "peak":
		st.last_peak = _now()
	st.counts[id] = int(st.counts.get(id, 0)) + 1


func _process(delta: float) -> void:
	if not running or get_tree().paused or _busy:
		return
	_tick += delta
	if _tick < float(cfg.tick_seconds):
		return
	_tick = 0.0
	_try()


## Quale evento partirebbe ora (null se nessuno). Separato da _try per i test.
func choose(ignore_chance := false) -> Dictionary:
	var w := World.current
	if w == null or Cinema.playing or Dialogue.active or Narrator.blocking or not w.player.controls_enabled:
		return {}
	var st := _state()
	var now := _now()
	if now - float(st.last_any) < float(cfg.min_gap):
		return {}
	var events: Array = cfg.events
	var cycle: Array = st.cycle
	if cycle.size() >= int(ceil(events.size() * float(cfg.cycle_reset_ratio))):
		st.cycle = cycle.slice(cycle.size() - 2)
		cycle = st.cycle
	var want := "peak" if st.last_intensity == "calm" and now - float(st.last_peak) >= float(cfg.peak_gap) else "calm"
	var fresh := []
	for e in events:
		if not cycle.has(e.id) and Conditions.check(e.get("when", {})):
			fresh.append(e)
	if fresh.is_empty():
		return {}
	var matching := fresh.filter(func(e: Dictionary) -> bool: return e.intensity == want)
	var pool := matching if not matching.is_empty() else fresh
	if not ignore_chance and randf() > float(cfg.chance_per_tick):
		return {}
	var total := 0.0
	var weights := []
	for e in pool:
		var wt := float(e.weight) * float(e.get("rare", 1.0)) * (2.0 if int(st.counts.get(e.id, 0)) == 0 else 1.0)
		weights.append(wt)
		total += wt
	var r := randf() * total
	for i in pool.size():
		r -= weights[i]
		if r <= 0.0:
			return pool[i]
	return pool[-1]


func _try() -> void:
	var ev := choose()
	if ev.is_empty():
		return
	if ev.get("cinematic", false) and not Cinema.allows_event():
		return
	await play(ev)


func play(ev: Dictionary) -> void:
	_busy = true
	var st := _state()
	st.cycle.append(ev.id)
	note(str(ev.id), str(ev.intensity))
	await World.current.surprise_events.play(str(ev.id))
	st.last_any = _now()
	_busy = false
