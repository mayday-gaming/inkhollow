extends Node
## Preferenze del giocatore, salvate a parte rispetto alle partite.

signal changed(key: String)

const PATH := "user://settings.json"
const DEFAULTS := {
	"reduce_motion": false,
	"fullscreen": false,
	"music_volume": 0.8,
	"sfx_volume": 0.9,
	"text_speed": 1.0,
}

var values: Dictionary = DEFAULTS.duplicate()


func _ready() -> void:
	_load()
	_apply_window()


func get_value(key: String) -> Variant:
	return values.get(key, DEFAULTS.get(key))


func set_value(key: String, value: Variant) -> void:
	values[key] = value
	if key == "fullscreen":
		_apply_window()
	_save()
	changed.emit(key)


## 0 con "movimenti ridotti", 1 altrimenti: moltiplica oscillazioni e scossoni di camera.
func motion_scale() -> float:
	return 0.0 if get_value("reduce_motion") else 1.0


func _apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if get_value("fullscreen") else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)


func _load() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(f.get_as_text()) if f else null
	if parsed is Dictionary:
		for k in DEFAULTS:
			if parsed.has(k):
				values[k] = parsed[k]


func _save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(values, "\t"))
