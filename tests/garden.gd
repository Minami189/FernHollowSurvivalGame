extends SceneTree

var failed := false

func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	failed = failed or not ok

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world(true)
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var g := world.get_node("Garden")
	var c := world.get_node("Combat")
	var f := world.get_node("Foraging")
	f.summoned_once = true # Free building after the tutorial.
	var p := world.get_node("Player")
	var s = c.survival
	var fx := world.get_node("Effects")
	check(g.plants.size()>=120 and f.chest.total("melon")==0,"wild plants replace free samples")
	var start: Vector2 = p.position
	c.hurt_player(5,start-Vector2(30,0))
	check(fx.voices.thump.playing and p.recoil.x>0,"impact sound and direction")
	for i in 15:
		await physics_frame
	check(p.position.x-start.x>25 and p.position.x-start.x<43 and p.recoil.is_zero_approx(),"stronger decaying push")
	c.hurt_player(0,start)
	check(p.recoil.is_zero_approx(),"rejected damage")
	p.position = start
	c.set_physics_process(false)
	g.set_physics_process(false)
	for plant in g.plants.slice(9):
		g.remove(plant)
	for plant in g.plants.duplicate():
		g.damage(plant,120)
	check(g.wilting.size()==9 and f.drops.is_empty(),"three second shake begins")
	for row in g.wilting:
		row.drop = true
	g.tick_wilting(3.4)
	check(f.drops.size()==9 and g.plants.is_empty(),"whole plants drop")
	var wild = g.spawn("light_plant",Vector2(840,480),true)
	await physics_frame
	g.hostile(wild,0.01)
	check(wild.warning>0,"hostile plant telegraphs")
	p.position = start+Vector2(0,60)
	g.hostile(wild,1)
	check(wild.cooldown>0,"dodged strike consumes cooldown")
	p.position = start
	g.hostile(wild,0.01)
	check(wild.warning==0,"cannot recast immediately after miss")
	wild.cooldown = 0
	g.hostile(wild,0.01)
	g.hostile(wild,1)
	check(p.recoil.x<0,"plant strikes player")
	p.advance(0.2,Vector2.ZERO,Vector2.RIGHT,false)
	p.position = start
	p.recoil = Vector2.ZERO
	s.health = 95
	f.selected = 5
	p.aim = Vector2.RIGHT
	for i in 4:
		c.recovery = 0
		c.attack()
	g.wilting.back().drop = true
	g.tick_wilting(3.4)
	check(g.plants.is_empty() and f.drops["10"].item.id=="light_plant","blade harvests intact plant")
	f.pickup("10")
	check(f.bag.total("light_plant")==1,"plant enters pack")
	check(not g.valid(start) and not g.valid(f.chest_position) and not g.valid(Vector2.ZERO),"protected sites")
	var point := Vector2(800,560)
	f.bag.insert(f.Pack.make("pumpkin"))
	g.choice = 1
	f.selected = 7
	check(g.place(point) and f.bag.total("pumpkin")==0,"placement consumes one")
	check(not g.valid(point),"no overlap")
	var wall = g.plants.back()
	c.path(start,Vector2(800,640))
	check(c.grid.is_point_solid(Vector2i(40,28)),"navigation blocks wall")
	var actor = c._spawn("WallTester",Vector2(920,480))
	actor.position = point+Vector2(0,36)
	actor.alerted = true
	await physics_frame
	var before: float = s.health
	actor.advance(0.01,c)
	check(not actor.barrier and not actor.route.is_empty(),"briar tries the opening first")
	# Simulate a crowd pinning this raider beside a pumpkin despite the open route.
	for i in 150:
		actor.position = point+Vector2(0,36)
		actor.advance(1.0/60,c)
		if wall.hp<wall.maximum:
			break
	check(wall.hp<wall.maximum and s.health==before,"blocked briar attacks wall")
	f.bag.insert(f.Pack.make("shell"))
	g.manage(wall,KEY_H)
	check(wall.hp==wall.maximum and f.bag.total("shell")==0,"compatible repair")
	actor.position = Vector2(920,480)
	g.manage(wall,KEY_M)
	check(g.place(Vector2(800,600)) and c.dirty,"relocation")
	g.cancel()
	g.manage(wall,KEY_DELETE)
	check(g.plants.is_empty() and f.drops.size()==10,"salvage")
	actor.position = Vector2(920,480)
	var turret = g.spawn("melon",Vector2(840,480),false)
	s.night = true
	s.fuel = 0
	g._physics_process(0.1)
	check(actor.life.current==48,"dark turret inactive")
	var lamp = g.spawn("light_plant",point,false)
	g._physics_process(0.1)
	check(turret.warning>0 and actor.life.current==48,"lit turret charges")
	actor.position = Vector2(1190,480)
	g._physics_process(turret.windup())
	check(turret.cooldown==0 and actor.life.current==48,"lost target stays ready")
	actor.position = Vector2(920,480)
	g._physics_process(0.01)
	g._physics_process(turret.windup())
	check(actor.life.current==43 and turret.beam>0,"lit turret fires")
	turret.cooldown = 0
	g._physics_process(0.01)
	actor.position += Vector2(40,0)
	g._physics_process(turret.windup())
	check(actor.life.current==43 and turret.cooldown>0,"missed seed spends cooldown")
	actor.position -= Vector2(40,0)
	turret.cooldown = 0
	g._physics_process(0.01)
	g._physics_process(0.13)
	actor.position = Vector2(1190,480)
	g._physics_process(0.13)
	check(turret.cooldown>0 and actor.life.current==43,"airborne volley completes after target leaves")
	actor.position = Vector2(920,480)
	check(g.in_light(start) and not g.in_light(Vector2.ZERO),"light coverage")
	g.remove(lamp)
	var post = g.spawn("post",point,false)
	f.bag.insert(f.Pack.make("glow",2))
	f.bag.insert(f.Pack.make("wood",3))
	f.discover()
	world.get_node("Garden").spawn("bench_kit",Vector2(787,416),false)
	p.position = f.bench_position
	check(f.craft(f.Crafting.RECIPES.find(preload("res://data/recipe_post.tres")))=="" and f.bag.total("post")==1,"post recipe")
	g.manage(post,KEY_U)
	g._physics_process(1)
	check(post.fuel==59 and g.in_light(start),"post fuel")
	s.night = false
	g._physics_process(1)
	check(post.fuel==59 and not g.shines(post),"daylight conserves post fuel")
	var save: Dictionary = f.snapshot()
	g.remove(post)
	f.restore(save)
	check(g.plants.any(func(item: Node2D) -> bool: return item.kind=="post" and item.fuel==59),"snapshot restores fuel")
	var key := InputEventKey.new()
	key.pressed = true
	for i in f.bag.slots.size():
		if f.bag.slots[i].get("id")=="post":
			f.bag.move(i,f.bag,7)
	key.keycode = KEY_8
	key.physical_keycode = KEY_8
	root.push_input(key,true)
	await process_frame
	await process_frame
	check(g.active and g.choice==3,"equipping a crafted post opens construction")
	await physics_frame
	await physics_frame
	var mouse := InputEventMouseMotion.new()
	mouse.position = g.get_canvas_transform()*Vector2(720,400)
	root.push_input(mouse,true)
	check(g.cursor()==Vector2(720,400) and g.allowed(),"pointer snaps to valid tile")
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://garden.png")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	click.position = g.get_canvas_transform()*Vector2(720,400)
	root.push_input(click,true)
	check(f.bag.total("post")==0 and g.plants.back().position==Vector2(720,400) and not c.requested,"click places without attacking")
	world.queue_free()
	await create_timer(0.3).timeout
	quit(1 if failed else 0)
