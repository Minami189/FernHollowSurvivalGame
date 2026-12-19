extends SceneTree

var failed := false

func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	failed = failed or not ok

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world(false)
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	var player := world.get_node("Player") as CharacterBody2D
	var camera := player.get_node("Camera") as Camera2D
	world.get_node("Combat").set_physics_process(false)
	world.get_node("Garden").set_physics_process(false)
	await physics_frame
	await physics_frame
	var rivers := world.get_node("Waters")
	rivers.opened.fill(true)
	rivers.sync()
	await physics_frame
	var arena := world.get_node("Combat")
	for route in [[Vector2(-740,480),Vector2(40,480)],[Vector2(800,-140),Vector2(1260,-1050)],[Vector2(2150,480),Vector2(3490,480)]]:
		var start: Vector2 = route[0]
		var end: Vector2 = route[1]
		check(player.test_move(Transform2D(0,start),end-start),"lake interrupts straight approach "+str(start))
		check(not arena.path(start,end,false).is_empty(),"walkable detour")
	for route in [[Vector2(0,480),Vector2(2100,480)],[Vector2(800,-140),Vector2(800,1060)],[Vector2(3480,530),Vector2(3480,1120)]]:
		var start: Vector2 = route[0]
		var end: Vector2 = route[1]
		check(not player.test_move(Transform2D(0,start),end-start),"body clearance "+str(start)+" to "+str(end))
	for trail in world.Atlas.TRAILS:
		for i in range(1,trail.size()):
			var a: Vector2 = trail[i-1]
			var b: Vector2 = trail[i]
			check(not player.test_move(Transform2D(0,a),b-a),"trail clearance "+str(a)+" to "+str(b))
	for pair in [[Vector2(800,0),Vector2.UP],[Vector2(800,960),Vector2.DOWN],[Vector2(1600,480),Vector2.RIGHT],[Vector2(0,480),Vector2.LEFT],[Vector2(1760,480),Vector2.RIGHT],[Vector2(3480,900),Vector2.DOWN]]:
		var center: Vector2 = pair[0]
		var direction: Vector2 = pair[1]
		player.position = center-direction*60
		for i in 56:
			player.advance(1.0/60,direction,direction,false)
			await physics_frame
		check((player.position-center).dot(direction)>40,"cross "+str(center)+" ended "+str(player.position))
	paused = true
	world.get_node("Overlay").visible = false
	for point in [Vector2(800,-160),Vector2(1600,480),Vector2(3480,900)]:
		player.position = point
		camera.force_update_scroll()
		player.visible = true
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		frame.save_png("user://terrain%d.png"%int(point.x))
		player.visible = false
		await RenderingServer.frame_post_draw
		var hidden := root.get_texture().get_image()
		var pixels := 0
		for y in range(230,280):
			for x in range(460,500):
				if frame.get_pixel(x,y)!=hidden.get_pixel(x,y):
					pixels += 1
		check(pixels>700,"avatar at "+str(point)+" visible pixels "+str(pixels))
	paused = false
	world.queue_free()
	await create_timer(0.25).timeout
	quit(1 if failed else 0)
