extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	var net = world.get_node("Coop")
	for i in 900:
		await physics_frame
		if net.ready_to_play and net.roster.size()==2:
			break
	assert(net.roster.size()==2)
	var w = net.c.wild
	var point := Vector2(960,520)
	if not net.host:
		net.hero.position = Vector2(3400,1400)
	for i in 50:
		await physics_frame
	if net.host:
		var guest = net.roster.values().filter(func(a):return a.username=="Chef")[0]
		assert(guest.pos.distance_to(net.hero.position)>2000)
		assert(net.f.scatter.protected(net.f,guest.pos))
		net.c.survival.day = 11
		net.garden.spawn("loom",point,false)
		w.spawn_pioneers()
		var giants = net.c.enemies.filter(func(a):return a.origin=="pioneer")
		assert(giants.size()==2)
		for actor in giants:
			assert(not net.f.scatter.protected(net.f,actor.position))
		net.sync_world()
		print("PASS two giants outside both players' and planted ally zones")
	for i in 75:
		await physics_frame
	var plants = net.garden.plants.filter(func(a):return a.position==point and a.kind=="loom")
	assert(plants.size()==1 and plants[0].decay_at>net.f.world_seconds())
	if net.host:
		net.c.survival.day = 13
	for i in 90:
		await physics_frame
	assert(not net.garden.plants.any(func(a):return a.position==point and a.kind=="loom"))
	print("PASS synchronized plant decay")
	if net.host:
		for i in 45:
			await physics_frame
	quit()
