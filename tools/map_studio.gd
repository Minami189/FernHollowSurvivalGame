extends SceneTree

func _initialize() -> void:
	root.title = "Fern Hollow   •   Map Studio"
	root.content_scale_size = Vector2i(1360,800)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	show_editor.call_deferred()

func show_editor() -> void:
	var editor := preload("res://tools/studio_ui.gd").new()
	root.add_child(editor)
	editor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if OS.get_cmdline_user_args().has("--preview"):
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("APPDATA")+"/studio.png")
		quit()
