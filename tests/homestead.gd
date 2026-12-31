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
	g.damage(sample,45)
	f.collect(f.Pack.make("wood"))
	g.manage(sample,KEY_H)
	assert(sample.hp==75 and f.bag.total("wood")==0)
	g.remove(sample)
	g.equip()
	print("PASS kit recipes, rotate and snap")
	for kind in g.Atlas.FLOORS:
		g.vertical = true
		f.collect(f.Pack.make(kind))
		g.equip()
		root.push_input(rotate,true)
		assert(g.vertical and g.preview.angle==0)
		assert(g.place(center+Vector2.RIGHT*80))
		var tile = g.plants.back()
		assert(tile.kind==kind and tile.angle==0 and tile.collision_layer==0)
		tile.configure_piece(true)
		assert(tile.angle==0)
		g.remove(tile)
		g.equip()
	print("PASS fixed wood and stone orientation")
	var base := center+Vector2.RIGHT*80
	var slab = g.spawn("wood_floor",base,false)
	for kind in ["bench_kit","chest_kit","fire_kit","lab_kit","kitchen_kit","post","wall_kit","stone_wall","door_kit"]:
		assert(g.valid(base,kind))
	assert(not g.valid(base,"stone_floor") and not g.valid(base))
	f.collect(f.Pack.make("bench_kit"))
	g.equip()
	assert(g.place(base))
	assert(not g.valid(base,"chest_kit"))
	g.pointer = g.get_canvas_transform()*base
	assert(g.hovered().kind=="bench_kit")
	g.restore(g.snapshot())
	assert(g.hovered().kind=="bench_kit")
	slab = g.floors[base]
	g.remove(g.hovered())
	assert(g.hovered()==slab)
	g.remove(slab)
	g.equip()
	print("PASS building on flooring and timber repair")
	# Reproduce four horizontal pieces stacked vertically along a floor.
	f.collect(f.Pack.make("wall_kit",5))
	g.vertical = false
	g.equip()
	for i in range(-1,3):
		var cell := center+Vector2(80,i*40)
		g.pointer = g.get_canvas_transform()*cell
		g._process(0.0)
		assert(g.preview.collision_layer==0 and (i==-1 or g.preview.angle!=0))
		assert(g.place(cell))
	var corner := center+Vector2(80,80)
	assert(g.place(corner+Vector2.LEFT*40))
	g.equip()
	assert(g.panels[corner].branches==1 and g.panels[corner].bend==-1)
	for i in range(-1,3):
		assert(g.panels[center+Vector2(80,i*40)].angle!=0)
	await physics_frame
	for i in range(-1,2):
		for direction in [Vector2.RIGHT,Vector2.LEFT]:
			p.position = center+Vector2(80,20+i*40)-direction*48
			p.cooldown_left = 0
			for tick in 24:
				p.advance(1.0/60,direction,direction,tick==8)
			assert((p.position.x-center.x-80)*direction.x < -16)
			p.dash_left = 0
	assert(not c.clear_path(corner+Vector2(-16,-30),corner+Vector2(-16,30)))
	p.position = center
	p.cooldown_left = 0
	for panel in g.panels.values():
		g.remove(panel)
	print("PASS auto turn, corner, walking and dashing across seams")
	for x in range(-2,3):
		for y in range(-2,3):
			var point := center+Vector2(x,y)*40
			if absi(x)==2 or absi(y)==2:
				g.spawn("door_kit" if x==0 and y==2 else "stone_wall",point,false)
			else:
				g.spawn("wood_floor" if x<1 else "stone_floor",point,false)
	await physics_frame
	for x in [-1,1]:
		for y in [-1,1]:
			var join = g.panels[center+Vector2(x,y)*80]
			assert(join.bend==-y and join.branches==(1 if x==1 else 2))
			assert(join.panel_shift==Vector2(-12*x,-12*y))
			assert(join.get_child(0).position.y==-y*18)
			assert(join.get_child(1).position.x==-x*22)
	print("PASS four automatic corners without rotation")
	assert(g.panels[corner].hp==150)
	var start := center+Vector2(44,150)
	var door := center+Vector2(0,80)
	assert(c.open_route(start,center).is_empty())
	assert(f.closest_building(true)=="Door")
	var f_key := InputEventKey.new()
	f_key.keycode = KEY_F
	f_key.physical_keycode = KEY_F
	f_key.pressed = true
	var threshold: Vector2 = g.panels[door].footprint()
	p.position = threshold+Vector2.UP*21
	root.push_input(f_key,true)
	assert(g.panels[door].fuel>0)
	root.push_input(f_key,true)
	assert(g.panels[door].fuel==0)
	var door_click := InputEventMouseButton.new()
	door_click.button_index = MOUSE_BUTTON_RIGHT
	door_click.pressed = true
	door_click.position = g.get_canvas_transform()*threshold
	root.push_input(door_click,true)
	assert(g.panels[door].fuel>0)
	p.position = threshold
	root.push_input(f_key,true)
	assert(g.panels[door].fuel>0)
	p.position = threshold+Vector2.DOWN*22
	root.push_input(door_click,true)
	assert(g.panels[door].fuel==0)
	root.push_input(f_key,true)
	assert(g.panels[door].fuel>0)
	p.position = center
	print("PASS F and click inside/outside, obstructed door")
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
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	click.position = g.get_canvas_transform()*wall.footprint()
	root.push_input(click,true)
	assert(wall.hp==wall.maximum and f.bag.total("stone")==0)
	g.damage(wall,wall.maximum)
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
	# Navigation clearance alone does not guarantee that every wall can be built.
	for offset in [Vector2(80,-40),Vector2(80,0),Vector2(80,40),Vector2(80,80),Vector2(40,80)]:
		if not c.garden.valid(point+offset,"wall_kit") or c.garden.Atlas.flooded(point+offset):
			return false
	for x in range(-6,7):
		for y in range(-6,10):
			if c.grid.is_point_solid(Vector2i(point/20)+Vector2i(x,y)):
				return false
	return true
