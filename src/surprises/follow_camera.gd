extends Node2D
## Segue la camera (per emettitori temporanei attaccati allo schermo).

var camera: Camera2D


func _process(_delta: float) -> void:
	if camera:
		global_position = camera.global_position
