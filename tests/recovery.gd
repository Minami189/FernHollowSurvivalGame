extends SceneTree

const Pack = preload("res://scripts/pack.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world()
	root.add_child(world)
	await physics_frame
	await physics_frame
	var g := world.get_node("Garden")
	var f := world.get_node("Foraging")
	var journal := world.get_node("Journal")
	var key: String = f.sites.keys().filter(func(k): return f.sites[k].id=="wood" and f.sites[k].has("radius"))[0]
	var tree: Dictionary = f.sites[key]
	var start: Vector2 = f.player.position
	f.player.position = tree.pos+Vector2(45,0)
	f.bag.slots[0] = Pack.make("axe")
	for i in Pack.CATALOG.wood.strikes:
		f.cooldown = 0
		f.gather(key)
	assert(f.stump(tree))
	var wait: float = tree.wait
	f.cooldown = 0
	f.selected = 1
	f.gather(key)
	assert(f.stump(tree))
	f.selected = 0
	var durability: int = f.bag.slots[0].durability
	assert(f.clicked_resource(tree.pos))
	assert(tree.cleared and not f.stump(tree) and tree.wait==wait)
	assert(f.bag.slots[0].durability==durability-1)
	f.player.position = start
	var data: Dictionary = journal.snapshot()
	assert(journal.check.valid(data))
	journal.restore(data)
	assert(f.sites[key].cleared)
	f.sites[key].wait = 0.1
	f.tick(1.0)
	assert(f.sites[key].wait==0 and not f.sites[key].has("cleared"))
	for id in Pack.Atlas.KITS.keys()+["post"]:
		var unit = g.spawn(id,start+Vector2(80,0),false)
		var drop := str(f.next_drop)
		if id in ["fire_kit","post"]:
			unit.fuel = 27.0
		g.manage(unit,KEY_DELETE)
		assert(f.drops[drop].item.id==id)
		if id in ["fire_kit","post"]:
			var placed = g.spawn(id,start+Vector2(80,0),false)
			g.restore_building(placed,f.drops[drop].item)
			assert(placed.fuel==27.0)
			g.remove(placed)
	var index := str(f.next_drop)
	f.session.dismantle()
	assert(f.drops[index].item.id=="fire_kit")
	assert(journal.check.valid(journal.snapshot()))
	print("PASS axe stump clearing, regrowth, building recovery and fuel")
	quit()
