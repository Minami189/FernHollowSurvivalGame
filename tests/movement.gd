extends SceneTree

var failed := false

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	failed = failed or not ok

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world(false)
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	# Constant obstacle for the line-of-sight and dash fixtures.
	world.get_node("Foraging").sites["cell_10_6"].pos = Vector2(1050,520)
	world.get_node("Foraging").site_changed.emit("cell_10_6")
	var player := world.get_node("Player") as CharacterBody2D
	var camera := player.get_node("Camera") as Camera2D
	await physics_frame
	await physics_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/forest.png")
		await physics_frame
	var origin := player.position
	var key := InputEventKey.new()
	key.physical_keycode = KEY_D
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	for i in 30:
		await physics_frame
	check(absf(player.position.x - origin.x - 85) < 0.1, "D moves 85 pixels in half a second")
	check(camera.get_screen_center_position().distance_to(player.position) < 4, "camera follows")
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	await physics_frame
	check(player.velocity.is_zero_approx(), "release stops")
	check(InputMap.action_get_events("toggle_debug")[0].physical_keycode == KEY_F3, "F3 binding")
	var mouse := InputEventMouseMotion.new()
	mouse.position = root.get_visible_rect().size / 2 + Vector2(0,100)
	root.push_input(mouse, true)
	await physics_frame
	check(player.aim.dot(Vector2.DOWN) > 0.99, "mouse aim")
	player.get_node("Desktop").set_physics_process(false)
	var dt := 1.0 / Engine.physics_ticks_per_second
	player.position = origin
	for i in 24:
		player.advance(dt, Vector2.ONE, Vector2.LEFT, false)
		await physics_frame
	check(absf(player.position.distance_to(origin) - 68) < 0.1, "normalized diagonal")
	player.position = origin
	for i in 9:
		player.advance(dt, Vector2.ZERO, Vector2.RIGHT, i == 0)
		await physics_frame
	check(absf(player.position.x - 890) < 0.1, "idle dash toward aim")
	for i in 9:
		player.advance(dt,Vector2.ZERO,Vector2.LEFT,i==0)
		await physics_frame
	check(player.position.distance_to(origin)<0.1,"second dash ready immediately")
	player.advance(dt,Vector2.ZERO,Vector2.UP,true)
	check(player.dash_left<=0.00001,"third dash blocked until three bars refill")
	for i in 55:
		player.advance(dt,Vector2.ZERO,Vector2.UP,false)
		await physics_frame
	player.advance(dt, Vector2.RIGHT, Vector2.UP, true)
	check(player.velocity.x > 500 and player.aim == Vector2.UP, "three bars ready and independent aim")
	await physics_frame
	player.position = Vector2(1000,520)
	for i in 45:
		player.advance(dt, Vector2.RIGHT, Vector2.ZERO, false)
		await physics_frame
	check(absf(player.position.x - 1015) < 0.2, "dash and walk stopped by rock")
	player.position = Vector2(-3170,440)
	for i in 20:
		player.advance(dt, Vector2.LEFT, Vector2.ZERO, false)
		await physics_frame
	check(absf(player.position.x + 3190) < 0.2, "forest boundary")
	world.queue_free()
	await create_timer(0.2).timeout
	quit(1 if failed else 0)
