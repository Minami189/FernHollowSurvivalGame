extends SceneTree

var failed := false

func check(ok: bool, title: String) -> void:
	print("PASS " if ok else "FAIL ",title)
	failed = failed or not ok

func _initialize() -> void:
	run.call_deferred()

func sample(player: Node2D, sprite: Sprite2D, visible_player: bool, visible_sprite: bool) -> Image:
	player.visible = visible_player
	sprite.visible = visible_sprite
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world(true)
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var player := world.get_node("Player") as CharacterBody2D
	var cam := player.get_node("Camera") as Camera2D
	var field := world.get_node("Foraging")
	paused = true
	# Force overlapping silhouettes on both sides of the sort point.
	for key in ["cell_6_7","cell_10_6"]:
		var sprite: Sprite2D = world.scenery[key]
		sprite.position = Vector2(800,480)
		for side in [-1,1]:
			player.position = sprite.position + Vector2(0,side*6)
			cam.force_update_scroll()
			var both := await sample(player,sprite,true,true)
			var front := await sample(player,sprite,side==1,side==-1)
			var back := await sample(player,sprite,side==-1,side==1)
			var correct := 0
			for y in range(266,274):
				for x in range(476,484):
					if both.get_pixel(x,y)==front.get_pixel(x,y) and both.get_pixel(x,y)!=back.get_pixel(x,y):
						correct += 1
			check(correct>24,key+" player "+("behind" if side<0 else "in front"))
			sprite.visible = true
			player.visible = true
		sprite.position = world.obstacles[key].position
	for id in ["vine0","berries0"]:
		var site: Dictionary = field.sites[id]
		player.position = site.pos
		for i in 2:
			field.cooldown = 0
			field.gather(id)
		field.tick(1199)
		check(site.wait==1,id+" still depleted")
		field.tick(1)
		check(site.wait==0,id+" returns at one full cycle")
	paused = false
	world.queue_free()
	await create_timer(0.3).timeout
	quit(1 if failed else 0)
