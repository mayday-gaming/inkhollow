extends Node
## Bacheca degli eventi di gioco: chi fa qualcosa lo annuncia qui, e narratore,
## quest, compagno e direttore delle sorprese ascoltano.

signal fired(event_name: String, data: Dictionary)


func emit_event(event_name: String, data: Dictionary = {}) -> void:
	fired.emit(event_name, data)
