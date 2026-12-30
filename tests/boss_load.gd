extends SceneTree

# Run headless with --fixed-fps 60 and optionally -- queen or -- maw.
# Measure combat CPU time only, excluding world setup and rendering.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var species := "stag" if args.is_empty() else args[0]
	var world := preload("res://tests/fixture.gd").world()
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var combat := world.get_node("Combat")
	var wild := world.get_node("Wilderness")
	var life = combat.survival
	var boss := combat.get_node(species)
	combat.player.position = boss.position+Vector2(0,100)
	combat.set_physics_process(false)
	combat.update_grid()
	for day in [1,12]:
		for d in range(2,day+1):
			life.day = d
			wild.spawn_pioneers()
			life.night = true
			wild.Den.tick(wild)
		for night in [false,true]:
			life.night = night
			life.elapsed = 0
			var times := PackedInt64Array()
			var total := 0
			var searches := 0
			var last_task := -1
			for i in 240:
				life.health = 100
				await physics_frame
				var start := Time.get_ticks_usec()
				combat._physics_process(1.0/60)
				var us := Time.get_ticks_usec()-start
				total += us
				times.append(us)
				if combat.hunt_task!=-1 and combat.hunt_task!=last_task:
					searches += 1
					last_task = combat.hunt_task
			times.sort()
			assert(boss.boss.room.state.get("awake",false))
			print(species," day ",day," night ",night," actors ",combat.enemies.size()," hunts ",searches,
				" combat us avg ",total/240," p99 ",times[237]," peak ",times[-1])
			if day==12 and night and species!="queen":
				assert(searches>0)
				assert(combat.enemies.any(func(actor): return actor.giant and actor.hunt_revision>=0 and not actor.route.is_empty()))
	print("PASS boss hunt budget")
	quit()
