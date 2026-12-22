extends SceneTree

const Atlas = preload("res://scripts/atlas.gd")
var failed := false

func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	failed = failed or not ok

func _initialize() -> void:
	run.call_deferred()

func reachable(c: Node2D) -> Dictionary:
	c.dirty = true
	c.path(Vector2(800,480),Vector2(820,480))
	var seen := {}
	var queue := [Vector2i(40,24)]
	var n := 0
	while n<queue.size():
		var cell: Vector2i = queue[n]
		n += 1
		for step in [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]:
			var next: Vector2i = cell+step
			if not seen.has(next) and c.grid.is_in_boundsv(next) and not c.grid.is_point_solid(next):
				queue.append(next)
				seen[next] = true
	return seen

func close_to(seen: Dictionary,p: Vector2) -> bool:
	var cell := Vector2i((p/20).floor())
	for i in range(-2,3):
		for j in range(-2,3):
			if seen.has(cell+Vector2i(i,j)):
				return true
	return false

func photo(label: String) -> void:
	if DisplayServer.get_name()=="headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+label+".png")

func run() -> void:
	var world := preload("res://tests/fixture.gd").world(true)
	var f := world.get_node("Foraging")
	f.layout_seed = int(OS.get_environment("MAP_SEED")) if OS.has_environment("MAP_SEED") else 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var c := world.get_node("Combat")
	var g := world.get_node("Garden")
	var w := world.get_node("Waters")
	var p := world.get_node("Player")
	var guide := world.get_node("Overlay/Guide")
	c.set_physics_process(false)
	g.set_physics_process(false)
	guide.show_page(1)
	await photo("Crossings")
	guide.show_page(0)
	var ruin: Vector2 = f.ruin_position+Vector2(0,60)
	check(ruin.distance_to(p.position)>1400 and not c.path(p.position,ruin,false).is_empty(),"remote lab before bridges")
	for bend in [Atlas.TRAILS[0][2],Atlas.TRAILS[0][3]]:
		check(not c.path(p.position,bend,false).is_empty() and not c.path(bend,ruin,false).is_empty(),"lab approach "+str(bend))
	for i in 3:
		var center: Vector2 = Atlas.LAIRS[i]
		check(p.test_move(Transform2D(0,center),Vector2.RIGHT*380*Atlas.arena_scale(Atlas.BOSSES[i])),"solid arena ridge")
		for angle in world.highlands.GATES[i]:
			var gate := Vector2.RIGHT.rotated(angle)*380*Atlas.arena_scale(Atlas.BOSSES[i])
			check(not p.test_move(Transform2D(0,center),gate),"clear gate "+str(i)+" "+str(angle))
	var start: Vector2 = p.position
	for i in 3:
		var guardian := c.get_node(Atlas.BOSSES[i]) as CharacterBody2D
		var outward := Vector2.RIGHT.rotated(world.highlands.GATES[i][0])
		guardian.position = guardian.home+outward*245*Atlas.arena_scale(Atlas.BOSSES[i])
		guardian.alerted = true
		p.position = guardian.home+outward*370*Atlas.arena_scale(Atlas.BOSSES[i])
		guardian.advance(0.02,c)
		if i==1:
			check(not guardian.alerted and guardian.boss.room.state.flight>0 and guardian.boss.room.state.landing==guardian.home,"queen jumps home")
			guardian.boss.room.state.flight = 0.0
		else:
			check(not guardian.alerted and guardian.velocity.dot(outward)<0,"guardian returns to arena "+str(i))
		guardian.position = guardian.home
	p.position = start
	var starting_lights := 0
	var early := 0
	for plant in g.plants:
		var region := Atlas.region(plant.position)
		if plant.kind=="light_plant" and region==0 and plant.position.x>w.axis(0,plant.position.y):
			starting_lights += 1
		if plant.kind not in Atlas.COMMON and ((region==0 and plant.position.x>w.axis(0,plant.position.y)) or region<Atlas.REGIONS.find(Atlas.habitat(plant.kind))):
			early += 1
	check(starting_lights>=3,"starter light plants")
	check(early==0,"no premature special plants")
	var size := 0
	for stage in 4:
		var seen := reachable(c)
		print("stage ",stage," cells ",seen.size())
		check(seen.size()>size,"new reachable territory")
		size = seen.size()
		for i in range(stage,3):
			check(not close_to(seen,Atlas.VAULTS[i]),"locked treasure "+str(i))
			check(not close_to(seen,Atlas.LAIRS[i]),"locked boss "+str(i))
		if stage>0:
			var boss = c.get_node(Atlas.BOSSES[stage-1])
			check(close_to(seen,boss.position),"route to "+str(boss.name))
			var missing := 0
			for center in Atlas.GROVES:
				if Atlas.region(center)<stage and not close_to(seen,center):
					missing += 1
			check(missing==0,"groves reachable "+str(missing)+" missing")
			if stage==3:
				break
		var i := 2*stage
		var dir := [Vector2.LEFT,Vector2.UP,Vector2.RIGHT][stage] as Vector2
		var dock: Vector2 = w.bridges[i]
		check(close_to(seen,dock-dir*145),"reach dock")
		p.position = w.bridges[i+1]-dir*140
		check(not w.repair(i+1),"shortcut locked")
		p.position = dock-dir*140
		p.get_node("Camera").force_update_scroll()
		await photo(["Ford","Reed","Ash"][stage])
		check(p.test_move(p.transform,dir*300),"bank stops sweep")
		p.cooldown_left = 0
		for step in 20:
			p.advance(1.0/60,dir,dir,step==0)
			await physics_frame
		check((p.position-dock).dot(dir)<-30,"dash stops at bank")
		p.position = dock-dir*140
		check(not g.valid(dock.snapped(Vector2.ONE*40)),"no building on water")
		f.bag.insert(f.Pack.make("wood",4))
		f.bag.insert(f.Pack.make("cord",2))
		if stage>0:
			check(not w.repair(i),"requires boss")
			c.strike(c.get_node(Atlas.BOSSES[stage-1]),9999)
		check(w.repair(i) and f.bag.total("cord")==0,"repair once")
		await physics_frame
		check(not p.test_move(p.transform,dir*280),"clear bridge")
		var main_route := reachable(c)
		check(close_to(main_route,Atlas.VAULTS[stage]),"treasure accessible without shortcut")
		check(close_to(main_route,c.get_node(Atlas.BOSSES[stage]).position),"boss accessible without shortcut")
		check(close_to(main_route,w.bridges[i+1]+dir*140),"reachable far latch")
		if stage==0:
			await photo("Rebuilt")
		p.position = w.bridges[i+1]-dir*140
		check(not w.repair(i+1),"return latch on far bank")
		p.position = w.bridges[i+1]+dir*140
		check(w.repair(i+1),"shortcut unlocked")
	var wild := world.get_node("Wilderness")
	p.position = ruin
	wild.approach_lab()
	wild.approach_lab()
	var patrol := 0
	for enemy in c.enemies:
		if enemy.origin=="guard" and enemy.den_id==-1:
			patrol += 1
			check(not enemy.test_move(enemy.transform,Vector2.RIGHT),"guard on clear lab ground")
			check(enemy.species=="briar","lab guard type")
	check(patrol==2,"single lab patrol")
	for den in wild.dens:
		check(den.pos.distance_to(ruin)>=800,"den away from lab")
	for i in 3:
		p.position = Atlas.VAULTS[i]+Vector2.DOWN*42
		wild.approach_vaults()
		check(f.closest_building()=="Treasure","treasure prompt")
		wild.open_vault()
		check(not wild.looted[i],"locked while guarded")
		var guards := 0
		for enemy in c.enemies.duplicate():
			if enemy.origin=="guard" and enemy.den_id==i:
				guards += 1
				c.strike(enemy,999)
		check(guards==5+i,"guard count")
		var saved = f.bag.snapshot()
		for j in f.bag.slots.size():
			f.bag.slots[j] = f.Pack.make("pick")
		wild.open_vault()
		check(not wild.looted[i] and f.bag.total("ration")==0,"full pack protects loot")
		f.bag.slots = saved
		var prior: int = f.bag.total("ration")
		wild.open_vault()
		wild.open_vault()
		check(wild.looted[i] and f.bag.total("ration")==prior+3+i,"one reward per chest")
	c.restore(c.snapshot())
	check(wild.looted==[true,true,true] and wild.awakened==wild.looted,"vault state restored")
	await create_timer(1.2).timeout
	world.queue_free()
	await create_timer(0.25).timeout
	quit(1 if failed else 0)
