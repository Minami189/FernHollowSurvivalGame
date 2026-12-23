extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	var net := world.get_node("Coop")
	for i in 600:
		await physics_frame
		if net.ready_to_play and net.roster.size()==2:
			break
	assert(net.roster.size()==2)
	var water := world.get_node("Waters")
	assert(not water.opened[0])
	if not net.host:
		var ford: Vector2 = water.fords[0]
		net.hero.position = ford+Vector2(133,0)
		net.hero.get_node("Desktop").set_physics_process(false)
		var waded := false
		for i in 100:
			net.hero.advance(1.0/60,Vector2.LEFT,Vector2.LEFT,false)
			waded = waded or net.Atlas.wading(net.hero.position)
			await physics_frame
		assert(waded and net.hero.position.x<ford.x-90)
	for i in 300:
		await physics_frame
		if water.opened[0]:
			break
	assert(water.opened==[true,false,false])
	print("PASS guest ford discovery shared • ","host" if net.host else "guest")
	if net.host:
		var waves := world.get_node("Waves")
		waves.begin(1)
		waves.launch()
		assert("leech" in waves.pending)
		print("PASS marsh species entered night waves")
	for i in 125:
		await physics_frame
	quit()
