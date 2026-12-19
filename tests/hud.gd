extends SceneTree

var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	failed = failed or not ok

func capture(title: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+title+".png")

func click(point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event,true)

func run() -> void:
	var world := preload("res://tests/fixture.gd").world(true)
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	var ui := world.get_node("Overlay/PackUI")
	var guide := world.get_node("Overlay/Guide")
	var f := world.get_node("Foraging")
	var s = f.session.state
	s.health = 74
	s.hunger = 54
	s.elapsed = 210
	await capture("FieldHUD")
	click(ui.shortcut_point("V"))
	check(paused and guide.page==1,"map icon")
	guide.show_page(0)
	f.bag.insert(f.Pack.make("vine",2))
	click(ui.shortcut_point("C"))
	check(f.crafting_open and f.active_station=="","craft icon")
	await capture("CraftHUD")
	f._menu("")
	click(ui.shortcut_point("E"))
	check(f.opened and not f.crafting_open,"pack icon")
	await capture("PackHUD")
	f._menu("")
	world.get_node("Overlay/HUD").finds.clear()
	s.night = true
	s.elapsed = 374
	s.fuel = 90
	f.selected = 5
	await capture("NightHUD")
	s.fuel = 0
	s.hunger = 0
	await capture("EmptyHUD")
	world.queue_free()
	await create_timer(0.2).timeout
	quit(1 if failed else 0)
