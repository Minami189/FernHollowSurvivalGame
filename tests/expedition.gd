extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func tap(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)

func run() -> void:
	var world := preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	var net = world.get_node("Coop")
	if net.host and net.relay:
		var value: String = await net.relay.hosted
		var file := FileAccess.open("user://test_invite.txt",FileAccess.WRITE)
		file.store_string(value)
		file.close()
	for i in 850:
		await physics_frame
		if net.ready_to_play and net.roster.size()==2:
			break
	if net.roster.size()!=2:
		push_error("Connection failed "+net.status)
		quit(1)
		return
	var field = net.f
	for i in 15:
		await physics_frame
	if not net.dedicated:
		assert(world.get_node("Overlay/HUD").is_visible_in_tree())
		tap(KEY_ESCAPE)
		assert(net.menu.opened and not paused)
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://Room.png")
		tap(KEY_ESCAPE)
		assert(not net.menu.opened)
		tap(KEY_E)
		assert(field.opened and not field.crafting_open)
		tap(KEY_ESCAPE)
		tap(KEY_C)
		assert(field.crafting_open)
		tap(KEY_ESCAPE)
		tap(KEY_3)
		assert(field.selected==2)
		tap(KEY_V)
		assert(world.get_node("Overlay/Guide").page==1 and not paused)
		tap(KEY_V)
		var start: Vector2 = net.hero.position
		Input.action_press("move_right")
		for i in 15:
			await physics_frame
		Input.action_release("move_right")
		assert(net.hero.position.x>start.x)
		print("Campaign controls passed")
	if not net.host and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://Campaign.png")
		var previous: Vector2 = net.hero.position
		for key in field.sites:
			var site: Dictionary = field.sites[key]
			if site.get("loose",false) and site.wait==0:
				net.hero.position = site.pos
				for i in 15:
					await physics_frame
				tap(KEY_F)
				for i in 30:
					await physics_frame
				assert(field.bag.total(site.id)>0 and field.sites[key].wait>0)
				print("Guest gathered ",site.id)
				net.hero.position = previous
				break
		for i in 12:
			await physics_frame
		for material in ["flint","stick","stick","vine"]:
			field.collect(field.Pack.make(material))
		field.update_guide()
		var recipe: int = field.Crafting.RECIPES.find_custom(func(r): return r.output=="bench_kit")
		assert(field.craft(recipe)=="")
		field.selected = field.bag.slots.find_custom(func(slot): return slot.get("id")=="bench_kit")
		assert(field.selected>=0)
		net.garden.equip()
		var placed := false
		for x in range(-2,3):
			for y in range(-2,3):
				var p: Vector2 = previous.snapped(Vector2.ONE*net.garden.GRID)+Vector2(x,y)*net.garden.GRID
				if previous.distance_to(p)<=80 and net.garden.place(p):
					placed = true
					break
			if placed:
				break
		assert(placed)
		tap(KEY_C)
		assert(field.active_station=="Workbench")
		tap(KEY_ESCAPE)
		print("Guest built and opened workbench")
	if not net.dedicated:
		var help := InputEventKey.new()
		help.keycode = KEY_F
		help.physical_keycode = KEY_F
		help.pressed = true
		physics_frame.connect(func() -> void:
			if net.c.survival.health>0 and net.helping() and not Input.is_key_pressed(KEY_F):
				Input.parse_input_event(help))
	if net.host:
		for i in 155:
			await physics_frame
		var ids: Array = net.roster.keys()
		assert(net.f.sites.values().any(func(site): return site.get("loose",false) and site.wait>0))
		assert(field.bench_position.is_finite())
		print("Server received workbench")
		if net.playing_host:
			assert(net.save_world())
		var guest = ids.back()
		net.damage(net.bodies[guest],1000,Vector2.ZERO,"test",false)
		for i in 20:
			await physics_frame
		assert(net.roster[guest].hp==0 and net.revision==0)
		if net.playing_host:
			assert(net.bodies[guest].get_node("Avatar").peer_state.hp==0)
			if DisplayServer.get_name()!="headless":
				for i in 38:
					await physics_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("user://Grave.png")
		for i in 135:
			await physics_frame
		for i in 20:
			await physics_frame
		assert(net.roster[guest].hp==50)
		print("Revive passed")
		for i in 125:
			await physics_frame
		wound_all(net,ids)
		for i in 60:
			await physics_frame
		assert(net.revision==1)
		print("Campaign rollback passed")
		quit()
		return
	for i in 660:
		await physics_frame
		if net.revision>0:
			print("Client rollback passed")
			break
	quit()

func wound_all(net: Node,ids: Array) -> void:
	for id in ids:
		if id==1:
			net.c.survival.health = 0
		else:
			net.damage(net.bodies[id],1000,Vector2.ZERO,"test",false)
