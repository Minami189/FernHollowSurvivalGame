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
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var folder := "user://test-%d"%Time.get_ticks_usec()
	var world := preload("res://tests/fixture.gd").world(true)
	root.add_child(world)
	await physics_frame
	await physics_frame
	var j := world.get_node("Journal")
	j.store.folder = folder
	j.slot = 1
	var g := world.get_node("Garden")
	var f := world.get_node("Foraging")
	var s = world.get_node("Session").state
	var c := world.get_node("Combat")
	var p := world.get_node("Player")
	g.add_pet("pumpkin",Vector2(830,490))
	g.order = 1
	g.spawn("post",Vector2(720,440),false).fuel = 47
	f.chest.insert(Pack.make("stone",3))
	f.sites.branch.wait = 44.0
	s.night = true
	s.elapsed = s.tuning.phase_seconds-0.001
	await physics_frame
	check(j.dawn.life.day==2 and j.store.files(1).size()==1,"automatic dawn commit")
	var morning: Dictionary = j.dawn.duplicate(true)
	s.bag.slots[0].durability -= 1
	s.bag.slots[4].ammo -= 1
	s.fuel = 0
	s.elapsed = 17.125
	s.night = true
	g.remove(g.plants.back())
	g.allies[0].hp = 22
	f.collect(Pack.make("lab_core"))
	f.core_taken = true
	f.spawn_drop(Pack.make("stone"),p.position)
	f.sites.branch.wait = 4.0
	p.stun_time = 0.25
	p.dash_left = 0.08
	world.get_node("Waves").tick(0)
	c.enemies[0].boss.launch("bubble",c.enemies[0].position)
	c.enemies[0].boss.volleys[0].hit.append(g.allies[0].name)
	c.enemies[1].boss.cooldowns.ravage = 3.0
	c.enemies[1].boss.add_cast("screech",p.position,Vector2.RIGHT)
	c.spores.append({"point":p.position,"direction":p.aim,"left":91.0,"item":Pack.CATALOG.caster})
	world.get_node("Waters").opened[0] = true
	world.get_node("Waters").trophies[0] = true
	world.get_node("Wilderness").looted[0] = true
	var midnight: Dictionary = j.snapshot()
	check(j.persist(midnight),"write night")
	check(j.store.commit(2,j.dawn,midnight),"independent slot")
	press(KEY_F5)
	if DisplayServer.get_name()=="headless":
		await process_frame
	else:
		await capture("Slots")
	check(paused and j.panel.visible,"F5 pauses")
	press(KEY_3)
	check(j.slot==3 and j.store.load_slot(3).get("resume")==midnight,"copy to empty slot")
	press(KEY_F5)
	await process_frame
	press(KEY_S)
	check(not paused and j.store.files(3).size()==2,"manual save")
	world.free()
	world = preload("res://scenes/main.tscn").instantiate()
	j = world.get_node("Journal")
	j.store.folder = folder
	root.add_child(world)
	await process_frame
	check(paused and j.startup,"startup offers existing slots")
	press(KEY_1)
	check(not paused and not j.startup,"resume skips awakening")
	for i in 3:
		check(j.resume(1) and j.snapshot()==midnight,"fresh and repeated restore %d"%i)
	g = world.get_node("Garden")
	g.hit_allies(g.allies[0].position,10,999,world.get_node("Player"))
	world.get_node("Session").state.health = 0
	await physics_frame
	await physics_frame
	check(j.dead and paused and j.store.load_slot(1).get("resume")==morning,"death invalidates failed day")
	press(KEY_R)
	check(not paused and j.snapshot()==morning,"R restores entire dawn including party and inventory")
	check(j.store.load_slot(2).get("resume")==midnight,"other slot unchanged")
	world.get_node("Session").state.fuel = 0
	press(KEY_F5)
	await process_frame
	press(KEY_R)
	press(KEY_R)
	check(not paused and j.snapshot()==morning,"confirmed voluntary restart")
	var names: Array = j.store.files(1)
	if names.size()==2:
		var bad := FileAccess.open(folder.path_join(names[0]),FileAccess.WRITE)
		bad.store_string("interrupted")
		bad.close()
		check(j.resume(1) and j.snapshot()==morning,"corrupt latest falls back")
		bad = FileAccess.open(folder.path_join("1.tmp"),FileAccess.WRITE)
		bad.store_string("incomplete")
		bad.close()
		check(j.persist(morning) and j.store.files(1).size()==2,"incomplete temp ignored and recovery retained")
		bad = FileAccess.open(folder.path_join(j.store.files(1)[0]),FileAccess.READ_WRITE)
		bad.seek(4)
		bad.store_32(99)
		bad.close()
		check(not j.resume(1) and not j.persist(morning),"future schema protected")
	else:
		check(false,"two generations retained")
	var invalid := midnight.duplicate(true)
	invalid.life.items[0].id = "missing_definition"
	check(not j.check.valid(invalid),"unknown items rejected")
	world.free()
	for name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)
	quit(int(failed))
