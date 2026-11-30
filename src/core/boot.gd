extends Node
## Primo nodo eseguito: prepara il tema e apre la copertina.

func _ready() -> void:
	UiTheme.install()
	await get_tree().process_frame
	SceneRouter.goto("res://scenes/title/title.tscn", 0.2)
