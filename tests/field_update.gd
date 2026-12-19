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
	if DisplayServer.get_name()=="headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world()
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var c := world.get_node("Combat")
	var g := world.get_node("Garden")
	var w := world.get_node("Wilderness")
	var p := world.get_node("Player")
	var j := world.get_node("Journal")
	var f := world.get_node("Foraging")
	var directions = world.get_node("Overlay/HUD").guide
	var s = c.survival
	var base: Dictionary = j.snapshot()
	var start: Vector2 = p.position
	for d in range(1,14):
		s.day = d
		s.night = true
		var night: float = s.duration()
		s.night = false
		check(is_equal_approx(night+s.duration(),600.0) and is_equal_approx(night,minf(300,180+12*(d-1))),"night length day "+str(d))
		check(w.rules.wave_count(d)==(2 if d<6 else 3),"wave count day "+str(d))
	s.day = 1
	directions.refresh(g)
	check(directions.goal.is_finite() and directions.message.contains("Gather"),"first material marked")
	s.night = true
	p.position += Vector2(200,0)
	directions.refresh(g)
	check(directions.goal==g.session.fire.position,"campfire marked at night")
	j.restore(base)
	var wild = g.plants.filter(func(plant): return plant.kind=="balm")[0]
	var old_pos: Vector2 = wild.position
	g.damage(wild,1000)
	check(w.regrowth.size()==1 and w.regrowth[0].day==4,"rare plant cooldown")
	var queued: Dictionary = j.snapshot()
	j.restore(queued)
	s.day = 3
	w.regrow()
	check(w.regrowth.size()==1,"no early rare respawn")
	s.day = 4
	w.regrow()
	check(w.regrowth.is_empty() and g.plants.back().kind=="balm" and g.plants.back().position.distance_to(old_pos)<220,"rare regrowth after load")
	j.restore(base)
	var violet = c._spawn("Violet",start+Vector2.RIGHT*60,"mottle")
	violet.advance(0.01,c)
	p.position = start+Vector2(60,55)
	violet.advance(0.1,c)
	check(violet.target==p.position and violet.in_slash(p.position) and not violet.in_slash(start),"violet tracks then thrusts in a line")
	j.restore(base)
	var blue = c._spawn("Blue",start+Vector2.RIGHT*98,"skipper")
	blue.advance(0.01,c)
	blue.advance(1.0,c)
	check(blue.charge.length()>0 and s.health==100,"blue commits to charge")
	for i in 20:
		if blue.charge.is_zero_approx():
			break
		blue.advance(1.0/60,c)
	check(s.health==90 and p.stun_time==0.2 and blue.charge.is_zero_approx(),"contact ends charge and stuns once")
	j.restore(base)
	var previous := base.duplicate(true)
	previous.life.elapsed = 480.0
	previous.field.sites.branch.wait = 900.0
	j.store.migrate_v4(previous)
	check(previous.life.elapsed==210.0 and previous.field.sites.branch.wait==450.0,"legacy daylight and regrowth progress")
	previous = base.duplicate(true)
	previous.life.night = true
	previous.life.elapsed = 120.0
	previous.combat.waves.launched = 1
	j.store.migrate_v4(previous)
	check(previous.life.elapsed==90.0 and previous.combat.waves.next==102.0,"legacy night progress and next wave")
	var old := base.duplicate(true)
	old.erase("map_cover")
	old.field.erase("planted_once")
	old.field.erase("summoned_once")
	old.combat.wild.erase("regrowth")
	for actor in old.combat.actors.values():
		for key in ["hit_stop","push","charge"]:
			actor.erase(key)
	old.life.items.resize(15)
	old.field.chest.resize(8)
	old.life.items[14] = Pack.make("sword")
	old.life.items[14].durability = 0
	old.field.chest[7] = Pack.make("thorn")
	old.field.chest[7].durability = 0
	var file_path := "user://earlier_"+str(Time.get_ticks_usec())+".sav"
	var data := var_to_bytes({"sequence":1,"slot":1,"dawn":old,"resume":old})
	var file := FileAccess.open(file_path,FileAccess.WRITE)
	file.store_32(j.store.MAGIC)
	file.store_32(3)
	file.store_buffer(j.store.digest(data))
	file.store_buffer(data)
	file.close()
	var migrated: Dictionary = j.store.read(file_path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file_path))
	check(not migrated.is_empty(),"older journey can open")
	if not migrated.is_empty():
		j.restore(migrated.resume)
		check(f.bag.slots.size()==20 and f.chest.slots.size()==30 and f.bag.slots[14].durability==45 and f.chest.slots[7].durability==45,"storage migration preserves slots and blades")
	j.restore(base)
	f.bag.slots[0] = Pack.make("sword")
	for i in 12:
		f.bag.slots[8+i] = Pack.make(["chicken_meat","roast_chicken","boar_meat","roast_boar","balm","wood","stick","vine","reed","patch","thorn","ice_sabre"][i])
	for i in 30:
		f.chest.slots[i] = Pack.make(["stone","flint","berries","melon","pumpkin","cord"][i%6],i%9+1)
	p.position = f.chest_position
	f._menu("Chest")
	await capture("FieldStorage")
	f._menu("")
	p.position = start
	f.bag.slots[0] = Pack.make("berries")
	s.hunger = 20
	f.eat()
	f.advance_use(0.2)
	check(f.use_left>0 and s.hunger==20,"eating delayed")
	await capture("FieldEating")
	quit(int(failed))
