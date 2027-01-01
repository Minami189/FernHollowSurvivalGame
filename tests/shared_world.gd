extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func run() -> void:
	var scene := preload("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	var net = scene.get_node("Coop")
	for i in 600:
		await physics_frame
		if net.ready_to_play and net.roster.size()==2:
			break
	assert(net.roster.size()==2)
	var f = net.f
	if net.host:
		var box = net.garden.spawn("chest_kit",net.hero.position+Vector2(32,36),false,"testbox")
		assert(f.storage.testbox.insert(net.Pack.make("stone",3)))
		for i in 420:
			if net.editors.has("testbox"):
				break
			await physics_frame
		assert(net.editors.has("testbox"))
		f._menu("Chest")
		assert(not f.storing)
		print("PASS concurrent editor blocked")
		for i in 300:
			if net.editors.is_empty():
				break
			await physics_frame
		assert(f.storage.testbox.total("stone")==1)
		assert(f.storage.testbox.total("stick")==4)
		assert(net.editors.is_empty())
		assert(net.pings.any(func(m): return m.has("bloom") and m.left>50))
		print("PASS shared compass ping and host received guest changes")
		var guest: int = net.roster.keys().filter(func(id): return id!=1)[0]
		for i in 240:
			var remote: Dictionary = net.roster[guest]
			if remote.hp<=0 and remote.pos.distance_to(remote.view)>55:
				break
			await physics_frame
		assert(net.roster[guest].hp<=0)
		await ticks(36)
		net.roster[1].help = true
		net.team(2.1)
		assert(net.roster[guest].hp==20)
		print("PASS host revived guest at stationary grave")
		await ticks(40)
		net.garden.destroy_chest(box)
		await ticks(130)
		assert(not f.storage.has("testbox"))
		print("PASS shared chest destruction")
	else:
		for i in 300:
			if f.storage.has("testbox") and f.storage.testbox.total("stone")==3 and f.reserve(true)==f.storage.testbox:
				break
			await physics_frame
		assert(f.storage.has("testbox"))
		assert(f.reserve(true)==f.storage.testbox)
		f._menu("Chest")
		for i in 120:
			if f.storing:
				break
			await physics_frame
		assert(f.storing and f.chest.total("stone")==3)
		var compass = scene.get_node("Overlay/PackUI")
		compass.remote_target = "briar"
		net.locate.rpc_id(1,"briar",60)
		await ticks(34)
		assert(compass.remote_point.is_finite())
		assert(net.pings.any(func(m): return m.has("bloom") and m.left>50))
		print("PASS host resolved monster compass")
		assert(f.bag.insert(f.chest.take(0,2)))
		assert(f.chest.insert(net.Pack.make("stick",4)))
		f._menu("")
		await ticks(14)
		assert(f.storage.testbox.total("stone")==1)
		print("PASS guest opened shared chest and transferred")
		var grave: Vector2 = net.hero.position
		net.c.survival.health = 0.0
		Input.action_press("move_right")
		await ticks(24)
		Input.action_release("move_right")
		assert(net.hero.position==grave and net.ghost_offset.x>50)
		for i in 180:
			if net.c.survival.health>0:
				break
			await physics_frame
		assert(net.c.survival.health==20)
		assert(net.ghost_offset==Vector2.ZERO and net.hero.position==grave)
		print("PASS ghost leaves grave fixed and resets on revive")
		for i in 280:
			if not f.storage.has("testbox"):
				break
			await physics_frame
		print("RTT readings ",net.ping_ms,"  roster ",net.roster.keys()," frame ",net.frame)
		assert(not net.ping_text().is_empty())
		print(net.ping_text())
		assert(not f.storage.has("testbox"))
		print("PASS guest removed shared chest")
	quit()
