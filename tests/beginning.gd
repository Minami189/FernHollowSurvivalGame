extends SceneTree

var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	failed = failed or not ok

func capture(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+label+".png")

func collect(f: Node2D,key: String) -> void:
	f.player.position = f.sites[key].pos+Vector2(35,0)
	f.cooldown = 0
	f.clicked_resource(f.sites[key].pos)

func press(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)

func run() -> void:
	var world := preload("res://scenes/main.tscn").instantiate()
	var f := world.get_node("Foraging")
	f.layout_seed = 407
	var folder := "user://intro-test-%d"%Time.get_ticks_usec()
	world.get_node("Journal").store.folder = folder
	root.add_child(world)
	var p := world.get_node("Player")
	var hud := world.get_node("Overlay/HUD")
	var fx := world.get_node("Effects")
	var state = world.get_node("Session").state
	check(world.get_node("Journal").store.files(1).size()==1,"first dawn written")
	check(paused and not world.has_node("Ambience"),"quiet intro")
	await create_timer(1.27).timeout
	await capture("Slumber")
	check(state.elapsed==0 and p.position==Vector2(800,480),"time and movement locked")
	await create_timer(2.2).timeout
	check(not paused and f.bag.slots.all(func(s: Dictionary) -> bool: return s.is_empty()),"empty pack after waking")
	var bad := false
	for site in f.sites.values():
		if site.id in ["flint","stick"] and not site.get("loose",false):
			bad = true
	check(not bad,"no mineable flint")
	var dens := 0
	for den in world.get_node("Wilderness").dens:
		if not den.get("outskirts",false) and den.pos.x>world.get_node("Waters").axis(0,den.pos.y) and world.get_node("Waters").Atlas.region(den.pos)==0:
			dens += 1
	check(dens<=1,"at most one starter den")
	var ui := world.get_node("Overlay/Recipes")
	var bench_id: int = f.Crafting.RECIPES.find_custom(func(r: Resource) -> bool: return r.id=="bench_kit")
	var kit_id: int = f.Crafting.RECIPES.find_custom(func(r: Resource) -> bool: return r.id=="lab_kit")
	check(not f.bench_position.is_finite() and not f.stations().has("Workbench"),"camp starts without bench")
	check(not f.lab_position.is_finite(),"no starting deconstructor")
	press(KEY_C)
	press(KEY_ENTER)
	check(ui.rows.is_empty() and f.crafting_open,"empty hand crafting")
	f.get_node("../Garden").spawn("chest_kit",Vector2(880,440),false)
	f.chest.insert(f.Pack.make("vine"))
	f.discover()
	check(ui.rows==[0] and not f.craft(0,false).is_empty(),"one fiber in storage shows short cord")
	p.position = Vector2(500,480)
	f.discover()
	check(ui.rows==[0],"outside chest range remembers cord")
	f.chest.spend("vine",1)
	press(KEY_ESCAPE)
	hud.finds.clear()
	collect(f,"stick0")
	check(f.bag.total("stick")==1 and fx.voices.discover.playing and hud.finds[0].recipes.is_empty(),"discovery chime and recipe")
	await create_timer(0.16).timeout
	await capture("Discovery")
	collect(f,"stick1")
	check(fx.voices.pickup.playing and not hud.finds.back().fresh,"repeat pickup")
	collect(f,"stick2")
	collect(f,"stick3")
	for i in 4:
		collect(f,"flint"+str(i))
	for i in 9:
		collect(f,"vine"+str(i))
	check(f.bag.total("vine")==9,"hand gather one fiber per clump")
	press(KEY_C)
	check(ui.guided==0 and ui.choice==0,"cord comes before workbench")
	press(KEY_ENTER)
	check(f.bag.total("cord")==1 and f.bag.total("vine")==6,"braid three fibers")
	check(f.crafting.unlocked(f.Crafting.RECIPES[1]),"cord unlocks axe")
	check(ui.rows.has(bench_id) and not ui.rows.has(1),"hand crafting exception")
	check(ui.choice==bench_id and ui.guided==bench_id,"guide selects workbench")
	var stock: Array = f.bag.snapshot()
	ui.choice = 0
	press(KEY_ENTER)
	check(f.bag.snapshot()==stock and f.craft(0)!="","guide blocks cord without spending fiber")
	ui.choice = bench_id
	press(KEY_ENTER)
	press(KEY_ESCAPE)
	p.position = Vector2(800,480)
	var garden := world.get_node("Garden")
	for i in f.bag.slots.size():
		if f.bag.slots[i].get("id")=="bench_kit":
			f.selected = i
	garden.equip()
	check(garden.place(Vector2(800,400)),"hand craft and place bench")
	p.position = f.bench_position+Vector2(0,42)
	press(KEY_F)
	check(ui.rows.has(1) and ui.rows.has(2),"F shows both tools")
	await capture("Workbench")
	press(KEY_ESCAPE)
	var sword_id: int = f.Crafting.RECIPES.find_custom(func(r: Resource) -> bool: return r.id=="sword")
	check(f.craft(0)=="" and f.craft(1)=="" and f.craft(2)!="" and f.craft(0)=="" and f.craft(sword_id)=="","guide advances from axe to sword and blocks pick")
	hud.finds.clear()
	p.position = Vector2(800,480)
	for i in f.bag.slots.size():
		if f.bag.slots[i].get("id")=="axe":
			f.selected = i
	await physics_frame
	await capture("Equipped")
	p.position = f.ruin_position+Vector2(0,55)
	p.get_node("Camera").force_update_scroll()
	await capture("Ruin")
	press(KEY_F)
	press(KEY_F)
	check(f.bag.total("lab_core")==1 and f.core_taken,"unique core")
	f.collect(f.Pack.make("stone"))
	f.collect(f.Pack.make("stick"))
	f.collect(f.Pack.make("flint"))
	p.position = f.bench_position+Vector2(0,24)
	press(KEY_F)
	check(ui.rows.has(kit_id) and f.craft(kit_id,false)!="","partial kit visible")
	ui.choice = kit_id
	await capture("Kit")
	f.collect(f.Pack.make("stone",3))
	f.collect(f.Pack.make("stick"))
	f.collect(f.Pack.make("flint"))
	press(KEY_ENTER)
	check(f.bag.total("lab_kit")==1 and ui.rows.has(kit_id) and f.craft(kit_id,false)!="","known recipe remains after crafting")
	press(KEY_ESCAPE)
	for i in f.bag.slots.size():
		if f.bag.slots[i].get("id")=="lab_kit":
			f.selected = i
	garden.equip()
	check(garden.place(Vector2(880,560)),"place lab")
	p.position = Vector2(880,590)
	press(KEY_F)
	check(f.active_station=="Deconstructor" and ui.rows.is_empty(),"placed lab usable")
	f.collect(f.Pack.make("melon"))
	press(KEY_ENTER)
	check(f.bag.total("melon")==1,"guide protects unrelated plants")
	f.collect(f.Pack.make("light_plant"))
	press(KEY_ENTER)
	check(f.bag.total("glow")==3,"new lab processes guided plant")
	press(KEY_ESCAPE)
	garden.manage(garden.plants.back(),KEY_DELETE)
	f.tick(f.lifetime+1)
	check(not f.lab_position.is_finite() and f.pickup(f.nearby(f.drops)) and f.bag.total("lab_core")==1,"core survives salvage and drop expiry")
	p.position = f.ruin_position+Vector2(0,55)
	press(KEY_F)
	check(f.bag.total("lab_core")==1,"salvage does not reset ruin")
	p.position = Vector2(800,480)
	for i in f.bag.slots.size():
		if f.bag.slots[i].get("id")=="axe":
			f.selected = i
	garden.equip()
	var actor = world.get_node("Combat")._spawn("FirstTarget",Vector2(845,480))
	p.aim = Vector2.RIGHT
	world.get_node("Combat").attack()
	check(actor.life.current==46,"first axe damages enemies")
	world.get_node("Combat").set_physics_process(false)
	for point in [Vector2(-1450,-520),Vector2(-2100,-960),Vector2(-1240,980)]:
		p.position = point
		p.get_node("Camera").force_update_scroll()
		await capture("Swamp"+str(-point.x as int))
	await create_timer(0.5).timeout
	world.queue_free()
	await create_timer(0.25).timeout
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	quit(1 if failed else 0)
