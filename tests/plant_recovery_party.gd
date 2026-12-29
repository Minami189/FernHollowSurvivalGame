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
	var point := Vector2(920,520)
	if net.host:
		var plant = net.garden.spawn("loom",point,false)
		net.garden.damage(plant,12)
		net.sync_world()
	var target
	for i in 100:
		await physics_frame
		for plant in net.garden.plants:
			if plant.position==point and plant.kind=="loom":
				target = plant
				break
		if target:
			break
	assert(target!=null)
	var initial: float = target.hp
	for i in 200:
		await physics_frame
	assert(target.hp==initial)
	for i in 180:
		await physics_frame
	assert(target.hp>initial)
	print("PASS shared recovery after combat ",initial," to ",target.hp)
	if net.host:
		for i in 60:
			await physics_frame
	quit()
