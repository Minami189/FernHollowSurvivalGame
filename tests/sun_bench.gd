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
	print("Render target ",root.get_texture().get_size())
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
