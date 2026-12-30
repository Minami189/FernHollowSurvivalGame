extends SceneTree

const Atlas = preload("res://scripts/atlas.gd")
const Pack = preload("res://scripts/pack.gd")
const Book = preload("res://scripts/crafting.gd")
var failed := false

func check(ok: bool,title: String) -> void:
	print("PASS " if ok else "FAIL ",title)
	failed = failed or not ok

func press(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)

func shift_click(point: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.shift_pressed = true
		event.pressed = down
		root.push_input(event,true)

func capture(name: String) -> void:
	if DisplayServer.get_name()=="headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world(true)
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var f := world.get_node("Foraging")
	var g := world.get_node("Garden")
	var guide := world.get_node("Overlay/Guide")
	var c := world.get_node("Combat")
	var ui := world.get_node("Overlay/Recipes")
	var p := world.get_node("Player")
	check(world.SIZE==Vector2(14400,14400),"square playable area")
	check(Atlas.region(Atlas.LAIRS[1])==1 and Atlas.region(Atlas.LAIRS[2])==2,"east biomes")
	check(c.enemies.size()==3 and g.plants.size()>=120,"encounters populated")
	check(not c.path(Vector2(-2500,-900),Vector2(-2250,-680)).is_empty(),"negative map navigation")
	for i in 3:
		var boss = c.enemies[i]
		check(boss.species==Atlas.BOSSES[i] and Atlas.region(boss.position)==i,"regional boss "+str(i))
	var rng := RandomNumberGenerator.new()
	rng.seed = 988
	for i in 3:
		var local := 0
		var foreign := 0
		for roll in 2000:
			var id := Atlas.plant_roll(i,rng)
			if id in Atlas.SPECIAL[i]:
				local += 1
			elif id not in Atlas.COMMON:
				foreign += 1
		check(local>foreign*5 and foreign>0,"weighted regional rarity")
	press(KEY_V)
	check(guide.page==1 and paused,"atlas pauses")
	await capture("Atlas")
	var target := Vector2(3300,1500)
	var ping_start: Vector2 = p.position
	shift_click(guide.origin()+guide.project(target))
	guide._process(12.0)
	check(guide.page==1 and p.position==ping_start and guide.local_pings.size()==1 and guide.local_pings[0].point.distance_to(target)<0.1,"solo map ping stays while paused without teleport")
	press(KEY_V)
	guide._process(5.0)
	var ground_click := Vector2(360,220)
	var expected_ping: Vector2 = p.get_canvas_transform().affine_inverse()*ground_click
	shift_click(ground_click)
	check(guide.local_pings.size()==2 and guide.local_pings.back().point.is_equal_approx(expected_ping) and not c.held,"solo ground ping without attacking")
	guide._process(5.1)
	check(guide.local_pings.size()==1 and guide.local_pings[0].point.is_equal_approx(expected_ping),"solo pings expire independently")
	guide._process(5.0)
	check(guide.local_pings.is_empty(),"solo pings expire after ten seconds")
	press(KEY_V)
	press(KEY_F6)
	check(guide.page==2,"lab opens")
	press(KEY_TAB)
	check(guide.category(guide.entries[guide.index])=="Game","lab jumps groups")
	for recipe in Book.RECIPES:
		check(recipe.output in guide.entries,"lab includes "+recipe.output)
	var original_slots: Array = f.bag.slots.duplicate(true)
	guide.index = guide.entries.find("compass")
	guide.perform(KEY_ENTER)
	check(f.bag.total("compass")==1,"lab grants compass")
	guide.perform(KEY_R)
	check(f.bag.total("glow")>=1 and f.bag.total("stick")>=3,"lab grants compass materials")
	f.bag.restore_slots(original_slots)
	press(KEY_P)
	check(guide.page==0 and guide.local_pings.size()==1,"lab previews ping")
	guide._process(10.1)
	check(guide.local_pings.is_empty(),"preview expires")
	press(KEY_F6)
	guide.index = 0
	await capture("Lab")
	for i in guide.entries.size():
		guide.index = i
		guide.queue_redraw()
		await process_frame
	guide.index = 3
	guide.perform(KEY_I)
	check(f.bag.total("balm")==1,"grant plant")
	guide.perform(KEY_ENTER)
	check(g.plants.back().kind=="balm" and g.plants.back().wild and not paused,"spawn wild")
	press(KEY_F6)
	guide.index = guide.entries.find("queen")
	guide.perform(KEY_ENTER)
	check(c.enemies.back().species=="queen","spawn boss")
	# Keep the randomly placed trial boss out of later targeting tests.
	c.enemies.back().position = Vector2(4200,-1100)
	c.set_physics_process(false)
	var book := Book.new()
	var paired := {}
	for id in Atlas.FLORA:
		var info: Array = Atlas.FLORA[id]
		var foe: Array = Atlas.FAUNA[info[3]]
		var bag := Pack.new()
		bag.insert(Pack.make(id,2))
		bag.insert(Pack.make(foe[1],3))
		book.observe(bag)
		var ok := true
		for output in [info[1],info[1],Atlas.hybrid(id)]:
			for recipe in Book.RECIPES:
				if recipe.output==output:
					ok = ok and book.transact(recipe,bag,null,["Deconstructor"],0,true)==""
					break
		check(ok and bag.total(Atlas.hybrid(id))==1,"hybrid "+id)
		paired[info[3]] = true
	for id in Atlas.ALTERNATES:
		var part: String = Atlas.FAUNA[id][1]
		var seed: String = Atlas.ALTERNATES[id]
		var bag := Pack.new()
		bag.insert(Pack.make(Atlas.FLORA[seed][1],5))
		bag.insert(Pack.make(part,3))
		book.observe(bag)
		for recipe in Book.RECIPES:
			if recipe.output==Atlas.hybrid(seed) and recipe.costs.has(part) and book.transact(recipe,bag,null,["Deconstructor"],0,true)=="":
				paired[id] = true
	for id in Atlas.HYBRIDS:
		var pair: Dictionary = Atlas.HYBRIDS[id]
		var bag := Pack.new()
		bag.insert(Pack.make(Atlas.FLORA[pair.plant][1],5))
		bag.insert(Pack.make(Atlas.FAUNA[pair.foe][1],3))
		book.observe(bag)
		for recipe in Book.RECIPES:
			if recipe.output==Atlas.hybrid(id):
				check(book.transact(recipe,bag,null,["Deconstructor"],0,true)=="" and bag.total(recipe.output)==1,"mix "+id)
				paired[pair.foe] = true
		guide.index = guide.entries.find(Atlas.hybrid(id))
		check(guide.index>=0,"cheat lists "+id)
		guide.perform(KEY_A)
		check(f.bag.total(Atlas.hybrid(id))==1,"cheat grants "+id)
		f.bag.spend(Atlas.hybrid(id),1)
	check(paired.size()==Atlas.FAUNA.size()-Atlas.GAME.size(),"all hostiles have plant partners")
	f.bag.insert(Pack.make("ally_balm"))
	f.selected = 7
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.position = Vector2(490,260)
	click.button_index = MOUSE_BUTTON_LEFT
	root.push_input(click,true)
	check(g.allies.size()==1 and f.bag.total("ally_balm")==0,"deploy ally")
	if not g.allies.is_empty():
		var pet = g.allies[0]
		var start: Vector2 = pet.position
		p.position += Vector2(80,0)
		for i in 12:
			await physics_frame
		check(pet.position.distance_to(start)>1,"follows")
	press(KEY_J)
	check(g.order==1,"guard order")
	press(KEY_J)
	check(g.order==2,"passive order")
	var record: Dictionary = g.party_snapshot()
	g.restore_party({})
	g.restore_party(record)
	check(g.party_snapshot()==record,"ally snapshot round trip")
	check(g.summon("bell") and not g.summon("reed"),"companion cap")
	f.bag.insert(Pack.make("vine"))
	f._menu("Workbench")
	check(ui.rows.has(0) and Book.RECIPES[0].title=="Braided Cord","cord listed at workbench")
	f._menu("Craft")
	# Opening the pack can preserve a selected workbench recipe.
	ui.choice = ui.rows.front()
	press(KEY_UP)
	check(ui.first==0 and ui.choice==ui.rows.back(),"filtered list wraps")
	await capture("Recipes")
	f._menu("")
	var outpost: Vector2 = g.find_space(Vector2(-180,520),120,rng)
	var kit = g.spawn("bench_kit",outpost,false)
	p.position = kit.position+Vector2(40,0)
	check(f.closest_building()=="Workbench","outpost interaction")
	check(outpost.x<0 and g.find_space(outpost,120,rng).is_finite(),"outer construction")
	g.set_physics_process(false)
	for plant in g.plants.duplicate():
		g.remove(plant)
	g.restore_party({})
	p.position = Vector2(800,480)
	var point := Vector2(840,480)
	for id in ["balm","reed"]:
		c.survival.health = 50
		var healer = g.spawn(id,point,false)
		g._physics_process(0.1)
		check(c.survival.health>50,id+" heals")
		g.remove(healer)
	var fern = g.spawn("loom",point+Vector2(0,60),false)
	var rose = g.spawn("balm",point,false)
	c.survival.health = 50
	g._physics_process(0.1)
	check(is_equal_approx(c.survival.health,53.15),"fern boosts healing by five percent")
	g.remove(fern)
	g.remove(rose)
	var ordinary = c._spawn("GrassTest",point+Vector2(60,0))
	var guardian = c.enemies[0]
	guardian.position = point+Vector2(0,65)
	var hazel = g.spawn("hazel",point,false)
	g._physics_process(0.1)
	check(hazel.warning>0 and ordinary.grass_time==0,"hazel warns before transformation")
	g._physics_process(hazel.windup())
	check(ordinary.grass_time==4 and guardian.grass_time==0 and is_equal_approx(hazel.cooldown+hazel.windup(),20.0),"hazel protects bosses")
	ordinary.advance(4.1,c)
	g._physics_process(2)
	check(ordinary.grass_time==0,"grass expires before recast")
	g.remove(hazel)
	ordinary.position = Vector2(1300,480)
	for id in ["loom","hazel","bell"]:
		var attacker = g.spawn(id,point,true)
		g.hostile(attacker,0.1)
		g.hostile(attacker,1)
		check({"loom":p.slow_time>0,"hazel":p.grass_time>0,"bell":attacker.beam>0}[id],"wild "+id)
		g.remove(attacker)
	p.advance(3,Vector2.ZERO,Vector2.RIGHT,false)
	check(p.slow_time==0 and p.grass_time==0,"player recovers")
	for id in ["coal"]:
		var generator = g.spawn(id,point,false)
		var expected: String = "ember"
		var key := str(f.next_drop)
		g.produce(generator,120.0)
		check(f.drops.has(key) and f.drops[key].item.id==expected,id+" produces "+expected)
		g.remove(generator)
	var lamp = g.spawn("flare",point,false)
	check(g.in_light(p.position),"Sunspire light")
	g.remove(lamp)
	var foe = ordinary
	guardian.position = guardian.home
	foe.position = point+Vector2(15,0)
	for id in ["bell","burr"]:
		var tower = g.spawn(id,point,false)
		c.survival.night = id=="bell"
		c.survival.fuel = 0
		var hp: float = foe.life.current
		g._physics_process(0.1)
		check(tower.warning>0 and foe.life.current==hp,id+" charges before damage")
		g._physics_process(tower.windup())
		check(is_equal_approx(hp-foe.life.current,15.0 if id=="burr" else 7.0),id+" defends")
		if id=="burr":
			g.damage(tower,200)
			g._physics_process(1)
			check(tower not in g.plants and not g.party_snapshot().has("burrs"),"outer burrs disappear with their crown")
		else:
			g.remove(tower)
	for id in ["bench_kit","lab_kit","chest_kit","post"]:
		var trial := Pack.new()
		for r in Book.RECIPES:
			if r.output==id:
				for cost in r.costs:
					trial.insert(Pack.make(cost,r.costs[cost]))
				book.observe(trial)
				check(book.transact(r,trial,null,["Workbench"],0,true)=="" and trial.total(id)==1,id+" craft")
	world.queue_free()
	await create_timer(0.3).timeout
	quit(1 if failed else 0)
