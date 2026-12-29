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
	var pot = f.crafting.gourmet
	var prefs = preload("res://scripts/preferences.gd")
	prefs.skip = not net.host
	net.hero.position = pot.BOOK+Vector2(0,32)
	assert(not pot.found)
	if net.host:
		f.harvest_drop("glow",net.hero.position)
		net.garden.spawn("post",pot.BOOK+Vector2(66,36),false)
		f.collect(f.Pack.make("berries"))
		for i in 70:
			await physics_frame
	else:
		f.collect(f.Pack.make("boar_meat"))
		f.collect(f.Pack.make("berries",2))
		for i in 30:
			await physics_frame
		pot.talk(f)
		for i in 40:
			await physics_frame
		assert(pot.asked)
		pot.talk(f)
		net.request("toggle_post","",pot.BOOK+Vector2(66,36))
	for i in 360:
		await physics_frame
	if not net.host:
		assert(pot.simmer==0 and not pot.found)
		pot.talk(f)
	for i in 80:
		await physics_frame
	assert(pot.found)
	assert(not pot.options("glazed_boar").is_empty())
	if not net.host:
		assert(f.bag.total("glazed_boar")==1 and f.bag.total("boar_meat")==0 and f.bag.total("berries")==0)
	assert(pot.options("mash").is_empty())
	assert(net.garden.plants.any(func(a):return a.kind=="post" and not a.post_on))
	if net.host:
		f.harvest_drop("glow",net.hero.position)
	else:
		f.collect(f.Pack.make("vine"))
	for i in 160:
		await physics_frame
	assert(pot.options("mash").size()==2)
	var harvest = f.drops.values().filter(func(d):return d.get("harvest",false))
	assert(harvest.size()==1 and harvest[0].item.count==2)
	if not net.host:
		f.collect_nearest()
	for i in 45:
		await physics_frame
	assert(not f.drops.values().any(func(d):return d.get("harvest",false)))
	if not net.host:
		assert(f.bag.total("glow")==2)
	print("PASS harvest merged and collected by guest")
	assert(net.journal.check.valid(net.journal.snapshot()))
	print("PASS shared cookbook, per-player recipe discovery, post switch and save")
	if net.host:
		for i in 60:
			await physics_frame
	quit()
