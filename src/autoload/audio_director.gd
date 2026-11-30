extends Node
## Regia del suono.
## Musica adattiva: tutti gli strati di un tema partono insieme e restano in sincrono;
## il gioco ne alza e abbassa il volume (giorno/notte, movimento, pioggia, panorama).
## Ambienti in loop guidati da meteo e ora; effetti con un piccolo pool di voci.
## Ogni file è sostituibile con tracce vere dello stesso nome (vedi data/config/audio.json).

const VOICES := 12

var cfg: Dictionary
var panorama := false          # i momenti panorama fanno crescere il coro
var activity := 0.0            # 0..1, quanto il giocatore si sta muovendo/esplorando
var energy := 0.0              # 0..1, corsa e salti

var _music: Dictionary = {}    # strato -> AudioStreamPlayer
var _music_db: Dictionary = {} # strato -> volume base in dB
var _music_gain: Dictionary = {}
var _theme := ""
var _amb: Dictionary = {}
var _amb_db: Dictionary = {}
var _amb_gain: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _sfx_cache: Dictionary = {}
var _title_mode := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cfg = Data.config("audio")
	_setup_buses()
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_voices.append(p)
	var amb: Dictionary = cfg.ambience
	for name in amb.loops:
		var p := AudioStreamPlayer.new()
		p.bus = "Ambience"
		p.stream = _looping(load(str(amb.path) + name + ".ogg"))
		p.volume_db = -80.0
		add_child(p)
		_amb[name] = p
		_amb_db[name] = float(amb.loops[name])
		_amb_gain[name] = 0.0
	Settings.changed.connect(_on_setting)
	_apply_volumes()


func _setup_buses() -> void:
	for bus in ["Music", "SFX", "Ambience"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "SFX" if bus == "Ambience" else "Master")


func _on_setting(key: String) -> void:
	if key in ["music_volume", "sfx_volume"]:
		_apply_volumes()


func _apply_volumes() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(float(Settings.get_value("music_volume")), 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(float(Settings.get_value("sfx_volume")), 0.0001)))


func _looping(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	return stream


## Avvia gli strati di un tema (se non è già quello in corso). In copertina il tema
## suona più spoglio e senza ambienti.
func play_theme(theme: String, title_mode := false) -> void:
	_title_mode = title_mode
	if theme == _theme:
		return
	for p in _music.values():
		p.queue_free()
	_music.clear()
	_theme = theme
	var def: Dictionary = cfg.music.get(theme, {})
	if def.is_empty():
		return
	for stem in def.stems:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.stream = _looping(load(str(def.path) + stem + ".ogg"))
		p.volume_db = -80.0
		add_child(p)
		_music[stem] = p
		_music_db[stem] = float(def.stems[stem])
		_music_gain[stem] = 0.0
	for p in _music.values():
		p.play()  # tutti nello stesso frame: restano allineati


func _process(delta: float) -> void:
	var tod := TimeOfDay.sample()
	var night := clampf(float(tod.stars) * 1.2, 0.0, 1.0)
	var rain := Weather.rain_amount()
	var targets := {
		"day_pad": 1.0 - night,
		"night_pad": night,
		"day_melody": (1.0 - night) * clampf(0.35 + activity, 0.0, 1.0) * (1.0 - rain * 0.6),
		"night_melody": night * clampf(0.5 + activity * 0.5, 0.0, 1.0),
		"pizz": energy * (1.0 - night * 0.5) * (0.0 if _title_mode else 1.0),
		"rain_piano": rain,
		"choir": 1.0 if panorama else 0.0,
	}
	if _title_mode:
		targets.day_melody = 0.8 * (1.0 - night)
	var k := 1.0 - exp(-delta / float(cfg.layer_fade))
	for stem in _music:
		var target := float(targets.get(stem, 0.0))
		var speed := k * (0.35 if stem == "choir" else 1.0)  # il coro cresce piano
		_music_gain[stem] = lerpf(_music_gain[stem], target, speed)
		_music[stem].volume_db = _music_db[stem] + linear_to_db(maxf(_music_gain[stem], 0.0001))

	var world_on := GameState.is_active() and not _title_mode
	var amb_targets := {
		"wind": maxf(Weather.wind_strength(), Weather.snow_amount() * 0.4) if world_on else 0.0,
		"rain": rain if world_on else 0.0,
		"birds": (1.0 - night) * (1.0 - rain) * (1.0 - Weather.snow_amount()) if world_on else 0.0,
		"crickets": night * (1.0 - rain) * (1.0 - Weather.snow_amount()) if world_on else 0.0,
	}
	for name in _amb:
		_amb_gain[name] = lerpf(_amb_gain[name], amb_targets[name], 1.0 - exp(-delta / 1.5))
		var p: AudioStreamPlayer = _amb[name]
		var audible: bool = _amb_gain[name] > 0.01
		if audible and not p.playing:
			p.play(randf() * 10.0)
		elif not audible and p.playing:
			p.stop()
		p.volume_db = _amb_db[name] + linear_to_db(maxf(_amb_gain[name], 0.0001))

	activity = move_toward(activity, 0.0, delta * 0.08)
	energy = move_toward(energy, 0.0, delta * 0.25)


## Segnala movimento ed energia (chiamato dal protagonista).
func feel(moving: bool, running: bool, delta: float) -> void:
	if moving:
		activity = minf(activity + delta * 0.25, 1.0)
	if running:
		energy = minf(energy + delta * 0.6, 1.0)


func sfx(name: String, _pos := Vector2.ZERO, opts: Dictionary = {}) -> void:
	var stream := _sfx(name)
	if stream == null:
		return
	var p := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	p.stream = stream
	p.volume_db = float(opts.get("volume", -4.0))
	p.pitch_scale = float(opts.get("pitch", randf_range(0.94, 1.06)))
	p.play()


func footstep(surface: String, pos: Vector2, run: bool) -> void:
	var name := "step_%s_%d" % [surface, randi() % 3]
	if not ResourceLoader.exists(str(cfg.sfx_path) + name + ".wav"):
		name = "step_grass_%d" % (randi() % 3)
	var vol := float(cfg.step_volume) + (3.0 if run else 0.0)
	if Weather.rain_amount() > 0.4 and surface in ["grass", "dirt"]:
		sfx("step_water_%d" % (randi() % 3), pos, {"volume": vol - 6.0})
	sfx(name, pos, {"volume": vol, "pitch": randf_range(0.9, 1.1)})


## Nota di carillon (nome tipo "do5", "mi5", "sol5").
func note(note_name: String, volume := -3.0) -> void:
	var semis := {"do": 0, "re": 2, "mi": 4, "fa": 5, "sol": 7, "la": 9, "si": 11}
	var base := note_name.rstrip("0123456789")
	var octave := int(note_name.substr(base.length())) if note_name.length() > base.length() else 5
	var st: int = semis.get(base, 0) + (octave - 5) * 12
	sfx("musicbox", Vector2.ZERO, {"volume": volume, "pitch": pow(2.0, st / 12.0)})


func _sfx(name: String) -> AudioStream:
	if _sfx_cache.has(name):
		return _sfx_cache[name]
	var path := str(cfg.sfx_path) + name + ".wav"
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	_sfx_cache[name] = s
	return s
