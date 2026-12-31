extends SceneTree

const Atlas = preload("res://scripts/atlas.gd")
const Pack = preload("res://scripts/pack.gd")
const Book = preload("res://scripts/crafting.gd")
var failed := false

func check(ok: bool,title: String) -> void:
	print("PASS " if ok else "FAIL ",title)
	failed = failed or not ok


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
	var p := world.get_node("Player")
	var j := world.get_node("Journal")
	var life = c.survival
	var empty: Dictionary = g.party_snapshot()
	var point := Vector2(880,480)
	var tank = g.add_pet("pumpkin",point)
	var foe = c._spawn("Biter",Vector2(904,480))
	foe.advance(0.01,c)
	check(tank.maximum==192 and foe.target==point and foe.windup>0,"three times Light Plant HP and taunt")
	foe.advance(1,c)
	check(tank.hp<192 and life.health==100 and foe.life.current==45.5,"slam on actual enemy impact")
	g.order = 2
	check(not g.taunting_pet(foe),"passive releases taunt")
	g.restore_party(empty)
	g.add_pet("hazel",point+Vector2(240,0))
	c.hurt_player(0)
	check(p.shield_time==0,"no shield for zero damage")
	c.hurt_player(1)
	check(life.health==100 and p.shield_time==5,"Hart blocks even a small hit at distance")
	p.advance(0.1,Vector2.RIGHT,Vector2.RIGHT,true)
	c.hurt_player(999)
	check(life.health==100 and is_equal_approx(p.shield_time,4.9) and p.position.x>800 and p.dash_left>0,"movement and dash during fixed immunity")
	var mid: Dictionary = g.party_snapshot()
	p.shield_time = 0
	g.restore_party(mid)
	check(is_equal_approx(p.shield_time,4.9),"shield duration restored")
	p.advance(4.9,Vector2.ZERO,Vector2.RIGHT,false)
	check(p.shield_time==0 and is_equal_approx(p.hart_cooldown,15.0),"shield expires while cooldown remains")
	c.hurt_player(4)
	check(life.health==96 and p.shield_time==0,"cooldown allows incoming damage")
	p.advance(14.99,Vector2.ZERO,Vector2.RIGHT,false)
	c.hurt_player(1)
	check(life.health==95 and p.hart_cooldown>0,"last cooldown fraction still vulnerable")
	life.health = 100
	p.advance(0.01,Vector2.ZERO,Vector2.RIGHT,false)
	life.hunger = 0
	life.advance(1,false,0)
	check(life.health==100 and p.shield_time==5,"starvation triggers protection")
	p.advance(20,Vector2.ZERO,Vector2.RIGHT,false)
	life.hunger = 50
	life.night = true
	life.advance(5,false,999)
	check(life.health==100 and p.shield_time==5 and life.exposure==0,"darkness triggers protection")
	g.hit_ally(g.allies[0],999)
	c.hurt_player(25)
	check(life.health==100,"active shield survives Hart death")
	p.advance(5,Vector2.ZERO,Vector2.RIGHT,false)
	c.hurt_player(25)
	check(life.health==75,"damage returns after Hart loss")
	p.position = Vector2(800,480)
	p.recoil = Vector2.ZERO
	g.restore_party(empty)
	var before_roll: float = foe.life.current
	var rolling = g.add_pet("burr",point)
	rolling._physics_process(0.016)
	rolling._physics_process(0.016)
	check(foe.stunned>1 and rolling.cooldown>9.9,"rolling stun and cooldown")
	check(is_equal_approx(before_roll-foe.life.current,15.0),"Spine Hound base damage")
	foe.advance(2,c)
	g.restore_party(empty)
	var nurse = g.add_pet("reed",point)
	nurse.hp = 33
	life.night = true
	life.fuel = 0
	g.tend_party(1)
	check(world.get_node("Effects").healing.has(p) and not world.get_node("Effects").healing.has(nurse),"only player receives healing in darkness")
	check(nurse.hp==33 and life.health==77,"Glasswing cannot regenerate in darkness")
	g.restore_party(empty)
	var bird = g.add_pet("bell",point)
	var second = c._spawn("Second",Vector2(937,480))
	var third = c._spawn("Third",Vector2(970,480))
	var fourth = c._spawn("Fourth",Vector2(1004,480))
	var first_hp: float = foe.life.current
	bird._physics_process(0.016)
	check(bird.bolts.size()==4 and foe.life.current==first_hp-10 and second.life.current==43 and third.life.current==43 and fourth.life.current==48,"lightning primary and two smaller bounces")
	g.restore_party(empty)
	var cub = g.add_pet("coal",point)
	var before: float = foe.life.current
	cub._physics_process(0.016)
	for i in 32:
		cub._physics_process(0.016)
	check(cub.remaining>2 and foe.life.current==before-6.5,"bite and burn")
	g.hit_ally(cub,20)
	check(cub.hp==cub.maximum,"latched cub is invulnerable")
	cub.remaining = 0
	g.hit_ally(cub,20)
	check(cub.hp<cub.maximum,"cub takes damage after unlatching")
	g.restore_party(empty)
	var wisp = g.add_pet("flare",point)
	wisp._physics_process(0.016)
	foe.position.x += 8
	wisp.channel(0.2)
	check(wisp.mark==foe.position and g.in_light(wisp.position) and wisp.cooldown==5,"moving sun mark and permanent light")
	check(c.sun_multiplier(foe)==1.5 and c.sun_multiplier(second)==1.0,"sun vulnerability is target specific")
	c.implants.mark(foe,foe.position,1.0)
	var marked_hp: float = foe.life.current
	c.strike(foe,2)
	check(foe.life.current==marked_hp-3,"overlapping marks grant one 50% bonus")
	life.health = 10
	wisp.hp = 10
	before = foe.life.current
	wisp.channel(2)
	check(c.sun_multiplier(foe)==1.5,"implant mark persists after wisp")
	c.implants.suns.clear()
	check(c.sun_multiplier(foe)==1.0,"vulnerability ends with last mark")
	check(foe.life.current==before and life.health==28 and wisp.hp==28,"sun heals without harming enemies")
	g.restore_party(empty)
	var coal = g.spawn("coal",point,false)
	g._physics_process(0.01)
	g._physics_process(coal.windup())
	check(coal.heat.left>4 and foe.life.current<before,"planted cinders")
	foe.position += Vector2(0,20)
	var angle: float = coal.heat.heading
	g._physics_process(0.1)
	check(absf(angle-coal.heat.heading)>0 and absf(angle-coal.heat.heading)<0.09,"limited tracking speed")
	g.add_pet("flare",p.position)._physics_process(0.016)
	var active: Dictionary = j.snapshot()
	check(j.check.valid(active),"active snapshot accepted")
	j.restore(active)
	check(j.snapshot()==active,"cinders and mark restored")
	var old: Dictionary = active.duplicate(true)
	old.erase("has_dashed")
	old.field.party.erase("bush")
	for pet in old.field.party.pets:
		pet.pop_back()
	for row in old.field.garden:
		row.resize(9) # Version 1 predates both heat and facing.
	for actor in old.combat.actors.values():
		actor.erase("stunned")
	check(j.store.migrate_v1(old) and j.check.valid(old),"old save migration")
	g.restore_party(empty)
	g.remove(g.plants.back())
	var wild = g.spawn("coal",point,true)
	before = life.health
	g._physics_process(0.01)
	g._physics_process(wild.windup())
	check(life.health<before,"wild cinders")
	for i in 51:
		g._physics_process(0.1)
	check(wild.heat.left==0 and wild.heat.rest>0,"flame stream ends")
	g.remove(wild)
	life.health = 100
	for hostile in [true,false]:
		var lamp = g.spawn("flare",point,hostile)
		var test_foe = c._spawn("SunTest"+str(hostile),point+Vector2(0,25))
		g._physics_process(0.01)
		check(lamp.heat.left==0,"sun dormant until struck")
		g.damage(lamp,2)
		for i in 40:
			g._physics_process(0.1)
		check(lamp.heat.radius==144 and (life.health<100 if hostile else test_foe.life.current<48),"growing and capped aura "+str(hostile))
		g.remove(lamp)
	for id in Atlas.ROLES:
		check(preload("res://scripts/botanical_art.gd").sprite(Atlas.hybrid(id)).get_width()>10,"sprite "+id)
	g.restore_party(empty)
	var witch = g.add_pet("witch",point)
	var close = c._spawn("BeamNear",point+Vector2(45,0))
	var far = c._spawn("BeamFar",point+Vector2(95,0))
	witch.focus = witch.tag(far)
	witch._physics_process(0.016)
	check(witch.remaining==10 and witch.cooldown==25,"witch starts channel")
	var behind = c._spawn("BehindBeam",point+Vector2(120,5))
	var outside = c._spawn("BeyondBeam",point+Vector2(152,6))
	far.position.y += 4
	witch.channel(1)
	check(witch.mark==far.position and close.life.current==38 and far.life.current==38,"piercing beam tracks and deals 10 DPS")
	check(witch.beam_end().is_equal_approx(witch.position+(far.position-witch.position)*1.3),"beam tracks 30 percent past target")
	check(behind.life.current==38 and outside.life.current==48,"overshoot hits second row only within reach")
	for extra in [behind,outside]:
		c.enemies.erase(extra)
		extra.free()
	g.hit_ally(witch,1)
	witch.channel(1)
	g.hit_ally(witch,1)
	witch.channel(1)
	check(witch.remaining==0 and far.life.current==18,"hits end beam after two seconds without extending it")
	for target in [close,far]:
		target.life.current = 33
	witch.position = point
	# Test the leash along an unobstructed lane, independent of tree placement.
	for i in 16:
		far.position = point+Vector2.RIGHT.rotated(i*TAU/16)*325
		if g.visible_target(witch,far):
			break
	check(g.visible_target(witch,far),"clear beam lane")
	witch.remaining = 6.0
	p.position = point-Vector2(360,0)
	witch._physics_process(0.016)
	check(witch.remaining>5 and witch.mark==far.position,"beam survives extended target and owner distance")
	far.position = point+Vector2(663,0)
	witch.channel(0.016)
	check(witch.remaining==0,"beam breaks beyond 662.5 units")
	p.position = Vector2(800,480)
	far.position = point+Vector2(95,0)
	var ghost = g.add_pet("ghost",p.position)
	life.health = 100
	life.damage(20,"test")
	check(ghost.remaining>0 and ghost.pulse==20,"bell begins rush with actual HP lost")
	var start: Vector2 = ghost.position
	close.windup = 0.4
	far.charge = Vector2(55,0)
	ghost._physics_process(1.0/60)
	check(ghost.position.distance_to(start)>0 and ghost.flash<=0,"bell moves before ringing")
	for i in 24:
		ghost._physics_process(1.0/60)
		if ghost.flash>0: break
	check(ghost.cooldown==3 and ghost.position.distance_to(start)<ghost.mark.distance_to(start),"bell immediately heads home")
	life.damage(20,"test")
	check(close.life.current==13 and far.life.current==13 and ghost.remaining==0,"bell counters full loss once")
	check(close.stunned==1 and far.stunned==1 and close.windup==0 and far.charge==Vector2.ZERO,"bell interrupts and stuns every enemy hit")
	for i in 59:
		close.advance(1.0/60,c)
	check(close.stunned>0,"bell stun lasts a full second")
	close.advance(1.0/60,c)
	check(close.stunned==0,"knockback does not extend bell stun")
	ghost.cooldown = 0
	g.hit_ally(witch,2)
	check(ghost.pulse==2 and ghost.remaining>0,"ally damage starts counter")
	ghost.counter(0.4)
	ghost.cooldown = 0
	g.hit_ally(ghost,3)
	check(ghost.pulse==3 and ghost.remaining>0,"bell counters its own damage")
	ghost.counter(0.4)
	ghost.cooldown = 0
	var planted = g.spawn("balm",point+Vector2(0,48),false)
	g.damage(planted,4)
	check(ghost.pulse==4 and ghost.remaining>0,"planted ally triggers counter")
	check(ghost.BELL_RADIUS==370 and g.PLANT_DROP_CHANCE==0.60,"bell radius and plant loot rate")
	var new_party: Dictionary = g.party_snapshot()
	g.restore_party(new_party)
	check(g.party_snapshot()==new_party,"new companion save round trip")
	var blade = Pack.make("sword")
	blade.implant = "barb"
	c.field.bag.slots[c.field.selected] = blade
	c.implants.activate(c)
	check(blade.implant_rest==50 and c.implants.roll_damage==9,"Burr Crown damage and cooldown")
	g.restore_party(empty)
	var one = g.add_pet("reed",point)
	var two = g.add_pet("balm",point)
	for i in 10:
		one.separate(g.allies,1.0/60)
		two.separate(g.allies,1.0/60)
	check(one.position.distance_to(two.position)>=31.9,"stacked companions separate")
	if DisplayServer.get_name()!="headless":
		g.restore_party(empty)
		for actor in c.enemies.duplicate():
			if not actor.boss:
				c.enemies.erase(actor)
				actor.free()
		var home := p.position as Vector2
		var preview = g.add_pet("pumpkin",home+Vector2(-114,-45))
		preview.flash = 0.23
		var sun = g.add_pet("flare",home+Vector2(50,5))
		sun.mark = home+Vector2(175,-14)
		sun.remaining = 1.15
		c._spawn("Marked",sun.mark).alerted = true
		c._spawn("Taunted",home+Vector2(-177,-52)).alerted = true
		life.fuel = 360
		life.night = false
		life.elapsed = 163
		for i in 8:
			g.field.bag.slots[i] = Pack.make(Atlas.hybrid(Atlas.FLORA.keys()[i]))
		paused = true
		world.process_mode = Node.PROCESS_MODE_DISABLED
		paused = false
		world.get_node("Overlay/HUD")._process(0)
		world.get_node("Campfire").queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://HybridPreview.png")
		g.restore_party(empty)
		g.add_pet("hazel",home+Vector2(-105,-36))
		var healer = g.add_pet("reed",home+Vector2(65,12))
		healer.hp = 26
		life.health = 68
		c.hurt_player(2)
		p.shield_time -= 0.42
		var fx := world.get_node("Effects")
		fx.healing.clear()
		g.tend_party(0.5)
		fx._process(0.4)
		p.get_node("Avatar").queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://GrassGuard.png")
		p.get_node("Avatar").queue_redraw()
		g.spawn("coal",home+Vector2(-110,60),true).heat.left = 3.0
		var aura = g.spawn("flare",home+Vector2(120,-80),false)
		aura.heat.left = 1.0
		aura.heat.radius = 96.0
		var bolt = g.add_pet("bell",home-Vector2(20,60))
		bolt.tracer = 0.2
		bolt.bolts = PackedVector2Array([bolt.position,home,home+Vector2(175,-14)])
		await process_frame
		await RenderingServer.frame_post_draw
	world.free()
	quit(int(failed))
