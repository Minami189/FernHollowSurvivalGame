extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world()
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var g := world.get_node("Garden")
	var c := world.get_node("Combat")
	var f := world.get_node("Foraging")
	var p := world.get_node("Player")
	for id in f.Pack.Gourmet.DISHES:
		assert(f.Pack.HEAL[id]>0 and f.Pack.HEAL[id]<f.Pack.HEAL.patch)
	c.update_grid()
	var center := Vector2.INF
	for i in range(0,30):
		for j in range(0,30):
			var point := Vector2(1040+i*40,480+j*40)
			if free_area(c,point):
				center = point
				break
		if center.is_finite():
			break
	assert(center.is_finite())
	print(center)
	p.position = center
	for recipe in f.Crafting.RECIPES:
		if not g.piece(recipe.output):
			continue
		var pack = f.Pack.new()
		for ingredient in recipe.costs:
			pack.insert(f.Pack.make(ingredient,recipe.costs[ingredient]))
		f.crafting.observe(pack)
		assert(f.crafting.transact(recipe,pack,null,["Workbench"],0,true)=="")
		assert(pack.total(recipe.output)==1)
	f.collect(f.Pack.make("wall_kit"))
	g.equip()
	var rotate := InputEventKey.new()
	rotate.keycode = KEY_R
	rotate.physical_keycode = KEY_R
	rotate.pressed = true
	root.push_input(rotate,true)
	assert(g.vertical and g.preview.angle!=0)
	assert(g.place(center+Vector2.RIGHT*80))
	var sample = g.panels[center+Vector2.RIGHT*80]
	assert(sample.angle!=0 and sample.hp==80)
	g.remove(sample)
	g.equip()
	print("PASS kit recipes, rotate and snap")
	for x in range(-2,3):
		for y in range(-2,3):
			var point := center+Vector2(x,y)*40
			if absi(x)==2 or absi(y)==2:
				var panel = g.spawn("door_kit" if x==0 and y==2 else "wall_kit",point,false)
				panel.configure_piece(absi(x)==2)
			else:
				g.spawn("wood_floor" if x<1 else "stone_floor",point,false)
	await physics_frame
	var start := center+Vector2(44,150)
	var door := center+Vector2(0,80)
	assert(c.open_route(start,center).is_empty())
	assert(f.closest_building(true)=="Door")
	g.toggle_door(door)
	await physics_frame
	assert(not c.open_route(start,center).is_empty())
	var stored: Array = g.snapshot()
	g.restore(stored)
	await physics_frame
	assert(c.clear_path(door+Vector2.DOWN*30,center))
	print("PASS floors, door, restore and routing")
	var a = c.wild.spawn("briar",start,"wave")
	for i in 170:
		await physics_frame
		if a.position.y<center.y+50:
			break
	print("entrance ",a.position," route ",a.route.slice(0,5))
	assert(a.position.y<center.y+50)
	a.position = start
	g.toggle_door(door)
	await physics_frame
	assert(c.open_route(start,center).is_empty())
	for i in 200:
		await physics_frame
		if g.plants.any(func(w): return w.hp<w.maximum):
			break
	print("attack ",a.position," route ",a.route.slice(0,5))
	var damaged = g.plants.filter(func(w): return w.hp<w.maximum)
	assert(damaged.size()==1)
	var wall = damaged[0]
	f.collect(f.Pack.make("stone"))
	f.selected = 0
	assert(f.bag.slots[0].id=="stone")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = g.get_canvas_transform()*wall.position
	root.push_input(click,true)
	assert(wall.hp==wall.maximum and f.bag.total("stone")==0)
	g.damage(wall,100)
	await physics_frame
	assert(not c.open_route(start,center).is_empty())
	a.origin = "pioneer"
	a.enlarge()
	a.position = center+Vector2(0,720)
	c.survival.night = true
	a.calm = 2
	a.chase = 6
	a.going_home = true
	a.advance(0.016,c)
	assert(a.alerted and not a.going_home and a.calm==0)
	print("PASS breach, click repair, hole and giant night hunt")
	a.position = start
	a.rest = 0
	a.windup = 0
	a.route.clear()
	a.repath = 0
	for i in 180:
		await physics_frame
		if a.position.y<center.y+50:
			break
	print("giant ",a.position)
	assert(a.position.y<center.y+50)
	print("PASS giant enters breach")
	quit()

func free_area(c: Node,point: Vector2) -> bool:
	for x in range(-6,7):
		for y in range(-6,10):
			if c.grid.is_point_solid(Vector2i(point/20)+Vector2i(x,y)):
				return false
	return true
