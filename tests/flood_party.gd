extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	var net := world.get_node("Coop")
	for i in 700:
		await physics_frame
		if net.ready_to_play and net.roster.size()==2:
			break
	assert(net.roster.size()==2)
	net.hero.get_node("Desktop").set_physics_process(false)
	var session := world.get_node("Session")
	var c := world.get_node("Combat")
	if net.host:
		for i in 420:
			await physics_frame
			if c.trials.progress.state.has(24):
				break
		assert(c.trials.progress.state.has(24) and not session.fire.visible)
		assert(net.garden.plants.any(func(p): return p.kind=="fire_kit"))
		print("PASS guest dismantled and built fire, claimed island reward")
		for i in 240:
			await physics_frame
			if net.live_players().any(func(p):return p.position.x>8000):
				break
		c.weather.timer = 0
		for i in 175:
			await physics_frame
	else:
		net.hero.position = Vector2(800,480)
		for i in 18:
			await physics_frame
		net.request("dismantle","",session.fire.position)
		net.request("place","fire_kit",Vector2(880,440))
		for i in 75:
			await physics_frame
		assert(not session.fire.visible and session.fire_point()==Vector2(880,440))
		net.hero.position = net.Atlas.ISLAND
		for i in 30:
			await physics_frame
		net.request("camp")
		for i in 80:
			await physics_frame
			if c.trials.progress.state.has(24):
				break
		assert(c.trials.progress.state.has(24))
		net.hero.position = Vector2(8910,3000)
		for i in 100:
			await physics_frame
			if not c.weather.cracks.is_empty():
				break
		assert(not c.weather.cracks.is_empty() and c.weather.cracks[0].left>0)
		for i in 110:
			await physics_frame
		assert(session.state.health<=84)
		print("PASS guest saw warning before host quake damage")
	quit()
