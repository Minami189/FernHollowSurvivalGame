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
	var f = net.f
	var garden = net.garden
	var a := Vector2(80,40)
	var b := Vector2(160,40)
	if net.host:
		garden.spawn("chest_kit",a,false)
		garden.spawn("chest_kit",b,false)
		net.sync_world()
	for i in 50:
		await physics_frame
	assert(f.storage.size()==2)
	net.hero.position = a+Vector2.DOWN*28
	f._menu("Chest")
	var first = f.chest
	first.insert(f.Pack.make("berries" if net.host else "flint",4))
	f._menu("")
	net.hero.position = b+Vector2.DOWN*28
	f._menu("Chest")
	assert(f.chest!=first and f.chest.total("berries")+f.chest.total("flint")==0)
	f.chest.insert(f.Pack.make("stone",8))
	f._menu("")
	assert(net.journal.check.valid(net.journal.snapshot()))
	for i in 80:
		await physics_frame
	if not net.host:
		net.request("remove","",a)
	for i in 100:
		await physics_frame
	assert(f.storage.size()==1 and f.reserve().total("stone")==8)
	for kind in ["berries","flint"]:
		var drops = f.drops.values().filter(func(d):return d.item.id==kind and d.item.count==4 and d.pos.distance_to(a)<60)
		assert(drops.size()==1)
	assert(net.journal.check.valid(net.journal.snapshot()))
	if net.host:
		assert(net.save_world())
		for i in 40:
			await physics_frame
	print("PASS independent storage and guest dismantle spilled both players' stacks once")
	quit()
