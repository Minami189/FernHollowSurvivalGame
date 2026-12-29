extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func ticks(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	var world := preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	var net = world.get_node("Coop")
	for i in 600:
		await physics_frame
		if net.ready_to_play and net.roster.size()==2:
			break
	assert(net.roster.size()==2)
	var arena = net.c
	var point: Vector2 = net.Atlas.VAULTS[0]
	net.hero.position = point+Vector2(0,35)
	if net.host:
		net.waters.opened[0] = true
		arena.wild.awakened[0] = true
		arena.trials.offers.append(["Vitality","Stride","Edge"])
		arena.trials.drop(point)
		net.f.spawn_drop(net.f.Pack.make("frost_eye",3),point,true)
		await ticks(115)
		assert(arena.trials.drops.size()==1 and arena.trials.offers.is_empty())
		assert(arena.trials.pickup(point) and not arena.trials.pickup(point))
		var key: String = net.f.nearby(net.f.drops)
		assert(net.f.pickup(key) and not net.f.pickup(key))
		assert(net.f.bag.total("frost_eye")==3 and arena.trials.drops.is_empty())
		assert(arena.wild.looted[0] and net.f.bag.total("ration")==0)
		var remote: Array = net.remote_pets()
		assert(remote.size()==2 and remote[0].kind=="light_plant")
		assert(remote[1].tracer>0 and remote[1].goal==point)
		assert(net.garden.in_light(remote[0].position))
		print("PASS host saw guest lantern, vault and claimed own boss loot and augment")
		await ticks(110)
	else:
		await ticks(35)
		net.garden.add_pet("light_plant",net.hero.position)
		assert(net.garden.allies[0].maximum==96)
		var archer: Node2D = net.garden.add_pet("melon",net.hero.position)
		archer.set_physics_process(false)
		archer.tracer = 0.16
		archer.goal = point
		await ticks(8)
		net.request("augment")
		net.request("augment")
		var key: String = net.f.nearby(net.f.drops)
		net.request("loot",key)
		net.request("loot",key)
		net.request("vault")
		net.request("vault")
		await ticks(40)
		assert(arena.trials.offers.size()==1)
		var health: float = arena.survival.health
		arena.survival.health = 0
		archer._physics_process(0.016)
		assert(archer.tracer==0 and archer.velocity==Vector2.ZERO)
		archer.tracer = 0.16
		arena.survival.health = health
		assert(net.f.bag.total("ration")==3 and arena.wild.looted[0])
		assert(not arena.trials.drops.any(func(d): return arena.trials.available(d)))
		assert(net.f.bag.total("frost_eye")==3 and net.f.nearby(net.f.drops)=="")
		print("PASS guest claimed own augment and boss loot exactly once")
		await ticks(95)
	quit()
