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
	var arena := world.get_node("Combat")
	for point in rivers.fords:
		var west: Vector2 = point-Vector2(197,0)
		var east: Vector2 = point+Vector2(197,0)
		check(not player.test_move(Transform2D(0,west),east-west),"walkable shallows "+str(point))
		check(not arena.path(east,west,false).is_empty(),"AI return "+str(point))
	for pond in rivers.POOLS:
		check(rivers.touches_water(Vector2(pond[0],pond[1])),"pond center "+str(pond))
	for trail in world.Atlas.TRAILS:
		for i in range(1,trail.size()):
			var a: Vector2 = trail[i-1]
			var b: Vector2 = trail[i]
			check(not player.test_move(Transform2D(0,a),b-a),"trail clearance "+str(a)+" to "+str(b))
	for center in rivers.fords:
		player.position = center-Vector2(180,0)
		for i in 145:
			player.advance(1.0/60,Vector2.RIGHT,Vector2.RIGHT,false)
			await physics_frame
		check(player.position.x>center.x+140,"cross "+str(center)+" ended "+str(player.position))
	if DisplayServer.get_name()=="headless":
		quit(1 if failed else 0)
		return
	paused = true
	world.get_node("Overlay").visible = false
	for point in rivers.fords:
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
		var mid := frame.get_size()/2
		for y in range(mid.y-60,mid.y+20):
			for x in range(mid.x-35,mid.x+35):
				if frame.get_pixel(x,y)!=hidden.get_pixel(x,y):
					pixels += 1
		check(pixels>700,"avatar at "+str(point)+" visible pixels "+str(pixels))
	paused = false
	world.queue_free()
	await create_timer(0.25).timeout
	quit(1 if failed else 0)
