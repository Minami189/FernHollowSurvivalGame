extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	var net = world.get_node("Coop")
	for i in 600:
		await physics_frame
		if net.roster.size()==2:
			break
	if net.roster.size()!=2:
		push_error("Two clients did not connect")
		quit(1)
		return
	if net.host:
		var ids: Array = net.roster.keys()
		var first = net.bodies[ids[0]]
		net.damage(first,100)
		for i in 135:
			await physics_frame
			net.commands[ids[1]] = [Vector2.ZERO,Vector2.RIGHT,4,Time.get_ticks_msec()]
		if net.roster[ids[0]].hp!=50 or net.notice>0:
			push_error("Revive failed")
			quit(1)
			return
		print("PASS revive")
		net.stock.pulp = 3
		net.stock.husk = 1
		net.commands[ids[1]] = [Vector2.ZERO,Vector2.RIGHT,16,Time.get_ticks_msec()]
		net.run_player(ids[1],0.016)
		if net.gardens.size()!=1 or net.stock.pulp!=1:
			push_error("Sentry transaction failed")
			quit(1)
			return
		net.clock = 18
		await create_timer(2.0).timeout
		for id in ids:
			net.roster[id].flash = 0.0
			net.damage(net.bodies[id],200)
		await physics_frame
		await physics_frame
		if net.notice<=0 or net.roster[ids[0]].hp!=100 or not net.gardens.is_empty() or net.stock!=net.dawn.stock:
			push_error("Team rollback failed")
			quit(1)
			return
		print("PASS team rollback")
		await create_timer(1.5).timeout
	else:
		await create_timer(3.1).timeout
		print("Replicated foes ",net.creatures.size()," sentries ",net.gardens.size())
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://Expedition.png")
		await create_timer(2.1).timeout
		if net.notice<=0:
			push_error("Client missed rollback")
			quit(1)
			return
		else:
			print("PASS synchronized")
	quit()
