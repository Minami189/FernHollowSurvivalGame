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
	var hp := 73.0 if net.host else 47.0
	net.raise_player()
	assert(net.c.survival.health==20.0)
	net.c.survival.health = hp
	if net.host:
		for i in 140:
			await physics_frame
		net.c.survival.day += 1
	for i in 260:
		await physics_frame
		if net.checkpoint.life.day==2:
			break
	assert(net.checkpoint.life.day==2 and net.checkpoint.life.health==hp)
	for i in 30:
		await physics_frame
	net.c.survival.health = 0.0
	for i in 180:
		await physics_frame
		if net.revision>0:
			break
	assert(net.revision==1 and net.c.survival.health==hp)
	for i in 30:
		await physics_frame
	for id in net.roster:
		assert(net.roster[id].hp==(73.0 if id==1 else 47.0))
	print("PASS team wipe restored ",hp," HP and both roster entries")
	if net.host:
		for i in 60:
			await physics_frame
	quit()
