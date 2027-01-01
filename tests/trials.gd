extends SceneTree

const Pack = preload("res://scripts/pack.gd")
const Atlas = preload("res://scripts/atlas.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	failed = failed or not ok

func key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)

func click(pos: Vector2,button: MouseButton) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = pos
		event.pressed = down
		root.push_input(event,true)

func capture(title: String) -> void:
	if DisplayServer.get_name()=="headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+title+".png")

func tune(c: Node) -> void:
	check(is_equal_approx(c.implants.odds({"mods":["husk","husk","leech_sac"]},0.1),0.21),"additive chance")
	var foe = c._spawn("Marked",c.player.position+Vector2.RIGHT*70,"briar")
	c.survival.health = 60
	c.implants.mark(foe,foe.position,1.0)
	foe.position += Vector2.DOWN*20
	var hp: float = foe.life.current
	c.implants.tick(c,1)
	check(c.implants.suns[0].point==foe.position and c.survival.health==60,"sun tracks target")
	c.implants.tick(c,1)
	check(c.survival.health==78 and foe.life.current==hp,"sun heals without damaging")
	c.strike(foe,1)
	check(foe.flash>0 and foe.get_node("View").material==null,"hit flash leaves attack layer alone")
	c.trials.levels = {"Tempo":1,"Frenzy":1}
	check(is_equal_approx(c.trials.attack_rate(),1.15),"stack attack speed")

func run() -> void:
	var world := preload("res://tests/fixture.gd").world()
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var c := world.get_node("Combat")
	var g := world.get_node("Garden")
	var p := world.get_node("Player")
	var j := world.get_node("Journal")
	var f := world.get_node("Foraging")
	var ui := world.get_node("Overlay/Guide")
	var base: Dictionary = j.snapshot()
	var start: Vector2 = p.position
	for site in f.sites.values():
		if site.id in ["stick","flint","vine"]:
			site.wait = 100
	f.guide.make(g,"bench_kit")
	check(f.guide.goal.is_finite() and f.guide.accessible(g,f.guide.goal) and f.drops.size()>0,"missing starter supply has reachable fallback")
	j.restore(base)
	var weapon := Pack.make("sword")
	f.bag.slots[0] = weapon
	var panel = ui.get_node("../PackUI")
	click(panel.box(0,false).get_center(),MOUSE_BUTTON_RIGHT)
	check(ui.page==6 and paused,"weapon popup")
	await capture("Weapon")
	key(KEY_ESCAPE)
	key(KEY_F6)
	key(KEY_L)
	check(ui.page==2 and c.implants.level(weapon)==1 and weapon.get("socket_tip",false),"debug weapon level and socket lesson")
	key(KEY_ESCAPE)
	weapon.xp = 0
	for i in 750:
		c.implants.hit(c,weapon,start,10)
	check(c.implants.level(weapon)==4,"weapon mastery")
	f.bag.insert(Pack.make("dew"))
	f.bag.insert(Pack.make("wing",3))
	c.implants.install(weapon,"dew",f.bag)
	for i in 3:
		c.implants.install(weapon,"wing",f.bag)
	check(weapon.mods.size()==3 and not c.implants.allows("dew","husk"),"compatible mods only")
	c.survival.health = 20
	key(KEY_G)
	check(c.survival.health==70 and is_equal_approx(weapon.implant_rest,39.5),"glass reed modified cooldown")
	click(panel.box(0,false).get_center(),MOUSE_BUTTON_RIGHT)
	await capture("Modifiers")
	key(KEY_ESCAPE)
	j.restore(j.snapshot())
	check(f.bag.slots[0].mods.size()==3,"weapon save")
	weapon = f.bag.slots[0]
	f.bag.insert(Pack.make("fire_gill"))
	click(panel.box(0,false).get_center(),MOUSE_BUTTON_RIGHT)
	click(ui.size*0.5+ui.sockets.CENTERS[2],MOUSE_BUTTON_LEFT)
	check(ui.sockets.options()[0]=="fire_gill","owned modifier sorted first")
	await capture("Swap")
	click(ui.size*0.5+Vector2(110,-150),MOUSE_BUTTON_LEFT)
	key(KEY_ESCAPE)
	check(weapon.mods[1]=="fire_gill" and f.bag.total("wing")==1,"replace modifier and refund")
	f.bag.insert(Pack.make("glow"))
	c.implants.install(weapon,"glow",f.bag,0)
	check(weapon.mods.is_empty() and f.bag.total("wing")==3 and f.bag.total("dew")==1,"swap main and refund incompatible mods")
	tune(c)
	j.restore(base)
	for gun in ["seed_shot","flare_gun","caster"]:
		f.bag.slots[0] = Pack.make(gun)
		f.bag.slots[0].ammo = 0
		f.bag.slots[12] = Pack.make("fire_gill" if gun=="flare_gun" else "pulp")
		key(KEY_R)
		f.advance_use(1.49)
		check(f.bag.slots[0].ammo==0 and f.use_left>0,"reload waits "+gun)
		f.advance_use(0.01)
		check(f.bag.slots[0].ammo>0 and f.bag.slots[12].is_empty(),"R reload "+gun)
	j.restore(base)
	f.bag.slots[0] = Pack.make("sword")
	var dummy = c._spawn("Dummy",start+Vector2.RIGHT*50,"briar")
	c.weapon_hit(dummy,1,f.bag.slots[0])
	check(f.bag.slots[0].xp==1,"enemy hit earns XP")
	for id in c.implants.PLANTS:
		var test := Pack.make("caster")
		test.xp = 750
		f.bag.slots[0] = test
		f.bag.slots[12] = Pack.make(id)
		c.implants.install(test,id,f.bag)
		check(test.get("implant")==id,"install "+id)
		c.implants.activate(c)
		c.implants.tick(c,0.01)
		if id=="glow":
			check(g.in_light(start),"light implant")
	j.restore(base)
	var upgrades = c.trials.progress
	for i in 5:
		p.position = upgrades.sites[i]
		key(KEY_F)
		check(c.trials.drops.size()==1 and not upgrades.search(c),"camp reward once")
		key(KEY_F)
		var batch: Array = c.trials.offers.pop_back()
		check(batch.size()==3 and batch.all(func(k): return c.trials.tier(k)==1),"uncommon only")
	j.restore(j.snapshot())
	check(upgrades.state.size()==5,"searched camps persist")
	j.restore(base)
	check(upgrades.state.is_empty(),"camp rollback")
	var old := base.duplicate(true)
	old.life.items[0] = Pack.make("core",2)
	old.field.chest[0] = Pack.make("plate")
	old.field.drops["0"] = {"item":Pack.make("quill")}
	old.field.discovery["core"] = true
	j.store.migrate_v7(old)
	check(old.life.items[0].id=="husk" and old.life.items[0].count==2 and old.field.chest[0].id=="carapace" and old.field.drops["0"].item.id=="wing" and old.field.discovery.has("husk"),"existing materials convert without loss")
	for id in ["sword","thorn","pike","ice_sabre"]:
		f.bag.slots[0] = Pack.make(id)
		f.bag.slots[0].durability = 7
		var cost: String = Pack.CATALOG[id].repair.keys()[0]
		key(KEY_R)
		check(f.bag.slots[0].durability==7,"no free repair "+id)
		f.bag.insert(Pack.make(cost))
		key(KEY_R)
		check(f.bag.total(cost)==0 and f.bag.slots[0].durability==Pack.CATALOG[id].durability,"repair "+id)
	j.restore(base)
	var rose = g.spawn("balm",start+Vector2(0,-80),false)
	rose.hp = 16.5
	var pet = g.add_pet("melon",start+Vector2(72,0))
	pet.hp = 12
	for unit in [rose,pet]:
		click(unit.get_global_transform_with_canvas()*Vector2(0,-12),MOUSE_BUTTON_RIGHT)
		check(paused and ui.page==3,"inspect ally")
		click(ui.size*0.5+ui.RECALL.get_center(),MOUSE_BUTTON_LEFT)
		check(not paused,"pickup closes panel")
	check(g.allies.is_empty() and f.bag.total("balm")==1 and f.bag.total("ally_melon")==1,"both forms recalled")
	var packed: Dictionary = j.snapshot()
	for i in range(2,f.bag.slots.size()):
		f.bag.slots[i] = Pack.make("sword")
	var blocked = g.spawn("light_plant",start+Vector2(0,75),false)
	check(not g.recall(blocked) and blocked in g.plants,"full pack leaves plant in place")
	check(j.check.valid(packed),"packed HP accepted")
	j.restore(packed)
	await capture("Returned")
	f.selected = 0
	g.equip()
	check(g.place(Vector2(800,400)) and g.plants.back().hp==16.5,"replant exact health")
	f.selected = 1
	click(Vector2(610,260),MOUSE_BUTTON_LEFT)
	check(g.allies.size()==1 and g.allies[0].hp==12,"resummon exact health")
	j.restore(base)
	var plant = g.spawn("pumpkin",start+Vector2.RIGHT*72,true)
	g.hostile(plant,0.01)
	p.position += Vector2.UP*28
	g.hostile(plant,0.2)
	check(plant.aim==plant.position,"stomp stays centered")
	var defender = g.spawn("light_plant",plant.position+Vector2.DOWN*56,false)
	p.position = start+Vector2.LEFT*360
	g.hostile(plant,0.6)
	check(defender.hp==55,"stomp damages planted ally")
	var mage = g.spawn("bell",defender.position+Vector2.RIGHT*85,true)
	g.hostile(mage,0.01)
	g.hostile(mage,0.65)
	check(mage.aim==defender.position and defender.hp==46,"wild plant targets defense without player")
	j.restore(base)
	c.barrage.launch("quiller",start,start+Vector2.RIGHT*40,10.0)
	p.position = start+Vector2.DOWN*100
	c.barrage.tick(c,0.35)
	check(c.barrage.fans[0].distance>40 and c.survival.health==100,"bullets continue beyond original mark")
	p.position = start+Vector2.RIGHT*120
	c.barrage.tick(c,0.25)
	check(c.survival.health==90,"swept collision beyond mark")
	j.restore(base)
	var puppy = c.get_node("stag")
	p.position = puppy.home+Vector2.DOWN*198
	p.get_node("Camera").reset_smoothing()
	puppy.boss.pending = "gurgle"
	puppy.boss.start(puppy,p.position)
	puppy.advance(1.17,c)
	for i in 42:
		puppy.advance(1.0/60,c)
	check(puppy.boss.volleys.size()>=2 and puppy.boss.volleys[0].distance>100,"multiple traveling bubble rows")
	await capture("BubbleRows")
	j.restore(base)
	var t = c.trials
	t.rng.seed = 983
	var counts := [0,0,0,0]
	for i in 10000:
		t.den_reward()
		var batch: Array = t.offers.pop_back()
		counts[t.tier(batch[0])] += 1
	check(abs(counts[0]-8000)<200 and abs(counts[1]-1500)<150 and abs(counts[2]-500)<100 and counts[3]==0,"den rarity distribution")
	t.levels = {"Wind":1,"Endurance":1,"Vitality":1,"Pack":1,"Colony":1,"Roots":1,"Forest":1,"Stride":1,"Edge":1,"Spikes":1}
	t.apply_stats(c)
	check(c.survival.health==105 and g.hp_bonus==40 and g.ally_limit==g.base_limit+3 and p.speed_bonus==2,"card bonuses")
	check(p.dash_bars==10 and p.dash_rate==0.5 and t.damage(8)==9 and is_equal_approx(t.damage(10,false),10.5),"stamina and attack cards")
	j.restore(j.snapshot())
	check(c.survival.health==105 and g.ally_limit==g.base_limit+3,"card reload")
	key(KEY_L)
	check(paused and ui.page==5,"inspect augments")
	await capture("Augments")
	key(KEY_L)
	j.restore(base)
	check(p.dash_rate==0.4 and g.hp_bonus==0 and c.survival.life.maximum==100,"reset cards")
	t.rng.seed = 214
	for id in Atlas.BOSSES:
		var foe = c.get_node(id)
		p.position = foe.home+Vector2.DOWN*100
		foe.rest = 1.0 # Keep the worm above ground for the scripted lethal hit.
		foe.boss.launch("bubble",foe.position)
		c.strike(foe,1)
		foe.advance(0.02,c)
		check(foe.hit_stop==0 and foe.push==Vector2.ZERO and foe.boss.volleys[0].distance>0,id+" projectiles continue through damage")
		c.strike(foe,99999)
		check(t.offers.is_empty() and t.drops.size()==1,"locked until pickup")
		p.position = foe.position+Vector2.DOWN*60
		if id=="stag":
			await capture("Shiny")
		key(KEY_F)
		check(t.drops.is_empty(),"collect physical boss drop with F")
		check(t.celebration>0 and t.offers.size()==1 and t.offers[0].size()==3,"boss offers three blessings")
		if id=="stag":
			p.get_node("Camera").reset_smoothing()
			await create_timer(0.42).timeout
			await capture("Victory")
		key(KEY_Y)
		check(paused and ui.page==4,"open blessings")
		await capture("Blessings")
		key(KEY_1)
		check(not paused and t.offers.is_empty(),"take one blessing")
		check(t.needs_review(),"new blessing shows L reminder")
		key(KEY_L)
		key(KEY_L)
		check(not t.needs_review(),"review clears reminder after closing")
	check(t.route.size()==3,"arenas unlock")
	for i in 3:
		p.position = Atlas.LAIRS[t.route[0]]
		t.tick(c,0.1)
		var guards: Array = c.enemies.filter(func(actor): return actor.origin=="trial")
		check(t.active and guards.size()==3+i,"trial group "+str(i))
		var data: Dictionary = j.snapshot()
		check(j.check.valid(data),"trial save accepted")
		j.restore(data)
		check(t.active and t.cleared==i and not t.levels.is_empty(),"trial and blessings reload")
		for actor in c.enemies.duplicate():
			if actor.origin=="trial":
				c.strike(actor,10000)
		t.tick(c,0.1)
		check(t.cleared==i+1 and not t.active,"trial cleared")
	check(t.route.size()==3,"new circuit")
	quit(int(failed))
