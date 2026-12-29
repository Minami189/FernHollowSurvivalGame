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
	assert(expiry==60+6*life.tuning.cycle_seconds)
	life.day = 2
	assert(g.recall(plant))
	var stack = g.field.bag.slots.filter(func(item):return item.has("plant_life"))[0]
	assert(stack.plant_life==5*life.tuning.cycle_seconds)
	life.elapsed = 90.0
	plant = g.spawn("melon",pos,false)
	var old_stack = stack.duplicate()
	old_stack.erase("planted_days")
	old_stack.plant_life -= 4*life.tuning.cycle_seconds
	g.restore_ally(plant,old_stack)
	assert(plant.decay_at==expiry+30)
	g.restore_ally(plant,stack)
	assert(plant.decay_at==expiry+30)
	g.spawn("chest_kit",pos+Vector2.DOWN*80,false)
	g.spawn("melon",pos+Vector2.UP*80,true)
	g.add_pet("burr",pos)
	var saved = journal.snapshot()
	assert(journal.check.valid(saved))
	var old_save = saved.duplicate(true)
	for row in old_save.field.garden:
		if row[1]==pos:
			assert(row[9].erase("planted_days"))
			row[12] -= 4*life.tuning.cycle_seconds
	assert(journal.check.valid(old_save))
	journal.restore(old_save)
	assert(journal.snapshot().field.garden==saved.field.garden)
	journal.restore(saved)
	life.day = 7
	life.elapsed = 89.9
	g._physics_process(0.1)
	var count = g.plants.size()
	life.elapsed = 90.0
	g._physics_process(0.1)
	assert(g.plants.size()==count-1 and g.allies.size()==1)
	assert(g.plants.back().wild and g.plants[-2].kind=="chest_kit")
	assert(g.wilting.back().point==pos and not g.wilting.back().drop)
	assert(journal.check.valid(journal.snapshot()))
	print("PASS six planted cycles, pack pause, reload, wilt and exclusions")
	quit()
