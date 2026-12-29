extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world = preload("res://tests/fixture.gd").world()
	root.add_child(world)
	await physics_frame
	var f = world.get_node("Foraging")
	var g = world.get_node("Garden")
	var journal = world.get_node("Journal")
	var p = f.player
	var a = g.spawn("chest_kit",p.position+Vector2.LEFT*50,false)
	var b = g.spawn("chest_kit",p.position+Vector2.RIGHT*50,false)
	g.spawn("kitchen_kit",p.position+Vector2.UP*65,false)
	if DisplayServer.get_name()!="headless":
		root.get_camera_2d().reset_smoothing()
		for i in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/station.png")
	p.position = a.position+Vector2.DOWN*30
	f._menu("Chest")
	var first = f.chest
	first.slots[29] = f.Pack.make("stone",21)
	first.slots[3] = f.Pack.make("axe")
	first.slots[3].durability = 8
	f._menu("")
	p.position = b.position+Vector2.DOWN*30
	assert(f.reserve()!=first)
	f.reserve().insert(f.Pack.make("berries",3))
	a.position += Vector2.UP*80
	var save = journal.snapshot()
	assert(journal.check.valid(save))
	var pos = a.position
	journal.restore(save)
	p.position = pos+Vector2.DOWN*25
	assert(f.reserve().total("stone")==21)
	for plant in g.plants:
		if plant.position==pos:
			g.manage(plant,KEY_DELETE)
			break
	assert(f.storage.size()==1 and f.storage.values()[0].total("berries")==3)
	assert(f.drops.values().any(func(d):return d.item.id=="axe" and d.item.durability==8))
	assert(f.drops.values().any(func(d):return d.item.id=="stone" and d.item.count==21))
	assert(journal.check.valid(journal.snapshot()))
	save.field.containers = {}
	save.field.erase("containers")
	for row in save.field.garden:
		if row[0]=="chest_kit":
			row.resize(12)
	save.field.chest[2] = f.Pack.make("wood",9)
	assert(journal.check.valid(save))
	journal.restore(save)
	assert(f.storage.values()[0].total("wood")==9 and f.storage.values()[1].total("wood")==0)
	print("PASS movement, independent saves, dismantle, stack metadata, legacy migration")
	quit()
