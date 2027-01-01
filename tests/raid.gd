extends SceneTree

var failed := false
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	failed = failed or not ok

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world(false)
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var state = world.get_node("Session").state
	var c := world.get_node("Combat")
	var g := world.get_node("Garden")
	var waves := world.get_node("Waves")
	var hero := world.get_node("Player")
	var wild := world.get_node("Wilderness")
	wild.set_physics_process(false)
	state.night = true
	state.elapsed = 12
	var hit := false
	for i in 1050:
		await physics_frame
		if state.health<99:
			hit = true
			break
	check(hit,"raiders travel from entry and damage player")
	check(waves.launched==1 and waves.active_count()==2,"opening group complete")
	state.night = false
	for i in 570:
		await physics_frame
	check(c.enemies.size()==3,"all raiders retreat by timeout")
	hero.position = Vector2(800,480)
	hero.recoil = Vector2.ZERO
	var wall = g.spawn("pumpkin",Vector2(840,480),false)
	wall.hp = 10
	var attacker = c._spawn("SiegeTest",Vector2(924,480),"mottle")
	attacker.origin = "wave"
	for i in 225:
		await physics_frame
	check(is_instance_valid(wall) and wall.hp>=10,"heavy takes the open route around a lone defense")
	c.strike(attacker,999)
	c.set_physics_process(false)
	waves.set_physics_process(false)
	for day in [1,2,3,4,5,6,11]:
		state.day = day
		state.night = true
		var previous := 0
		var total := 0
		var mixed := false
		var safe := true
		var ranged := false
		waves.begin(day)
		for wave in waves.rules.wave_count(day):
			state.elapsed = waves.next_time-waves.rules.warning_seconds
			waves.tick(0)
			mixed = mixed or waves.sectors.size()>1
			state.elapsed = waves.next_time
			waves.tick(0)
			for i in 24:
				if waves.pending.is_empty():
					break
				waves.tick(2)
			var count := 0
			for actor in c.enemies:
				if actor.origin=="wave":
					count += waves.Hunter.COST.get(actor.species,1)
			safe = safe and count>previous and count==waves.rules.strength(day,wave)
			total += count
			previous = count
			for actor in c.enemies.duplicate():
				if actor.origin=="wave":
					safe = safe and actor.position.distance_to(hero.position)>540 and actor.alerted and not world.get_node("Waters").reserved(actor.position,20)
					ranged = ranged or actor.stats.reach>100
					c.enemies.erase(actor)
					actor.free()
		print("night ",day," total ",total," ranged ",ranged)
		check(safe and mixed,"night "+str(day)+" complete escalation and splits")
		state.night = false
		var drops: int = c.field.drops.size()
		waves.tick(0)
		if day<=5:
			check(c.field.drops.size()==drops+1,"dawn supplies day "+str(day))
		if day==5:
			check(not c.trials.drops.is_empty(),"week one reward")
	world.queue_free()
	await create_timer(0.3).timeout
	quit(1 if failed else 0)
