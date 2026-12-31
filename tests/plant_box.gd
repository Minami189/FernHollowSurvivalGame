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
	var point: Vector2 = f.player.position+Vector2(80,0)
	var box = g.spawn("plant_box",point,false)
	var key: String = box.chest_id
	g.pointer = g.get_canvas_transform()*(point+Vector2.UP*16)
	g._process(0.0)
	assert(g.box_highlight==point)
	await process_frame
	g.pointer = g.get_canvas_transform()*(point+Vector2.LEFT*60)
	g._process(0.0)
	assert(not g.box_highlight.is_finite())
	f.bag.slots[f.selected] = Pack.make("plant_box")
	g._process(0.0)
	assert(g.active and g.preview.kind=="plant_box" and g.preview.position==g.cursor())
	await process_frame
	f.bag.slots[f.selected] = {}
	g._process(0.0)
	var stock: Pack = f.storage[key]
	assert(stock.slots.size()==15 and not stock.insert(Pack.make("wood")))
	var bag := Pack.new()
	bag.insert(Pack.make("wood"))
	var coal = g.spawn("coal",point+Vector2(50,0),false)
	g.produce(coal,120.0)
	f.harvest_drop("ember",point+Vector2(360,0))
	f.spawn_drop(Pack.make("wood"),point)
	var before: int = f.drops.size()
	g.collect_extracts(box)
	assert(stock.total("ember")==1 and f.drops.size()==before-1)
	assert(not bag.move(0,stock,0) and not stock.move(0,bag,0))
	var data: Dictionary = journal.snapshot()
	assert(journal.check.valid(data))
	journal.restore(data)
	assert(g.plant_boxes.size()==1)
	assert(f.storage[key].total("ember")==1 and f.storage[key].extracts_only)
	f._menu("Plant Box")
	assert(f.storing and f.chest==f.storage[key])
	await process_frame
	f._menu("")
	stock = f.storage[key]
	for i in stock.slots.size():
		stock.slots[i] = Pack.make("ember",Pack.CATALOG.ember.stack_limit)
	f.harvest_drop("ember",point)
	before = f.drops.size()
	for plant in g.plants:
		if plant.chest_id==key:
			g.collect_extracts(plant)
			assert(f.drops.size()==before)
			stock.take(0,1)
			g.collect_extracts(plant)
			assert(f.drops.size()==before-1)
			break
	assert(stock.total("ember")==15*Pack.CATALOG.ember.stack_limit)
	print("PASS Plant Box gathering, range, filter, swaps and restore")
	quit()
