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
	var a: Vector2 = f.player.position-Vector2(120,0)
	var b := a+Vector2(120,0)
	var c := b+Vector2(160,0)
	var box = g.spawn("plant_box",a,false)
	var stock: Pack = f.storage[box.chest_id]
	var first = g.spawn("post",b,false)
	var last = g.spawn("post",c,false)
	first.fuel = 0.0
	last.fuel = 0.0
	var bag := Pack.new()
	bag.insert(Pack.make("cord"))
	bag.insert(Pack.make("glow"))
	f.crafting.observe(bag)
	for r in f.crafting.RECIPES:
		if r.output=="light_wire":
			assert(not r.deconstruct)
			assert(f.crafting.transact(r,bag,null,["Workbench"],0,true)=="")
	assert(bag.total("light_wire")==3)
	f.bag.slots[f.selected] = bag.take(0,3)
	for p in [a,b,b,c]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_RIGHT
		click.position = g.get_canvas_transform()*p
		click.pressed = true
		g._unhandled_input(click)
	assert(first.wire_from==a and last.wire_from==b and f.bag.total("light_wire")==0)
	assert(not g.wires.valid(a,c) and not g.wires.valid(b,a))
	for i in 4:
		stock.insert(Pack.make("glow"))
		g.wires.refuel(g)
		assert(first.fuel==mini(120,60*(i+1)) and last.fuel==maxi(0,60*(i-1)))
	stock.insert(Pack.make("glow",2))
	g.wires.refuel(g)
	assert(stock.total("glow")==2)
	first.fuel = 92.0
	last.fuel = 32.0
	g.wires.refuel(g)
	assert(first.fuel==120 and last.fuel==64 and stock.total("glow")==1)
	var data: Dictionary = journal.snapshot()
	assert(journal.check.valid(data))
	journal.restore(data)
	assert(g.wires.points[b].wire_from==a and g.wires.points[c].wire_from==b)
	g.wires.unplug(g,b)
	assert(not g.wires.valid(c,b))
	g.dismantle(g.wires.points[b])
	assert(not g.wires.points[c].wire_from.is_finite())
	var refunded := 0
	for drop in f.drops.values():
		if drop.item.id=="light_wire":
			refunded += drop.item.count
	assert(refunded==3)
	print("PASS Light Wire distance, ordered fueling, save, cycle protection and refunds")
	quit()
