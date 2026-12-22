extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func escape() -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = down
		root.push_input(event,true)

func click(p: Vector2) -> void:
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = p
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		root.push_input(e,true)

func capture(label: String) -> void:
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://"+label+".png")

func run() -> void:
	if FileAccess.file_exists("user://preferences.cfg"):
		push_error("Run with a fresh test profile")
		quit(1)
		return
	var world := preload("res://scenes/main.tscn").instantiate()
	world.play_intro = false
	root.add_child(world)
	await process_frame
	var ui = world.get_node("Overlay/Guide")
	var f = ui.field
	var book = ui.book
	var journal = world.get_node("Journal")
	var net = world.get_node_or_null("Coop")
	if net:
		for i in 600:
			await physics_frame
			if net.ready_to_play and net.roster.size()==2:
				break
		assert(net.roster.size()==2)
	f.collect(f.Pack.make("stick"))
	f.collect(f.Pack.make("sword"))
	await capture("Hud")
	click(book.shortcut(ui.size).get_center())
	assert(ui.page==7)
	click(ui.origin()+book.cell(book.ids.find("stick")).get_center())
	assert(book.selected=="stick" and f.read_items.has("stick") and not f.read_items.has("sword"))
	assert(book.recipes.size()>3 and book.recipes[0][0]=="sword")
	await capture("Book")
	click(ui.origin()+Vector2(287,88))
	assert(book.ids==["sword"])
	click(ui.origin()+Vector2(450,310))
	assert(book.selected=="sword" and f.read_items.has("sword"))
	click(ui.origin()+Vector2(287,88))
	assert(book.ids.is_empty())
	escape()
	assert(ui.page==0 and not paused)
	escape()
	await capture("Pause")
	if net:
		assert(net.menu.opened and not paused)
		click(net.menu.buttons.settings.get_center())
	else:
		assert(journal.panel.visible and paused)
		click(journal.buttons.settings.get_center())
	assert(ui.page==8)
	click(ui.origin()+Vector2(210,175))
	click(ui.origin()+Vector2(513,263))
	click(ui.origin()+book.SKIP.get_center())
	assert(not f.guiding() and not f.summoned_once and not f.guided_lock(5))
	assert(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")) and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Game")))
	await capture("Settings")
	click(ui.origin()+Vector2(591,87))
	assert(ui.page==0 and (net.menu.opened if net else journal.panel.visible))
	escape()
	assert(not paused and not journal.panel.visible and (not net or not net.menu.opened))
	book.Pref.load_settings()
	assert(book.Pref.skip and book.Pref.levels==[0,126])
	DirAccess.remove_absolute("user://preferences.cfg")
	if net:
		print("PASS multiplayer book and live room settings")
		for i in (85 if net.host else 10):
			await physics_frame
		quit()
		return
	var record: Dictionary = journal.snapshot()
	f.read_items.clear()
	journal.restore(record)
	assert(f.read_items.has("stick"))
	record.field.erase("read_items")
	assert(journal.check.valid(record))
	print("PASS field book, volume controls, tutorial and legacy saves")
	quit()
