extends Node
## Salvataggi su file JSON versionati, 3 slot in user://.
## Scrittura atomica (file temporaneo + rinomina) per non perdere una fiaba a metà.

signal saved(slot: int)

const SLOTS := 3


func slot_path(i: int) -> String:
	return "user://slot_%d.json" % i


func save_slot(i: int) -> bool:
	if i < 0:
		return false
	var d: Dictionary = GameState.data.duplicate(true)
	d["saved_at"] = Time.get_unix_time_from_system()
	var path := slot_path(i)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("SaveSystem: impossibile scrivere %s" % tmp)
		return false
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
	if DirAccess.rename_absolute(tmp, path) != OK:
		# Alcuni filesystem (es. web) non amano le rinomine: scrittura diretta.
		var direct := FileAccess.open(path, FileAccess.WRITE)
		if direct == null:
			return false
		direct.store_string(JSON.stringify(d, "\t"))
		direct.close()
		DirAccess.remove_absolute(tmp)
	GameState.data["saved_at"] = d["saved_at"]
	saved.emit(i)
	return true


func autosave() -> bool:
	return save_slot(GameState.slot) if GameState.is_active() else false


func load_slot(i: int) -> Dictionary:
	var path := slot_path(i)
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(f.get_as_text()) if f else null
	if not parsed is Dictionary:
		push_warning("SaveSystem: slot %d illeggibile, lo ignoro" % i)
		return {}
	return _migrate(parsed)


func slot_info(i: int) -> Dictionary:
	var d := load_slot(i)
	if d.is_empty():
		return {}
	return {"area": d.get("area", ""), "play_time": float(d.get("play_time", 0.0)), "saved_at": float(d.get("saved_at", 0.0))}


func latest_slot() -> int:
	var best := -1
	var best_time := -1.0
	for i in SLOTS:
		var info := slot_info(i)
		if not info.is_empty() and info.saved_at > best_time:
			best = i
			best_time = info.saved_at
	return best


static func format_time(seconds: float) -> String:
	var m := int(seconds / 60.0)
	return "%dh %02dm" % [m / 60, m % 60]


## Porta un salvataggio di una versione precedente al formato attuale:
## i campi mancanti prendono il valore di una partita nuova.
func _migrate(d: Dictionary) -> Dictionary:
	var fresh := GameState.blank()
	for k in fresh:
		if not d.has(k):
			d[k] = fresh[k]
	d["version"] = GameState.SAVE_VERSION
	return d
