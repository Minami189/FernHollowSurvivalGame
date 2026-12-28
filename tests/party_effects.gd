extends SceneTree

# Start a playing host and one guest with fresh profiles.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var scene := preload("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	var net = scene.get_node("Coop")
	for i in 1200:
		await physics_frame
		if net.ready_to_play and net.roster.size()==2:
			break
	assert(net.roster.size()==2)
	var seen := {}
	var remote: int = net.roster.keys().filter(func(id): return id!=net.multiplayer.get_unique_id())[0]
	var origin := Vector2(800,480)
	net.hero.position = origin
	var w: Dictionary = net.Pack.make("sword")
	net.Pack.set_xp(w,50)
	net.f.bag.slots[0] = w
	net.f.selected = 0
	for i in (490 if net.host else 450):
		await physics_frame
		if i==25:
			net.hero.shield_time = 1.0
			w.implant = "barb"
			net.c.implants.activate(net.c)
			assert(w.implant_rest==50)
		if i==95:
			net.hero.grass_time = 1.0
			net.c.implants.roll_left = 0.0
			if net.host:
				var foe = net.c._spawn("HexTarget",origin+Vector2(85,0))
				foe.stunned = 1.7
		if i==168:
			if not net.host:
				w.implant = "sap"
				w.implant_rest = 0.0
				net.c.implants.activate(net.c)
		if i==212:
			net.garden.add_pet("witch",origin+Vector2(10,0))
			net.garden.add_pet("ghost",origin)
			if not net.host:
				net.c.survival.damage(4,"test")
		if i==415 and net.host:
			net.garden.hit_ally(net.garden.allies[0],3)
		if i>=415 and not net.garden.allies.is_empty() and net.garden.allies[1].cooldown>1:
			seen.counter = true
		if not net.bodies.has(remote):
			continue
		var avatar = net.bodies[remote].get_node("Avatar")
		var effects: Vector3 = avatar.peer_state.get("effects",Vector3.ZERO)
		if effects.x>0: seen.shield = true
		if effects.y>0: seen.grass = true
		if effects.z>0: seen.roll = true
		if i>180 and effects==Vector3.ZERO: seen.clear = true
		for foe in net.c.enemies:
			if foe.name=="HexTarget" and foe.grass_time>0: seen.hex = true
			if foe.name=="HexTarget" and i>218 and i<300 and foe.stunned>0: seen.stun = true
		for pet in net.remote_pets():
			if pet.kind=="witch" and pet.remaining>0: seen.beam = true
			if pet.kind=="ghost" and pet.flash>0: seen.bell = true
	print("Synchronized effects ",net.host," ",seen)
	quit(0 if seen.size()==9 else 1)
