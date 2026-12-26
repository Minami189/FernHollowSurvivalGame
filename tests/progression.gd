extends SceneTree

const Atlas = preload("res://scripts/atlas.gd")
var failed := false

func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	failed = failed or not ok

func _initialize() -> void:
	run.call_deferred()

func reachable(c: Node2D,block_fords := false) -> Dictionary:
	c.dirty = true
	c.path(Vector2(800,480),Vector2(820,480))
	if block_fords:
		var water := c.get_node("../Waters")
		for j in water.slots.size():
			if water.slots[j]>=0:
				var box: Rect2 = water.banks[j].grow(16)
				var origin := Vector2i((box.position/20).floor())
				c.grid.fill_solid_region(Rect2i(origin,Vector2i((box.end/20).ceil())-origin),true)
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
	check(ruin.distance_to(p.position)>1400 and not c.path(p.position,ruin,false).is_empty(),"remote lab from camp")
	for bend in [Atlas.TRAILS[0][2],Atlas.TRAILS[0][3]]:
		check(not c.path(p.position,bend,false).is_empty() and not c.path(bend,ruin,false).is_empty(),"lab approach "+str(bend))
	for i in 3:
		var center := Atlas.home(i)
		if i==0:
			check(not p.test_move(Transform2D(0,center),Vector2.RIGHT*500),"dormant water flowers allow passage")
			continue
		if i==1:
			check(not p.test_move(Transform2D(0,center),Vector2.DOWN*1080),"open ice corridor")
			check(p.test_move(Transform2D(0,center),Vector2.RIGHT*600),"solid cave wall")
			continue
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
	var seen := reachable(c)
	check(seen.size()>350000,"expanded world reachable "+str(seen.size()))
	for center in Atlas.GROVES+Atlas.VAULTS+Atlas.LAIRS:
		check(close_to(seen,center),"ungated route "+str(center))
	for i in w.fords.size():
		var dock: Vector2 = w.fords[i]
		check(close_to(seen,dock),"reach ford "+str(i))
		p.position = dock-Vector2(197,0)
		check(not p.test_move(p.transform,Vector2(394,0)),"walk through ford "+str(i))
		check(not c.path(p.position,dock+Vector2(197,0),false).is_empty(),"AI crosses ford "+str(i))
		check(not g.valid(dock.snapped(Vector2.ONE*40)),"no building on ford")
		check(Atlas.wading(dock),"wading "+str(i))
		await photo("Ford"+str(i))
	p.position = Vector2(1270,-1360)
	check(p.test_move(p.transform,Vector2(350,0)),"deep bank stops sweep")
	for step in 20:
		p.advance(1.0/60,Vector2.RIGHT,Vector2.RIGHT,step==0)
		await physics_frame
	check(p.position.x<1440,"deep water blocks dash")
	var dry := reachable(c,true)
	for center in Atlas.GROVES+Atlas.VAULTS+Atlas.LAIRS:
		check(close_to(dry,center),"route without fords "+str(center))
	c.dirty = true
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
