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

func capture(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func _initialize() -> void:
	run.call_deferred()


func residents(c: Node,index: int) -> Array:
	return c.enemies.filter(func(e): return e.origin=="resident_den" and e.den_id==index)

func run() -> void:
	var world := preload("res://tests/fixture.gd").world()
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	
	var c := world.get_node("Combat")
	var w := world.get_node("Wilderness")
	var waves := world.get_node("Waves")
	var waters := world.get_node("Waters")
	var j := world.get_node("Journal")
	var f := world.get_node("Foraging")
	var p := world.get_node("Player")
	var life = c.survival
	var start: Vector2 = p.position
	var bag: Pack = f.bag
	var old: Dictionary = j.snapshot()
	var legacy: Dictionary = old.duplicate(true)
	for d in legacy.combat.wild.dens:
		d.erase("hp")
	for a in legacy.combat.actors.values():
		a.erase("giant")
		a.hp /= 2 if a.species=="stag" else 3
	check(j.store.migrate_v2(legacy) and j.check.valid(legacy) and legacy.combat.actors==old.combat.actors,"legacy den and boss migration")
	bag.slots[0] = Pack.make("axe")
	bag.slots[0].durability = 1
	p.aim = Vector2.RIGHT
	var boar = w.spawn("boar",start+Vector2.RIGHT*35,"game")
	check(boar.neutral(),"boar passive")
	c.attack()
	check(c.recovery==0.75,"melee recovery")
	check(bag.slots[0].is_empty() and boar.life.current==62 and boar.angry and boar.flash==0.5,"last axe swing, flash and retaliation")
	check(boar.hit_stop==0.1 and boar.push.x>0,"boar hit reaction")
	boar.advance(0.2,c)
	boar.position = start+Vector2.RIGHT*35
	boar.advance(0.01,c)
	boar.advance(1,c)
	check(life.health==84 and boar.swing>0,"boar slash")
	p.advance(0.2,Vector2.ZERO,Vector2.RIGHT,false)
	c.strike(boar,999)
	var meat: Dictionary = f.drops.values().back().item
	check(meat.id=="boar_meat" and meat.count in [2,3],"boar drop")
	var bird = w.spawn("chicken",start+Vector2.LEFT*45,"game")
	c.strike(bird,8)
	check(bird.life.current==8,"chicken survives one sword hit")
	c.strike(bird,8)
	check(f.drops.values().back().item==Pack.make("chicken_meat"),"chicken drop")
	p.position = w.session.fire.position+Vector2.LEFT*35
	for id in Pack.ROAST:
		life.hunger = 0
		life.health = 30
		bag.slots[0] = Pack.make(id)
		check(f.cook() and bag.slots[0].id==id,"start cooking "+id)
		f.crafting.gourmet.advance(f,1.5)
		check(bag.slots[0].id==Pack.ROAST[id],"cook "+id)
		f.eat()
		f.advance_use(1.0)
		check(life.health==30+Pack.HEAL[Pack.ROAST[id]] and life.hunger==(40 if id=="boar_meat" else 30),"nutrition and healing "+id)
	life.health = 40
	bag.slots[0] = Pack.make("patch")
	f.eat()
	f.advance_use(1.0)
	check(life.health==65,"patch")
	bag.slots[0] = Pack.make("pumpkin_armor")
	f.eat()
	c.hurt_player(20)
	check(life.health==52 and f.armor==100,"armor reduction")
	var book := Book.new()
	for recipe in Book.RECIPES:
		if recipe.output not in ["pumpkin_armor","sword","seed_shot","patch","pike","tonic","ice_sabre","flare_gun"]:
			continue
		var trial := Pack.new()
		if recipe.refill:
			trial.insert(Pack.make(recipe.output))
			trial.slots[0].ammo = 0
		for id in recipe.costs:
			trial.insert(Pack.make(id,recipe.costs[id]))
		book.observe(trial)
		var err := book.transact(recipe,trial,null,["Workbench"],0,true)
		check(err=="" and trial.total(recipe.output)==1 and trial.slots[0].ammo==(recipe.amount if recipe.refill else Pack.CATALOG[recipe.output].ammo_capacity),recipe.id)
	j.restore(old)
	var den: Dictionary = w.dens[0]
	p.position = den.pos+Vector2.RIGHT*45
	w.Den.tick(w)
	check(residents(c,0).size()==2,"two emerge")
	c.strike(residents(c,0)[0],999)
	p.position = start
	w.Den.tick(w)
	var walker = residents(c,0)[0]
	walker.position = den.shore+Vector2(85,0)
	walker.pursuit_left = 0.0
	walker.advance(0.016,c)
	check(walker.going_home and walker in c.enemies,"walk home before hiding")
	walker.position = den.shore
	walker.advance(0.016,c)
	check(residents(c,0).is_empty(),"hide at home")
	p.position = den.pos+Vector2.RIGHT*45
	w.Den.tick(w)
	check(residents(c,0).size()==1,"one survivor")
	c.strike(residents(c,0)[0],999)
	w.Den.tick(w)
	check(residents(c,0).is_empty(),"both dead")
	life.day += 1
	w.Den.tick(w)
	check(residents(c,0).size()==2,"dawn replenishes")
	f.bag.slots[0] = Pack.make("sword")
	p.aim = Vector2.LEFT
	c.attack()
	check(den.hp==192 and residents(c,0).size()==5,"melee provokes three")
	c.strike(residents(c,0).back(),999)
	w.Den.damage(w,0,1)
	check(residents(c,0).size()==4,"no repeated reinforcements")
	var mid: Dictionary = j.snapshot()
	check(j.check.valid(mid),"den snapshot")
	j.restore(mid)
	check(w.dens[0].lost==den.lost and residents(c,0).size()==4,"reload losses")
	w.Den.damage(w,0,200)
	check(c.trials.drops.size()==1 and c.trials.offers.is_empty(),"one den draft")
	check(w.dens[0].hp==0,"den destroyed")
	p.position = start
	life.day = 4
	w.Den.tick(w)
	check(not c.enemies.any(func(a): return a.giant),"no giant before day five")
	life.day = 5
	w.Den.tick(w)
	var founders: Array = c.enemies.filter(func(a): return a.origin=="founder")
	var types := {}
	for nest in w.dens:
		if nest.hp>0:
			types[nest.species] = true
	check(founders.size()==types.size(),"one founder per surviving species")
	var giant = founders.filter(func(a): return a.species!="leech")[0]
	check(giant.stats.damage==2*Atlas.FAUNA[giant.species][5] and giant.life.current==2*Atlas.FAUNA[giant.species][3],"double stats")
	life.night = true
	w.Den.tick(w)

	check(w.dens.size()>12 and founders.any(func(a): return a.origin=="keeper" and w.dens[a.den_id].shore==a.home),"settlement at night")
	check(j.check.valid(j.snapshot()),"new dens save")
	j.restore(old)
	for i in 3:
		# A complete axolotl trio costs three slots. Opening wave one only has two.
		waves.begin(1)
		waves.launched = 1
		waves.launch()
		check(not waves.pending.has(Atlas.REGIONAL[i]),"locked "+Atlas.REGIONAL[i])
		waters.opened[i] = true
		waves.begin(1)
		waves.launched = 1
		waves.launch()
		check(waves.pending.has(Atlas.REGIONAL[i]),"unlocked "+Atlas.REGIONAL[i])
		waters.opened[i] = false
	waves.begin(1)
	var leech = w.spawn("leech",start+Vector2.RIGHT*25,"wild")
	leech.advance(0.01,c)
	leech.advance(1,c)
	leech.advance(1,c)
	check(leech.attached and life.health==90,"latch and drain")
	f.bag.slots[0] = Pack.make("sword")
	p.advance(0.2,Vector2.ZERO,Vector2.LEFT,false)
	p.position = start
	p.aim = Vector2.LEFT
	c.attack()
	check(leech.life.current==leech.life.maximum-8,"slash attached leech")
	c.strike(leech,999)
	var frost = w.spawn("frost_maw",start+Vector2.LEFT*80,"wild")
	frost.advance(0.01,c)
	frost.advance(2.7,c)
	check(life.health==65 and p.slow_time==3,"ice field")
	check(w.pack_at(start,"pit"),"create trio")
	var pack: Array = c.enemies.filter(func(a): return a.species=="axolotl")
	check(pack.size()==3,"three flankers")
	pack[0].position = start+Vector2.RIGHT*20
	c.strike(pack[0],999)
	check(life.health==43,"death explosion")
	j.restore(old)
	var aquatic: Array = w.dens.filter(func(d: Dictionary) -> bool: return d.species=="leech")
	var nest: Dictionary = aquatic.front()
	check(waters.touches_water(nest.pos) and nest.hp==150 and not waters.touches_water(nest.shore),"water nest and accessible bank")
	p.position = nest.shore
	p.aim = p.position.direction_to(nest.pos)
	f.bag.slots[0] = Pack.make("seed_shot")
	c.attack()
	for i in 30:
		c._physics_process(0.016)
	check(nest.hp==141,"shoot nest from shore")
	j.restore(old)
	p.position = Vector2(7240,50)
	w.check_pits()
	check(not w.pit_days.is_empty(),"fire pit activation")
	if not w.pit_days.is_empty():
		var pit: int = w.pit_days.values()[0]
		w.Den.tick(w)
		check(residents(c,pit).size()==3,"pit has three slots")
		if not residents(c,pit).is_empty():
			c.strike(residents(c,pit).front(),999)
			w.Den.tick(w)
			check(residents(c,pit).size()==2,"pit casualty persists")
			life.day += 1
			w.Den.tick(w)


			check(residents(c,pit).size()==3 and j.check.valid(j.snapshot()),"pit dawn and save")
	j.restore(old)
	w.populate_game()
	var birds = c.enemies.filter(func(a): return a.species=="chicken")
	var groups := {}
	for hen in birds:
		groups[hen.home] = groups.get(hen.home,0)+1
	check(birds.size()==44 and groups.values().all(func(n): return n in [2,3]),"44 chickens in flocks of two or three")
	check(c.enemies.filter(func(a): return a.species=="boar").size()==24,"24 boars")
	w.hide_actor(birds[0])
	w.populate_game(true)
	check(c.enemies.filter(func(a): return a.species=="chicken").size()==44,"chicken replenishment")
	j.restore(old)
	var garden := world.get_node("Garden")
	var pursuer = w.spawn("briar",start+Vector2(115,0),"wild")
	pursuer.home = start+Vector2(165,0)
	pursuer.alerted = true
	pursuer.chase = 3.995
	pursuer.advance(0.016,c)
	check(pursuer.alerted and not pursuer.going_home,"close chase persists")
	pursuer.position = start+Vector2(315,0)
	pursuer.chase = 3.995
	pursuer.advance(0.016,c)
	check(not pursuer.alerted and pursuer.going_home,"give up after four seconds")
	pursuer.position = start+Vector2(650,0)
	var witness = w.spawn("briar",pursuer.position+Vector2(60,0),"guard")
	var outside = w.spawn("briar",pursuer.position+Vector2(61,0),"guard")
	witness.going_home = true
	c.strike(pursuer,1)
	check(witness.alerted and not witness.going_home and not outside.alerted,"60 unit alert radius")
	check(not pursuer.going_home and pursuer.alerted and pursuer.chase==0,"distant hit interrupts return")
	pursuer.chase = 3.99
	c.strike(pursuer,1)
	pursuer.advance(0.02,c)
	check(pursuer.alerted and pursuer.chase<0.1,"nearby hit renews pursuit")
	pursuer.chase = 3.0
	c.strike(pursuer,1,false)
	check(pursuer.chase==0,"all damage renews pursuit")
	var witch = garden.spawn("hazel",start+Vector2(90,0),true)
	garden.hostile(witch,0.01)
	p.position += Vector2(0,25)
	garden.hostile(witch,0.25)
	check(witch.aim==p.position,"hex tracks initial movement")
	garden.hostile(witch,0.07)
	var hex_mark: Vector2 = witch.aim
	p.position += Vector2(0,52)
	garden.hostile(witch,0.31)
	check(p.grass_time==0 and witch.aim==hex_mark and witch.cooldown>0,"sidestep locked hex")
	p.grass_time = 0
	garden._physics_process(20.1)
	check(witch.warning>0,"standing still retriggers after cooldown")
	garden.hostile(witch,0.63)
	check(p.grass_time>0,"standing on the locked hex still transforms")
	j.restore(old)
	var near = w.spawn("briar",start+Vector2(80,0),"wild")
	var other = w.spawn("briar",start+Vector2(105,0),"wild")
	var healer = garden.add_pet("balm",start)
	healer._physics_process(0.01)
	check(near.life.current==48 and other.life.current==48,"healer cannot attack")
	var fighter = garden.add_pet("melon",start)
	fighter._physics_process(0.01)
	other.position = start+Vector2(30,0)
	fighter.cooldown = 0
	fighter._physics_process(0.01)
	check(fighter.find_focus()==near and near.life.current==48-2*7 and other.life.current==48,"sticky target")
	fighter.position = start+Vector2(-265,0)
	fighter._physics_process(0.01)
	check(fighter.regroup and fighter.focus=="","recall on leash")
	fighter.position = start
	fighter._physics_process(0.01)
	check(fighter.find_focus()==other,"reacquire closest to player")
	j.restore(old)
	f.spawn_drop(Pack.make("stick"),start+Vector2(12,0))
	f.spawn_drop(Pack.make("cord"),start+Vector2(22,0))
	press(KEY_F)
	check(f.bag.total("stick")==1 and f.bag.total("cord")==0,"F nearest loose drop")
	f.bag.spend("stick",1)
	press(KEY_F)
	f.bag.spend("cord",1)
	f.collect(Pack.make("flint"))
	f.summoned_once = true # Test unrestricted recipe search.
	garden.spawn("bench_kit",start+Vector2(0,60),false)
	press(KEY_C)
	var ui := world.get_node("Overlay/Recipes")
	var sword: int = Book.RECIPES.find_custom(func(r: Resource) -> bool: return r.id=="sword")
	check(f.active_station=="Workbench" and ui.rows.has(sword) and f.craft(sword,false)!="","C opens bench with separately discovered costs")
	press(KEY_SLASH)
	for letter in "sword":
		var e := InputEventKey.new()
		e.pressed = true
		e.unicode = letter.unicode_at(0)
		e.keycode = letter.to_upper().unicode_at(0)
		root.push_input(e,true)
	check(ui.rows==[sword],"search narrows known recipes")
	press(KEY_ENTER)
	ui.filters.tab = 6
	ui._refresh()
	check(ui.rows.is_empty(),"ready filter excludes short recipe")
	f.collect(Pack.make("flint"))
	f.collect(Pack.make("cord"))
	f.collect(Pack.make("stick"))
	check(ui.rows==[sword],"ready updates with quantities")
	if DisplayServer.get_name()!="headless":
		await capture("RecipeSearch")
	j.restore(old)
	var pack_ui := world.get_node("Overlay/PackUI")
	p.position = Vector2(880,440)
	garden.spawn("chest_kit",p.position,false)
	f.chest.insert(Pack.make("patch"))
	f.chest.insert(Pack.make("pike"))
	press(KEY_F)
	pack_ui.filters.tab = 1
	check(f.storing and pack_ui.excluded(f.chest.slots[0]) and not pack_ui.excluded(f.chest.slots[1]),"chest gear tab")
	pack_ui.filters.tab = 0
	pack_ui.filters.query = "patch"
	check(not pack_ui.excluded(f.chest.slots[0]) and pack_ui.excluded(f.chest.slots[1]),"chest search")
	if DisplayServer.get_name()!="headless":
		await capture("ChestSearch")
	j.restore(old)
	if DisplayServer.get_name()!="headless":
		life.night = true
		life.fuel = 0
		life.elapsed = 100
		life.exposure = 3.8
		await capture("NightEyes")
		j.restore(old)
	for i in 6:
		var id: String = (Atlas.GAME+["quiller"]+Atlas.REGIONAL)[i]
		var actor = w.spawn(id,start+Vector2(-250+100*i,-65),"wild")
		if id=="frost_maw" or id=="quiller":
			actor.target = actor.position+Vector2(60,67)
			actor.windup = 0.5
		if id=="boar":
			actor.target = actor.position+Vector2.DOWN*45
			actor.swing = 0.13
	for i in 8:
		f.bag.slots[i] = Pack.make(["pumpkin_armor","sword","seed_shot","patch","pike","tonic","ice_sabre","flare_gun"][i])
	f.eat()
	f.selected = 1
	p.aim = Vector2.RIGHT
	p.get_node("Avatar").queue_redraw()
	f.notice_left = 0
	world.process_mode = Node.PROCESS_MODE_DISABLED
	if DisplayServer.get_name()!="headless":
		await capture("Frontier")
		var sample = c.enemies.filter(func(a): return a.species=="boar")[0]
		sample.swing = 0
		c.strike(sample,32)
		sample.get_node("View").queue_redraw()
		sample.get_node("View").bars.queue_redraw()
		await capture("HitFeedback")
	world.queue_free()
	await process_frame
	quit(1 if failed else 0)
