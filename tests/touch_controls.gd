extends SceneTree

const Pack = preload("res://scripts/pack.gd")

func _initialize() -> void:
	run.call_deferred()

func finger(index: int,point: Vector2,down := true,canceled := false) -> void:
	var e := InputEventScreenTouch.new()
	e.position = point
	e.index = index
	e.pressed = down
	e.canceled = canceled
	root.push_input(e,true)

func tap(point: Vector2) -> void:
	finger(5,point)
	finger(5,point,false)

func drag(index: int,point: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.position = point
	e.index = index
	root.push_input(e,true)

func run() -> void:
	var world := preload("res://tests/fixture.gd").world(true)
	world.touch_enabled = true
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var pad := world.get_node("Touch/Controls")
	var hero := world.get_node("Player")
	var field := world.get_node("Foraging")
	var pack := world.get_node("Overlay/PackUI")
	var arena := world.get_node("Combat")
	var b: Dictionary = pad.buttons
	assert(pad.mode()=="play" and pad.size.x>=960)
	tap(pack.box(4,false).get_center())
	assert(field.selected==4)
	var stack: Dictionary = field.bag.slots[4]
	var ammo: int = stack.ammo
	var start: Vector2 = hero.position
	var foe: Node2D = arena._spawn("touch_foe",start+Vector2.UP*95)
	arena._spawn("touch_neutral",start+Vector2.DOWN*32,"chicken")
	finger(0,b.move)
	drag(0,b.move+Vector2.RIGHT*54)
	finger(3,b.attack)
	await physics_frame
	await physics_frame
	assert(pad.target==foe and hero.aim.y < -0.9)
	assert(stack.ammo==ammo-1 and hero.position.x>start.x)
	drag(3,b.attack+Vector2.DOWN*34)
	await physics_frame
	assert(hero.aim.y>0.9)
	finger(0,b.move,false)
	assert(pad.movement==Vector2.ZERO and pad.attack_id==3)
	finger(3,b.attack,false)
	assert(not pad.firing())
	tap(b.dash)
	await physics_frame
	assert(hero.has_dashed)
	finger(1,b.move+Vector2.UP*40)
	finger(2,b.attack)
	tap(pack.shortcut_point("E"))
	assert(field.opened and pad.attack_id<0 and pad.movement==Vector2.ZERO)
	tap(b.back)
	assert(not field.opened)
	finger(1,b.move,false)
	finger(2,b.attack,false)
	field.bag.slots[4] = Pack.make("ice_blaster")
	stack = field.bag.slots[4]
	ammo = stack.ammo
	arena.recovery = 0
	finger(2,b.attack)
	await physics_frame
	assert(arena.charge>0)
	finger(2,b.attack,false,true)
	await physics_frame
	assert(arena.charge==0 and stack.ammo==ammo)
	finger(3,b.attack)
	drag(3,b.attack+Vector2.LEFT*42)
	await physics_frame
	finger(3,b.attack,false)
	await physics_frame
	assert(hero.aim.x < -0.99 and stack.ammo==ammo-1)
	finger(1,b.move+Vector2.UP*48)
	pad.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(pad.movement==Vector2.ZERO)
	tap(b.pause)
	assert(paused and pad.mode()=="menu")
	pad.back()
	assert(not paused)
	var point: Vector2 = hero.position+Vector2(-40,0)
	field.spawn_drop(Pack.make("stick"),point)
	tap(hero.get_canvas_transform()*point)
	assert(field.bag.total("stick")==1)
	tap(pack.shortcut_point("E"))
	var origin: Vector2 = pack.box(2,false).get_center()
	finger(1,origin)
	for i in 32:
		await process_frame
	finger(1,origin,false)
	assert(pack.split and pack.source==field.bag)
	tap(pack.box(9,false).get_center())
	assert(field.bag.slots[9].id=="wood" and field.bag.total("wood")==6)
	finger(1,pack.box(0,false).get_center())
	drag(1,Vector2(7,240))
	finger(1,Vector2(7,240),false)
	assert(field.bag.slots[0].id=="axe")
	finger(1,pack.box(5,false).get_center())
	for i in 32:
		await process_frame
	finger(1,pack.box(5,false).get_center(),false)
	assert(world.get_node("Overlay/Guide").page==6)
	tap(b.back)
	tap(b.back)
	assert(not field.opened and not paused)
	tap(pack.shortcut_point("C"))
	assert(field.crafting_open)
	tap(b.back)
	var garden := world.get_node("Garden")
	field.bag.slots[0] = Pack.make("bench_kit")
	tap(pack.box(0,false).get_center())
	var tile := Vector2.INF
	for i in range(-3,4):
		var candidate: Vector2 = hero.position.snapped(Vector2(40,40))+Vector2(80,i*40)
		if garden.valid(candidate,"bench_kit"):
			tile = candidate
			break
	assert(tile.is_finite())
	tap(hero.get_canvas_transform()*tile)
	assert(garden.active and garden.cursor()==tile)
	tap(b.attack)
	assert(field.bench_position==tile)
	var old_position: Vector2 = hero.position
	field.selected = 0
	field.bag.slots[0] = Pack.make("axe")
	for key in field.sites:
		var site: Dictionary = field.sites[key]
		if site.id=="wood" and site.wait==0 and not site.get("loose",false):
			hero.position = site.pos
			if field.closest_building(true)=="":
				assert(field.interaction_title()=="Break")
				field.spawn_drop(Pack.make("stick"),hero.position+Vector2(10,0))
				hero.position += Vector2(10,0)
				assert(field.interaction_title()=="Gather")
				break
	hero.position = old_position
	var flower = garden.spawn("light_plant",hero.position+Vector2(-74,36),false)
	var at: Vector2 = hero.get_canvas_transform()*(flower.position-Vector2(0,13))
	tap(at)
	assert(pad.chosen==null and flower in garden.plants)
	for i in 2:
		finger(3,at)
		for tick in 38:
			await process_frame
		finger(3,at,false)
		assert(pad.chosen==flower and pad.plant_time==pad.PLANT_HOLD)
		tap(pad.plant_option(i).get_center())
		if i==0:
			assert(garden.active and garden.moving==flower)
			garden.cancel()
	assert(flower not in garden.plants)
	var guide = pad.guide
	var imp = garden.add_pet("light_plant",hero.position+Vector2(-65,0))
	imp.hp = imp.maximum-3
	imp.combat_left = 10.0
	var hp: float = imp.hp
	for i in 3:
		var pet_point: Vector2 = imp.get_global_transform_with_canvas().origin-Vector2(0,12)
		finger(2,pet_point)
		for tick in 20:
			await process_frame
		assert(guide.page==0)
		for tick in 18:
			await process_frame
		assert(guide.page==3 and guide.inspected==imp and paused)
		finger(2,pet_point,false)
		tap(guide.size*0.5+guide.RIDE.get_center())
		assert(guide.page==0 and hero.riding==(i!=1))
	finger(2,imp.get_global_transform_with_canvas().origin)
	for tick in 38:
		await process_frame
	finger(2,hero.get_global_transform_with_canvas().origin,false)
	tap(guide.size*0.5+guide.IMP_PACK.get_center())
	assert(not hero.riding and garden.allies.is_empty() and guide.page==0)
	assert(field.bag.slots.any(func(slot): return slot.get("id")==Pack.Atlas.hybrid("light_plant") and slot.ally_hp==hp))
	var pet = garden.add_pet("balm",hero.position+Vector2(62,0))
	var spot: Vector2 = pet.get_global_transform_with_canvas().origin
	finger(2,spot)
	for tick in 38:
		await process_frame
	finger(2,spot,false)
	assert(guide.page==3 and guide.inspected==pet)
	tap(guide.size*0.5+guide.RECALL.get_center())
	assert(garden.allies.is_empty() and field.bag.total(Pack.Atlas.hybrid("balm"))==1)
	print("PASS hold mobile ally, ride, dismount, recall mounted imp with HP")
	print("PASS plant hold, move, cancel and destroy")
	print("PASS touch inventory split, outside cancellation, sockets, crafting and placement")
	print("PASS touch movement, targeting, dash, modal, charge, cancellation and pickup")
	quit()
