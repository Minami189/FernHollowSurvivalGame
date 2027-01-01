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
	if DisplayServer.get_name()=="headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world()
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var c := world.get_node("Combat")
	var g := world.get_node("Garden")
	var w := world.get_node("Wilderness")
	var p := world.get_node("Player")
	var j := world.get_node("Journal")
	var f := world.get_node("Foraging")
	var directions = world.get_node("Overlay/HUD").guide
	var s = c.survival
	var base: Dictionary = j.snapshot()
	var start: Vector2 = p.position
	for d in range(1,14):
		s.day = d
		s.night = true
		var night: float = s.duration()
		s.night = false
		check(is_equal_approx(night+s.duration(),600.0) and is_equal_approx(night,minf(300,180+12*(d-1))),"night length day "+str(d))
		check(w.rules.wave_count(d)==(2 if d<6 else 3),"wave count day "+str(d))
	s.day = 1
	directions.refresh(g)
	check(directions.goal.is_finite() and directions.material=="stick" and directions.message.contains("Press F or left-click"),"guide explains first pickup")
	f.bag.insert(Pack.make("stick",2))
	directions.refresh(g)
	check(directions.material=="vine" and directions.message.contains("gather fiber grass"),"guide distinguishes harvesting")
	f.bag.insert(Pack.make("vine",3))
	directions.refresh(g)
	check(directions.recipe_index==0 and f.craft(0)=="","guide braids cord before workbench")
	directions.refresh(g)
	check(directions.material=="flint" and directions.message.contains("pick up flint"),"guide explains flint pickup")
	p.stun_time = 0.1
	p.advance(0.01,Vector2.RIGHT,Vector2.RIGHT,true)
	check(not p.has_dashed,"blocked dash keeps lesson")
	p.stun_time = 0
	p.advance(0.01,Vector2.RIGHT,Vector2.RIGHT,true)
	var learned: Dictionary = j.snapshot()
	j.restore(learned)
	check(p.has_dashed and j.check.valid(learned),"dash lesson completed across save")
	learned.erase("has_dashed")
	for row in learned.field.garden:
		row.pop_back()
	check(j.check.valid(learned),"old guide and plant saves load")
	j.restore(base)
	s.night = true
	p.position += Vector2(200,0)
	directions.refresh(g)
	check(directions.goal==g.session.fire.position,"campfire marked at night")
	j.restore(base)
	var wild = g.plants.filter(func(plant): return plant.kind=="balm")[0]
	var old_pos: Vector2 = wild.position
	g.damage(wild,1000)
	check(w.regrowth.size()==1 and w.regrowth[0].day==3,"rare plant cooldown")
	var queued: Dictionary = j.snapshot()
	j.restore(queued)
	s.day = 2
	w.regrow()
	check(w.regrowth.size()==1,"no early rare respawn")
	s.day = 3
	w.regrow()
	check(w.regrowth.is_empty() and g.plants.back().kind=="balm" and not f.scatter.protected(f,g.plants.back().position) and f.scatter.region(g.plants.back().position)==f.scatter.region(old_pos),"rare regrowth after load")
	j.restore(base)
	for species in ["quiller","frost_maw"]:
		var ranged = c._spawn("Ranged",start+Vector2.RIGHT*90,species)
		ranged.advance(0.01,c)
		var mark: Vector2 = p.position
		p.position = ranged.position+Vector2(40,24)
		var lock := 0.36
		if species=="frost_maw":
			lock = 2.6/1.5
			check(is_equal_approx(ranged.windup,lock) and ranged.aim_locked() and ranged.target==mark,"immediate fixed frost cast")
		else:
			ranged.advance(ranged.stats.windup-lock,c)
			mark = p.position
			check(ranged.target==mark and ranged.aim_locked(),"quiller tracks until commitment")
			check(ranged.attack_facing==-1 and ranged.target.x>ranged.position.x,"quiller facing remains fixed")
		p.position += Vector2.UP*95
		ranged.advance(lock*0.5,c)
		check(ranged.target==mark,species+" does not home")
		if species=="quiller":
			check(c.barrage.fans.size()==3 and c.barrage.fans[0].rays.size()==1,"single quill every 90 ms")
			var origin: Vector2 = ranged.position
			ranged.position += Vector2.RIGHT*12
			var save: Dictionary = j.snapshot()
			check(j.check.valid(save),"mid-flight save valid")
			j.restore(save)
			ranged = c.get_node("Ranged")
			check(ranged.launch_point==origin and ranged.target==mark and ranged.attack_facing==-1,"launch and target survive knockback and reload")
		ranged.advance(lock*0.5+0.001,c)
		if species=="quiller":
			check(c.barrage.fans.size()==5 and ranged.rest==5.0,"five shots then five second cooldown")
		check(s.health==100 and ranged.rest>0,species+" sidestep avoids impact")
		p.position = mark
		ranged.rest = 0
		ranged.advance(0.01,c)
		ranged.advance(ranged.stats.windup+0.01,c)
		c.barrage.tick(c,0.45)
		check(s.health<100,species+" hits stationary target")
		j.restore(base)
	for kind in ["melon","balm","bell"]:
		var cast = g.spawn(kind,start+Vector2.RIGHT*70,true)
		g.hostile(cast,0.01)
		p.position = cast.position+Vector2(15,20)
		g.hostile(cast,0.33 if kind=="bell" else 0.18)
		var mark: Vector2 = p.position
		check(cast.facing_left and cast.aim==mark and cast.aim_locked(),kind+" tracks until release or final warning")
		p.position += Vector2.UP*60
		g.hostile(cast,0.5)
		check(cast.aim==mark and s.health==100 and cast.cooldown>0,kind+" misses after dodge")
		j.restore(base)
	var violet = c._spawn("Violet",start+Vector2.RIGHT*60,"mottle")
	violet.advance(0.01,c)
	p.position = start+Vector2(60,55)
	violet.advance(0.1,c)
	check(violet.target==p.position and violet.in_slash(p.position) and not violet.in_slash(start),"mottle aims its ground smash")
	violet.advance(0.50,c)
	var locked: Vector2 = violet.target
	p.position += Vector2.RIGHT*40
	violet.advance(0.2,c)
	check(violet.target==locked and c.barrage.fans.size()==1 and s.health==100,"smash commits before impact")
	c.barrage.tick(c,0.18)
	check(s.health==100,"sidestep avoids spikes")
	c.barrage.tick(c,0.4)
	p.position = locked
	c.barrage.launch("mottle",violet.position,locked,20.0)
	c.barrage.tick(c,0.08)
	check(s.health==100,"no damage before spike front arrives")
	var saved_wave: Dictionary = c.snapshot()
	check(c.barrage.valid(saved_wave.fans),"spike flight can be saved")
	c.barrage.tick(c,0.12)
	c.barrage.tick(c,0.03)
	check(s.health==80,"advancing spikes hit only once")
	c.barrage.tick(c,0.4)
	check(c.barrage.fans.is_empty(),"spike wake fades")
	check(is_equal_approx(violet.get_node("View").scale.x,1.4) and violet.life.maximum==120,"mottle mass")
	violet.enlarge()
	check(is_equal_approx(violet.get_node("Shape").scale.x,1.4*1.55) and violet.life.maximum==240,"giant inherits mottle size")
	j.restore(base)
	var wall = g.spawn("wall_kit",start+Vector2.DOWN*40,false)
	var wall_hp: float = wall.hp
	c.barrage.launch("mottle",start+Vector2.DOWN*90,start,20.0)
	c.barrage.tick(c,0.35)
	check(wall.hp==wall_hp-20 and s.health==100 and c.barrage.fans.is_empty(),"wall absorbs smash and shields player")
	j.restore(base)
	var blue = c._spawn("Blue",start+Vector2.RIGHT*98,"skipper")
	blue.advance(0.01,c)
	blue.advance(0.60,c)
	check(blue.aim_locked() and blue.life.maximum==52 and is_equal_approx(blue.get_node("View").scale.x,1.2),"skipper braces and locks")
	blue.advance(0.20,c)
	check(blue.charge.length()>0 and s.health==100,"blue commits to charge")
	for i in 20:
		if blue.charge.is_zero_approx():
			break
		blue.advance(1.0/60,c)
	check(s.health==90 and p.stun_time==0.2 and blue.charge.is_zero_approx(),"contact ends charge and stuns once")
	j.restore(base)
	var sample_rng := RandomNumberGenerator.new()
	sample_rng.seed = 704
	var roam_counts := {"briar":0,"skipper":0,"mottle":0,"quiller":0}
	var wave_counts := roam_counts.duplicate()
	for i in 10000:
		roam_counts[w.rules.roamer(Atlas.WILD,sample_rng)] += 1
		wave_counts[w.rules.wave_species(Atlas.WILD,10,2,sample_rng)] += 1
	for kind in ["mottle","skipper"]:
		check(roam_counts[kind]<2000 and wave_counts[kind]<2500 and roam_counts[kind]>1000,kind+" reduced frequency "+str([roam_counts[kind],wave_counts[kind]]))
		var den: Dictionary = w.Den.create(start,kind,1)
		var index: int = w.dens.size()
		w.dens.append(den)
		w.Den.call_residents(w,index)
		var count_residents := func() -> int:
			return c.enemies.filter(func(e): return e.origin=="resident_den" and e.den_id==index).size()
		check(count_residents.call()==1,kind+" one defender")
		den.provoked = true
		w.Den.call_residents(w,index)
		check(count_residents.call()==3,kind+" two reinforcements")
		j.restore(base)
	var previous := base.duplicate(true)
	previous.life.elapsed = 480.0
	previous.field.sites.branch.wait = 900.0
	j.store.migrate_v4(previous)
	check(previous.life.elapsed==210.0 and previous.field.sites.branch.wait==450.0,"legacy daylight and regrowth progress")
	previous = base.duplicate(true)
	previous.life.night = true
	previous.life.elapsed = 120.0
	previous.combat.waves.launched = 1
	j.store.migrate_v4(previous)
	check(previous.life.elapsed==90.0 and previous.combat.waves.next==102.0,"legacy night progress and next wave")
	var tools := base.duplicate(true)
	tools.life.items[0] = Pack.make("axe")
	tools.life.items[0].durability = 18
	tools.field.chest[0] = Pack.make("pick")
	tools.field.chest[0].durability = 36
	tools.field.drops["0"] = {"item":Pack.make("sword")}
	tools.field.drops["0"].item.durability = 45
	tools.life.items[1] = Pack.make("pumpkin_armor")
	j.store.migrate_v5(tools)
	check(tools.life.items[0].durability==27 and tools.field.chest[0].durability==54 and tools.field.drops["0"].item.durability==68 and tools.life.items[1].durability==120,"only tools and blades gain 50 percent durability")
	var v6_tools := base.duplicate(true)
	v6_tools.life.items[0] = Pack.make("axe")
	v6_tools.life.items[0].durability = 54
	v6_tools.life.items[1] = Pack.make("pike")
	v6_tools.life.items[1].durability = 0
	v6_tools.field.chest[0] = Pack.make("sword")
	v6_tools.field.chest[0].durability = 68
	j.store.migrate_v6(v6_tools)
	check(v6_tools.life.items[0].durability==108 and v6_tools.life.items[1].durability==135 and v6_tools.field.chest[0].durability==135,"v6 migration doubles tools and initializes pike durability")
	var old := base.duplicate(true)
	old.erase("map_cover")
	old.field.erase("planted_once")
	old.field.erase("summoned_once")
	old.combat.wild.erase("regrowth")
	for actor in old.combat.actors.values():
		for key in ["hit_stop","push","charge"]:
			actor.erase(key)
	old.life.items.resize(15)
	old.field.chest.resize(8)
	old.life.items[14] = Pack.make("sword")
	old.life.items[14].durability = 0
	old.field.chest[7] = Pack.make("thorn")
	old.field.chest[7].durability = 0
	var file_path := "user://earlier_"+str(Time.get_ticks_usec())+".sav"
	var data := var_to_bytes({"sequence":1,"slot":1,"dawn":old,"resume":old})
	var file := FileAccess.open(file_path,FileAccess.WRITE)
	file.store_32(j.store.MAGIC)
	file.store_32(3)
	file.store_buffer(j.store.digest(data))
	file.store_buffer(data)
	file.close()
	var migrated: Dictionary = j.store.read(file_path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file_path))
	check(not migrated.is_empty(),"older journey can open")
	if not migrated.is_empty():
		j.restore(migrated.resume)
		check(f.bag.slots.size()==26 and f.chest.slots.size()==30 and f.bag.slots[14].durability==135 and f.chest.slots[7].durability==200,"storage migration preserves slots and blades")
	j.restore(base)
	f.bag.slots[0] = Pack.make("sword")
	for i in 12:
		f.bag.slots[8+i] = Pack.make(["chicken_meat","roast_chicken","boar_meat","roast_boar","balm","wood","stick","vine","reed","patch","thorn","ice_sabre"][i])
	for i in 30:
		f.chest.slots[i] = Pack.make(["stone","flint","berries","melon","pumpkin","cord"][i%6],i%9+1)
	p.position = Vector2(880,440)
	g.spawn("chest_kit",p.position,false)
	f._menu("Chest")
	await capture("FieldStorage")
	f._menu("")
	p.position = start
	f.bag.slots[0] = Pack.make("berries")
	s.hunger = 20
	f.eat()
	f.advance_use(0.2)
	check(f.use_left>0 and s.hunger==20,"eating delayed")
	await capture("FieldEating")
	quit(int(failed))
