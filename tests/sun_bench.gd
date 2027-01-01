extends SceneTree

# Run with a visible renderer and --disable-vsync. This measures end-to-end
# frame intervals including physics and drawing, excluding startup and warmup.
const SAMPLES := 600

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if DisplayServer.get_name()=="headless":
		printerr("A rendering window is required.")
		quit(1)
		return
	var world := preload("res://tests/fixture.gd").world()
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	var combat := world.get_node("Combat")
	var hero := world.get_node("Player")
	var base: Vector2 = hero.position
	var stress := "--combat-fx" in OS.get_cmdline_user_args()
	var fx = world.get_node("Effects").impacts
	if stress:
		# Drive the rendering paths without adding targets or changing the AI.
		print("Stress: flame jet, charge, spread and repeated impacts")
		combat.draw.connect(func() -> void:
			combat.draw_charge(combat,hero.position,Vector2.LEFT,0.65)
			for j in 9:
				var ray := Vector2.RIGHT.rotated((j-4)*0.16)
				combat.draw_shot(combat,hero.position+ray*112,ray,"thornburst")
		)
	await RenderingServer.frame_post_draw
	print("Frame pixels ",root.get_texture().get_image().get_size())
	for boss in [false,true]:
		if boss:
			base = combat.get_node("stag").position+Vector2(0,112)
			combat.survival.day = 12
			combat.survival.elapsed = 84
		var times := PackedInt64Array()
		var last := Time.get_ticks_usec()
		var late := 0
		var total := 0.0
		for i in SAMPLES+60:
			combat.survival.health = 100
			hero.position = base+Vector2(1,0.58)*sin(i*0.011)*(62 if boss else 210)
			if stress:
				combat.flame_left = 0.51
				if i%5==0:
					var ray := Vector2.RIGHT.rotated(i*1.48)
					fx.burst(hero.position+ray*90,ray,0 if i%30==0 else 24)
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			if i>=60:
				times.append(now-last)
				total += now-last
				if now-last>16667:
					late += 1
			last = now
		times.sort()
		print("boss ",boss," fps ",roundi(1000000*SAMPLES/total),
			" p95 us ",times[569]," p99 us ",times[593]," late ",late," max us ",times[-1])
	quit()
