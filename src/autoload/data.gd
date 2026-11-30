extends Node
## Accesso centralizzato ai dati di gioco in JSON (config, aree, testi), con cache.
## I contenuti vivono in res://data/: si aggiungono senza toccare il codice.

var language := "it"
var _cache: Dictionary = {}
var _text: Dictionary = {}


func _ready() -> void:
	_text = load_json("res://data/text/%s/ui.json" % language)


func load_json(path: String) -> Variant:
	if _cache.has(path):
		return _cache[path]
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Data: impossibile aprire %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return {}
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK:
		push_error("Data: JSON non valido in %s, riga %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	_cache[path] = json.data
	return json.data


func config(config_name: String) -> Dictionary:
	return load_json("res://data/config/%s.json" % config_name)


func area(id: String) -> Dictionary:
	return load_json("res://data/areas/%s.json" % id)


## Testo localizzato per chiave puntata ("pause.resume"); se manca, torna la chiave
## stessa, così un testo dimenticato si nota subito a schermo.
func text(key: String, args: Array = []) -> String:
	var node: Variant = _text
	for part in key.split("."):
		if node is Dictionary and node.has(part):
			node = node[part]
		else:
			return key
	var s := str(node)
	return s % args if not args.is_empty() else s
