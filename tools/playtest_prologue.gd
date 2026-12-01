extends Node
## Screenshot del prologo (non esportato).

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UiTheme.install()
	Settings.values["text_speed"] = 3.0
	DirAccess.make_dir_recursive_absolute("/tmp/prologo")
	SceneRouter.fade_in(0.01)
	add_child(load("res://scenes/prologue/prologue.tscn").instantiate())
	for i in 62:
		await get_tree().create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/prologo/%02d.png" % i)
