extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world = preload("res://tests/fixture.gd").world()
	root.add_child(world)
	await physics_frame
	var g = world.get_node("Garden")
	var life = g.session.state
	var journal = world.get_node("Journal")
	life.elapsed = 60.0
	var pos = g.player.position+Vector2.RIGHT*80
	var plant = g.spawn("melon",pos,false)
	var expiry = plant.decay_at
	assert(expiry==60+2*life.tuning.cycle_seconds)
	life.day = 2
	assert(g.recall(plant))
	var stack = g.field.bag.slots.filter(func(item):return item.has("plant_life"))[0]
	assert(stack.plant_life==life.tuning.cycle_seconds)
	life.elapsed = 90.0
	plant = g.spawn("melon",pos,false)
	g.restore_ally(plant,stack)
	assert(plant.decay_at==expiry+30)
	g.spawn("chest_kit",pos+Vector2.DOWN*80,false)
	g.spawn("melon",pos+Vector2.UP*80,true)
	g.add_pet("burr",pos)
	var saved = journal.snapshot()
	assert(journal.check.valid(saved))
	journal.restore(saved)
	life.day = 3
	life.elapsed = 89.9
	g._physics_process(0.1)
	var count = g.plants.size()
	life.elapsed = 90.0
	g._physics_process(0.1)
	assert(g.plants.size()==count-1 and g.allies.size()==1)
	assert(g.plants.back().wild and g.plants[-2].kind=="chest_kit")
	assert(g.wilting.back().point==pos and not g.wilting.back().drop)
	assert(journal.check.valid(journal.snapshot()))
	print("PASS two planted cycles, pack pause, reload, wilt and exclusions")
	quit()
