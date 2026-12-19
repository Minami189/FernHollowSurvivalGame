extends SceneTree

const Survival = preload("res://scripts/survival.gd")
var config := preload("res://data/survival.tres")
var failed := false

func check(ok: bool, title: String) -> void:
	print("PASS " if ok else "FAIL ", title)
	failed = failed or not ok

func _initialize() -> void:
	run.call_deferred()

func press(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)

func capture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/" + label + ".png")

func run() -> void:
	var s := Survival.new(config)
	s.bag.insert(preload("res://scripts/pack.gd").make("wood",6))
	s.fuel = 1080
	s.advance(960,false,999)
	check(s.night and s.elapsed == 0 and s.fuel == 120 and s.hunger == 36,"sunset and idle drain")
	check(s.safe(170) and not s.safe(170.1), "light boundary")
	var saved := s.snapshot()
	s.advance(121,true,0)
	check(s.fuel == 0 and s.exposure == 1 and s.health == 100, "fuel expiry partway through step")
	check(not s.refuel(90) and s.refuel(10) and s.wood == 5 and s.fuel == 120, "proximity and wood cost")
	s.advance(0.1,false,0)
	check(s.exposure == 0, "relighting clears danger")
	s.restore(saved)
	check(s.snapshot() == saved,"survival snapshot round trip")
	for i in 4:
		s.refuel(0)
	s.advance(240,false,0)
	check(s.day == 2 and not s.night and s.health == 100, "safe night until dawn")
	s = Survival.new(config)
	s.health = 50
	s.advance(30,true,0)
	check(s.hunger == 96 and s.health == 50,"movement hunger without passive healing")
	s.hunger = 60
	s.advance(10,false,0)
	check(s.health == 50,"no regeneration below threshold")
	s.hunger = 0
	s.advance(10,false,0)
	check(s.health == 30,"starvation damage")
	s.advance(30,false,0)
	check(s.health == 0 and s.cause == "Starvation","starvation death")
	s = Survival.new(config)
	s.night = true
	s.advance(2.99,false,180)
	check(s.health == 100 and s.exposure > 2.9,"warning before damage")
	s.advance(0.1,false,170)
	s.advance(2.9,false,171)
	check(s.health == 100 and s.exposure == 2.9,"returning to light resets grace")
	s.advance(2.1,false,171)
	check(s.health == 50,"five second darkness hit")
	s.advance(5,false,171)
	check(s.health == 0,"second darkness deadline")
	var world := preload("res://tests/fixture.gd").world(true)
	root.add_child(world)
	current_scene = world
	await physics_frame
	await physics_frame
	var session := world.get_node("Session")
	s = session.state
	await capture("day")
	press(KEY_E)
	check(world.get_node("Foraging").opened and s.wood==6,"E opens inventory without refueling")
	press(KEY_C)
	check(world.get_node("Foraging").crafting_open,"C switches to crafting")
	press(KEY_E)
	check(world.get_node("Foraging").opened and not world.get_node("Foraging").crafting_open,"E switches to pack")
	press(KEY_E)
	check(not world.get_node("Foraging").opened,"E closes pack")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	await physics_frame
	await physics_frame
	check(s.wood == 5 and s.fuel > 830,"F adds one log")
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	var bench = world.get_node("Garden").spawn("bench_kit",Vector2(800,440),false)
	press(KEY_F)
	check(world.get_node("Foraging").active_station=="Workbench" and s.wood==5,"F uses closer station once")
	press(KEY_F)
	world.get_node("Garden").remove(bench)
	press(KEY_P)
	var before := s.snapshot()
	await physics_frame
	await physics_frame
	check(paused and before == s.snapshot(),"pause freezes simulation")
	press(KEY_P)
	press(KEY_T)
	check(session.speed == 20,"debug acceleration")
	press(KEY_T)
	press(KEY_N)
	await physics_frame
	await physics_frame
	check(s.night and s.safe(session.distance()),"night in firelight")
	await capture("night")
	world.get_node("Player").position.x += 150
	await physics_frame
	await physics_frame
	check(s.exposure > 0,"world position enables warning")
	await capture("warning")
	press(KEY_B)
	check(not s.night and s.exposure == 0,"debug daylight")
	press(KEY_N)
	s.health = 50
	s.exposure = 4.999
	await physics_frame
	await physics_frame
	check(paused and s.health == 0,"death stops run")
	press(KEY_R)
	await process_frame
	await process_frame
	check(not paused and current_scene == world and s.day==1 and not s.night,"restart resumes dawn in place")
	check(s.health==100 and s.wood==6 and s.exposure==0 and world.get_node("Player").position==Vector2(800,480),"rollback restores pre-refuel gear and position")
	current_scene.queue_free()
	await create_timer(0.2).timeout
	quit(1 if failed else 0)
