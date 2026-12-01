class_name Conditions
extends RefCounted
## Condizioni dichiarate nei dati ("when": {...}) per varianti di scene, battute,
## dialoghi ed eventi sorpresa. Tutte le chiavi presenti devono essere vere.

static func check(when: Variant) -> bool:
	if not when is Dictionary or when.is_empty():
		return true
	for key in when:
		if not _one(str(key), when[key]):
			return false
	return true


static func _one(key: String, v: Variant) -> bool:
	match key:
		"night": return TimeOfDay.is_night() == bool(v)
		"time": return TimeOfDay.phase == str(v)
		"not_time": return TimeOfDay.phase != str(v)
		"weather":
			var kind := Weather.kind if Weather.intensity > 0.3 else "clear"
			return kind == str(v)
		"flag": return bool(GameState.flag(str(v)))
		"not_flag": return not bool(GameState.flag(str(v)))
		"seen": return GameState.has_seen(str(v))
		"not_seen": return not GameState.has_seen(str(v))
		"affinity_min": return affinity() >= float(v)
		"affinity_max": return affinity() <= float(v)
		"fog_min": return Weather.fog_density() >= float(v)
		"wind_min": return Weather.wind_strength() >= float(v)
		"rainbow_min": return Weather.rainbow >= float(v)
		"idle_min": return World.current != null and World.current.player.idle_time >= float(v)
		"remembers": return (GameState.data.get("companion", {}).get("memories", []) as Array).has(str(v))
		"quest_active":
			var q: Dictionary = GameState.data.get("quests", {}).get(str(v), {})
			return not q.is_empty() and not q.get("done", false)
		"quest_done": return bool(GameState.data.get("quests", {}).get(str(v), {}).get("done", false))
		"counter_min": return int(GameState.data.get("counters", {}).get(str(v.name), 0)) >= int(v.value)
	push_warning("Conditions: chiave sconosciuta %s" % key)
	return true


static func affinity() -> float:
	return float(GameState.data.get("companion", {}).get("affinity", 0.0))
