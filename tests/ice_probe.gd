extends SceneTree

const Atlas = preload("res://scripts/atlas.gd")
var failed := false

func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	failed = failed or not ok

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world()
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var arena := world.get_node("Combat")
	var boss: CharacterBody2D = arena.get_node("queen")
	var player := world.get_node("Player")
	var center: Vector2 = boss.home
	var f := world.get_node("Foraging")
	check(f.sites.size()==387 and hash(f.sites.keys())==2013529242,"original save site layout")
	var clear := true
	for i in 72:
		var direction := Vector2.RIGHT.rotated(i*TAU/72)
		if player.test_move(Transform2D(0,center),direction*312):
			clear = false
	check(clear,"unbroken inner fighting space")
	arena.set_physics_process(false)
	player.position = center+Vector2.LEFT*365
	boss.advance(0.016,arena)
	check(boss.alerted,"aggro inside the expanded room")
	player.position = center+Vector2.LEFT*90
	boss.position = center
	boss.boss.pending = "ravage"
	boss.boss.start(boss,player.position)
	var hits: Array[int] = []
	for frame in 150:
		var before: int = boss.boss.pulses
		boss.advance(1.0/60,arena)
		if boss.boss.pulses>before:
			hits.append(frame)
	check(hits.size()==3 and hits[1]-hits[0]==15 and hits[2]-hits[1]==15,"Ravage frame offsets "+str(hits))
	if DisplayServer.get_name()!="headless":
		world.get_node("Overlay").hide()
		var camera := player.get_node("Camera")
		camera.zoom = Vector2.ONE*0.53
		camera.force_update_scroll()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://IceArena.png")
	world.queue_free()
	await process_frame
	quit(int(failed))
