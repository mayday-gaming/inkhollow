extends Node
## Stato della partita in corso: un solo dizionario serializzabile.
## Tutto ciò che deve sopravvivere a un salvataggio vive in `data`.

const SAVE_VERSION := 1
const START_AREA := "primalba"

var slot := -1
var data: Dictionary = {}


func is_active() -> bool:
	return slot >= 0


static func blank() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"area": START_AREA,
		"player": {},
		"checkpoint": {},
		"flags": {},
		"surprises_seen": [],
		"notes": [],
		"world": {},
		"play_time": 0.0,
		"created_at": Time.get_unix_time_from_system(),
		"saved_at": 0.0,
	}


func new_game(p_slot: int) -> void:
	slot = p_slot
	data = blank()


func adopt(p_slot: int, loaded: Dictionary) -> void:
	slot = p_slot
	data = loaded


func flag(flag_name: String, default: Variant = false) -> Variant:
	return data.get("flags", {}).get(flag_name, default)


func set_flag(flag_name: String, value: Variant = true) -> void:
	data["flags"][flag_name] = value


func has_seen(surprise_id: String) -> bool:
	return data.get("surprises_seen", []).has(surprise_id)


func mark_seen(surprise_id: String) -> void:
	if not has_seen(surprise_id):
		data["surprises_seen"].append(surprise_id)


func set_checkpoint(area_id: String, checkpoint_id: String, pos: Vector2) -> void:
	data["checkpoint"] = {"area": area_id, "id": checkpoint_id, "x": pos.x, "y": pos.y}


func set_player(area_id: String, pos: Vector2, facing: int) -> void:
	data["area"] = area_id
	data["player"] = {"x": pos.x, "y": pos.y, "facing": facing}
