extends SceneTree

# A guest moves away and back. Its distant actors leave the snapshot, not the host.
func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	var world := preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	var net := world.get_node("Coop")
	for i in 1000:
		await physics_frame
		if net.ready_to_play and net.roster.size()==2:
			break
	assert(net.roster.size()==2)
	var far := Vector2(4750,-6400)
	var camp := Vector2(800,480)
	var arena := world.get_node("Combat")
	net.hero.get_node("Desktop").set_physics_process(false)
	if net.host:
		arena._spawn("CampScout",camp+Vector2(225,0),"chicken")
		arena._spawn("IceScout",far+Vector2(225,0),"chicken")
		for i in 480:
			await physics_frame
			if net.active_cells.size()==50:
				break
		assert(net.active_at(far) and net.active_at(camp) and net.active_cells.size()==50)
		assert(arena.has_node("CampScout") and arena.has_node("IceScout"))
		print("PASS distinct active regions")
		for i in 480:
			await physics_frame
			if net.active_cells.size()==25:
				break
		assert(net.active_cells.size()==25)
		print("PASS merged active regions")
		await frames(105)
	else:
		net.hero.position = far
		await frames(70)
		assert(arena.has_node("IceScout") and not arena.has_node("CampScout"))
		assert(net.f.view_sites().size()<net.f.sites.size()/4)
		print("PASS only northern ordinary actor received")
		net.hero.position = camp
		await frames(70)
		assert(arena.has_node("CampScout") and not arena.has_node("IceScout"))
		print("PASS guest returned to shared chunk")
	quit()
