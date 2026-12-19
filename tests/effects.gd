extends SceneTree

var failed := false
var capture := AudioEffectCapture.new()

func check(ok: bool, title: String) -> void:
	print("PASS " if ok else "FAIL ",title)
	failed = failed or not ok

func _initialize() -> void:
	run.call_deferred()

func audible() -> bool:
	var count := capture.get_frames_available()
	if count == 0:
		return false
	for sample in capture.get_buffer(count):
		if absf(sample.x) > 0.008:
			return true
	return false

func frame(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/"+label+".png")

func run() -> void:
	capture.buffer_length = 2.0
	AudioServer.add_bus_effect(0,capture)
	var world := preload("res://tests/fixture.gd").world(true)
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	var f := world.get_node("Foraging")
	f.summoned_once = true # Exercise all crafting sounds after the tutorial.
	f.chest.slots[7] = f.Pack.make("melon",3)
	f.discover()
	var fx := world.get_node("Effects")
	await physics_frame
	await physics_frame
	var tree := "cell_6_7"
	f.player.position = f.sites[tree].pos+Vector2(44,0)
	f.selected = 1
	f.gather(tree)
	check(fx.particles.is_empty() and not fx.voices.wood.playing,"wrong tool silent")
	for key in [tree,"cell_10_6","vine0","berries0"]:
		var site: Dictionary = f.sites[key]
		f.selected = 0 if key==tree else 1
		f.player.position = site.pos + Vector2(44,0)
		await physics_frame
		capture.clear_buffer()
		f.gather(key)
		check(fx.voices[site.id].playing and fx.particles.size()==12,site.id+" impact")
		f.gather(key)
		check(fx.particles.size()==12,"cooldown suppresses extra effects")
		await create_timer(0.065).timeout
		check(fx.shaking==key and fx.shift("other")==Vector2.ZERO,"shake confined to site")
		if site.has("radius"):
			check(world.obstacles[key].position==site.pos,"unchanged collider")
		if key==tree:
			await frame("chips")
		await create_timer(0.49).timeout
		check(audible(),site.id+" audio on master")
		check(fx.particles.is_empty() and fx.shaking=="","effect cleanup")
	var ids := {}
	for i in f.Crafting.RECIPES.size():
		ids[f.Crafting.RECIPES[i].id] = i
	world.get_node("Garden").spawn("lab_kit",Vector2(873,540),false)
	f.player.position = f.lab_position
	f._menu("Deconstructor")
	var ui := world.get_node("Overlay/Recipes")
	ui.choice = ids.melon
	await create_timer(0.12).timeout
	check(fx.particles.is_empty() and not fx.voices.boil.playing,"craft previews silent")
	capture.clear_buffer()
	ui.make()
	check(fx.particles.size()==15 and fx.voices.boil.playing,"deconstruction bubbles and sound")
	await create_timer(0.43).timeout
	await frame("bubbles")
	check(audible(),"boiling on master")
	await create_timer(1.05).timeout
	check(fx.particles.is_empty(),"bubbles cleared")
	world.get_node("Garden").spawn("bench_kit",Vector2(787,416),false)
	f.player.position = f.bench_position
	f.craft(ids.ration)
	check(not fx.voices.saw.playing,"missing ingredients silent")
	f.bag.insert(f.Pack.make("cord"))
	capture.clear_buffer()
	check(f.craft(ids.ration)=="" and fx.voices.saw.playing,"bench saw triggered")
	await create_timer(0.55).timeout
	check(audible(),"saw on master")
	await create_timer(0.65).timeout
	check(not fx.voices.saw.playing,"saw finishes")
	f._menu("")
	var garden := world.get_node("Garden")
	garden.set_physics_process(false)
	f.player.position = Vector2(800,480)
	for kind in ["bell","hazel","loom","burr","melon"]:
		var cue: String = {"bell":"thunder","hazel":"grass_spell","loom":"entangle","burr":"burr_snap","melon":"seed_pop"}[kind]
		var plant = garden.spawn(kind,Vector2(846,480),true)
		garden.hostile(plant,0.01)
		check(plant.warning>0 and fx.voices.bud_charge.playing,kind+" warns")
		await create_timer(0.31).timeout
		capture.clear_buffer()
		garden.hostile(plant,plant.windup())
		check(fx.voices[cue].playing and not fx.particles.is_empty(),cue+" releases with particles")
		await create_timer(0.25).timeout
		check(audible(),cue+" master audio")
		garden.remove(plant)
		await create_timer(0.28).timeout
		check(fx.particles.is_empty(),cue+" cleanup")
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	world.queue_free()
	await create_timer(0.2).timeout
	quit(1 if failed else 0)
