extends SceneTree

var failed := false
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	failed = failed or not ok

func _initialize() -> void:
	run.call_deferred()

func photo(label: String) -> void:
	if DisplayServer.get_name()=="headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+label+".png")

func run() -> void:
	var world := preload("res://tests/fixture.gd").world(false)
	var f := world.get_node("Foraging")
	f.layout_seed = int(OS.get_environment("MAP_SEED")) if OS.has_environment("MAP_SEED") else 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var c := world.get_node("Combat")
	var p := world.get_node("Player")
	var garden := world.get_node("Garden")
	var wild := world.get_node("Wilderness")
	var waves := world.get_node("Waves")
	var session := world.get_node("Session")
	var state = session.state
	var rules = wild.rules
	check(c.enemies.size()==3 and wild.delay>0,"only guardians before grace ends")
	var outer := 0
	var closest := INF
	for plant in garden.plants:
		outer += int(wild.outside(plant.position))
		closest = minf(closest,plant.position.distance_to(session.fire.position))
	check(garden.plants.size()==42 and outer>=22 and closest>=rules.camp_radius,"sparse edge flora "+str(outer))
	check(wild.dens.size()==16,"twelve regional and four outer dens")
	for den in wild.dens:
		if den.get("outskirts",false):
			check(not wild.in_region(den.pos,0) and wild.Atlas.region(den.pos)==0 and den.pos.distance_to(session.fire.position)>=1050,"outer first biome den")
	for den in wild.dens:
		check(den.hp==wild.Den.maximum(den.species) and not den.awake,"full dormant den")
	for i in 50:
		wild.replenish()
	var families := [0,0]
	var safe := true
	for actor in c.enemies:
		if actor.origin=="wild":
			families[int(actor.den_id>=0)] += 1
			safe = safe and actor.position.distance_to(session.fire.position)>=rules.camp_radius and not world.get_node("Waters").touches_water(actor.position)
	check(safe and families[0]>0 and families[1]==0 and families[0]+families[1]==rules.starting_roamers,"roamers independent of den slots "+str(families))
	var previous := 0
	for day in range(1,6):
		var total := 0
		for wave in rules.wave_count(day):
			total += rules.strength(day,wave)
			if wave>0 and rules.strength(day,wave)<=rules.strength(day,wave-1):
				failed = true
		check(total>previous and rules.population(day,true)>rules.population(day,false),"night %d budget %d"%[day,total])
		previous = total
	var home: Vector2 = p.position
	p.position = wild.dens[0].pos+Vector2(90,60)
	p.get_node("Camera").force_update_scroll()
	await photo("Den")
	p.position = home
	p.get_node("Camera").force_update_scroll()
	state.night = true
	state.elapsed = 0
	waves.tick(0)
	check(waves.launched==0 and waves.sectors.size()==1 and waves.banner().contains("Wave 1"),"direction warning")
	await photo("Wave")
	state.elapsed = rules.warning_seconds
	waves.tick(0)
	check(waves.launched==1 and waves.active_count()==1,"first arrival")
	var save: Dictionary = c.snapshot()
	c.restore(save)
	check(c.snapshot()==save,"wave and den snapshot")
	var raider = c.enemies.back()
	var distance: float = raider.position.distance_to(p.position)
	check(distance>600 and raider.alerted,"offscreen and alerted")
	for i in 120:
		await physics_frame
	check(raider.position.distance_to(p.position)<distance-40,"sustained pursuit beyond forget distance")
	check(waves.pending.is_empty() and waves.active_count()==2,"staggered dispatch")
	state.elapsed = waves.next_time-rules.warning_seconds
	waves.tick(0)
	check(waves.sectors.size()>0 and waves.launched==1,"break before second wave")
	state.elapsed = waves.next_time
	waves.tick(0)
	check(waves.launched==2 and waves.pending.size()==2,"second wave escalates")
	state.night = false
	waves.tick(0)
	check(waves.active_count()==0 and waves.pending.is_empty(),"dawn cancels reinforcements")
	for actor in c.enemies.duplicate():
		if actor.origin=="retreat":
			actor.advance(12,c)
	check(c.enemies.size()==3+rules.starting_roamers and f.drops.is_empty(),"retreat grants no loot")
	for point in [Vector2(-2345,-827),Vector2(4195,-961),Vector2(4175,1728)]:
		p.position = point
		p.get_node("Camera").force_update_scroll()
		await physics_frame
		var entrance: Vector2 = waves.approach(0)

		check(entrance.is_finite() and not world.get_node("Waters").touches_water(entrance),"valid regional entrance "+str(point))
	world.queue_free()
	await create_timer(0.35).timeout
	quit(1 if failed else 0)
