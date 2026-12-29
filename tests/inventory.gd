extends SceneTree

const Pack = preload("res://scripts/pack.gd")
var failed := false

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	failed = failed or not ok

func press(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)

func mouse(button: MouseButton, point := Vector2.ZERO, shift := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = point
	event.pressed = true
	event.shift_pressed = shift
	root.push_input(event,true)

func drag(ui: Control,from: int,to: int,from_chest := false,to_chest := false) -> void:
	var point: Vector2 = ui.box(to,to_chest).get_center() if to>=0 else Vector2(460,200)
	mouse(MOUSE_BUTTON_LEFT,ui.box(from,from_chest).get_center())
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	var release := InputEventMouseButton.new()
	release.position = point
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	root.push_input(release,true)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var pack := Pack.new()
	check(pack.slots.size()==26 and pack.insert(Pack.make("wood",832)), "26 capped stacks")
	var before := pack.snapshot()
	check(not pack.insert(Pack.make("wood")) and pack.snapshot()==before,"capacity rollback")
	pack.take(0,5)
	check(not pack.insert(Pack.make("wood",6)) and pack.total("wood")==827,"partial stack overflow rejected")
	pack = Pack.new()
	pack.insert(Pack.make("vine",9))
	check(pack.move(0,pack,8,true) and pack.slots[8].count==5 and pack.slots[0].count==4,"odd split")
	check(pack.move(8,pack,0) and pack.slots[8].is_empty() and pack.total("vine")==9,"merge")
	pack.insert(Pack.make("pick"))
	check(pack.move(1,pack,0) and pack.slots[0].id=="pick" and pack.slots[1].id=="vine","swap")
	var world := preload("res://tests/fixture.gd").world(true)
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var f := world.get_node("Foraging")
	var ui := world.get_node("Overlay/PackUI")
	pack = f.bag
	var initial := pack.snapshot()
	drag(ui,0,7)
	check(pack.slots[0].is_empty() and pack.slots[7].get("id")=="axe" and f.selected==7,"drag to empty hotbar slot")
	drag(ui,7,1)
	check(pack.slots[1].get("id")=="axe" and pack.slots[7].get("id")=="pick","drag swaps tools")
	drag(ui,1,-1)
	check(pack.slots[1].is_empty() and f.drops.size()==1,"drop outside bar")
	pack.slots[1] = f.drops.values()[0].item
	f.drops.clear()
	drag(ui,1,7)
	drag(ui,7,0)
	pack.move(2,pack,6,true)
	drag(ui,6,2)
	check(pack.snapshot()==initial,"drag merges stacks without loss")
	press(KEY_E)
	drag(ui,0,7)
	check(pack.slots[7].get("id")=="axe" and ui.source==null,"drag with pack open")
	drag(ui,7,0)
	press(KEY_ESCAPE)
	press(KEY_8)
	check(f.selected==7,"number selection")
	mouse(MOUSE_BUTTON_WHEEL_DOWN)
	check(f.selected==0,"wheel wraps")
	var tree := "cell_6_7"
	var trunk: Vector2 = f.sites[tree].pos
	f.player.position = trunk + Vector2(48,0)
	check(f.player.test_move(f.player.transform,Vector2(-48,0)),"tree initially blocks player")
	press(KEY_2)
	mouse(MOUSE_BUTTON_LEFT,f.get_canvas_transform()*trunk)
	check(f.sites[tree].hits==0 and pack.slots[1].durability==108,"wrong tool rejected")
	press(KEY_1)
	for i in 3:
		f.cooldown = 0
		mouse(MOUSE_BUTTON_LEFT,f.get_canvas_transform()*trunk)
	check(f.sites[tree].wait == 1800.0,"tree three-day timer")
	check(f.drops.size()==1 and pack.total("wood")==6,"wood waits on ground")
	check(not f.player.test_move(f.player.transform,Vector2(-48,0)),"harvest clears tree collision")
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/harvest.png")
	mouse(MOUSE_BUTTON_LEFT,f.get_canvas_transform()*Vector2(f.drops.values()[0].pos))
	check(pack.total("wood")==10 and pack.slots[0].durability==105,"wood output and per-hit wear")
	f.tick(f.sites[tree].wait-1.0)
	check(f.sites[tree].wait==1,"depleted node unavailable")
	f.player.position = trunk
	f.tick(1)
	check(not f.scatter.protected(f,f.sites[tree].pos) and f.sites[tree].pos!=trunk,"regrowth avoids player chunks")
	f.player.position = trunk + Vector2(48,0)
	f.tick(1)
	check(f.sites[tree].wait==0 and not f.get_parent().obstacles[tree].disabled and f.get_parent().obstacles[tree].position==f.sites[tree].pos,"regeneration restores collision")
	press(KEY_Q)
	check(pack.total("axe")==0 and f.drops.size()==1,"drop")
	mouse(MOUSE_BUTTON_LEFT,f.get_canvas_transform()*Vector2(f.drops.values()[0].pos))
	check(pack.slots[0].durability==105 and f.drops.is_empty(),"pickup preserves wear")
	f.player.position = Vector2(880,440)
	f.get_node("../Garden").spawn("chest_kit",f.player.position,false)
	press(KEY_F)
	check(f.storing and f.opened and not paused,"chest opens without pause")
	check(f.chest.slots.size()==30,"thirty chest slots")
	drag(ui,0,29,false,true)
	drag(ui,29,19,true)
	check(pack.slots[19].get("id")=="axe","last chest and pack slots reachable")
	drag(ui,19,0)
	drag(ui,0,0,false,true)
	check(f.chest.total("axe")==1 and pack.total("axe")==0,"drag bar to chest")
	drag(ui,0,8,true)
	check(pack.slots[8].get("id")=="axe" and f.chest.total("axe")==0,"drag chest to backpack")
	drag(ui,8,0)
	drag(ui,0,8)
	check(pack.slots[8].get("id")=="axe","drag bar to backpack")
	ui.click(pack,1,false,false)
	drag(ui,8,0)
	check(pack.slots[0].get("id")=="axe" and pack.slots[1].get("id")=="pick" and ui.source==null,"drag overrides previous selection")
	drag(ui,1,1,false,true)
	drag(ui,1,0,true)
	check(pack.slots[0].get("id")=="pick" and f.chest.total("axe")==1,"swap chest and hotbar")
	drag(ui,0,1,false,true)
	drag(ui,1,1,true)
	var a: Vector2 = ui.box(0,false).get_center()
	var b: Vector2 = ui.box(0,true).get_center()
	mouse(MOUSE_BUTTON_LEFT,a,true)
	check(f.chest.total("axe")==1 and pack.total("axe")==0,"shift to chest")
	var saved: Dictionary = f.snapshot()
	f.chest.slots[0].durability = 0
	f.restore(saved)
	check(f.chest.slots[0].durability==105,"chest snapshot detached")
	for i in 50:
		mouse(MOUSE_BUTTON_LEFT,b,true)
		mouse(MOUSE_BUTTON_LEFT,a,true)
	check(f.chest.total("axe")==1 and pack.total("axe")==0 and f.chest.slots[0].durability==105,"100 transfers conserve tool")
	mouse(MOUSE_BUTTON_RIGHT,ui.box(2,false).get_center())
	mouse(MOUSE_BUTTON_LEFT,ui.box(8,false).get_center())
	check(pack.slots[8].count==5 and pack.total("wood")==10,"click split to backpack")
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/chest.png")
	mouse(MOUSE_BUTTON_LEFT,b,true)
	press(KEY_ESCAPE)
	f.session.state.hunger = 90
	press(KEY_4)
	press(KEY_X)
	f.advance_use(1.0)
	check(f.session.state.hunger==100 and pack.total("berries")==1,"food caps and consumes one")
	press(KEY_X)
	check(pack.total("berries")==1,"no waste at full hunger")
	# World clicks use the selected food. Switch to a tool for gathering.
	press(KEY_1)
	for key in ["flint0","flint1","stick0"]:
		f.player.position = f.sites[key].pos
		f.cooldown = 0
		mouse(MOUSE_BUTTON_LEFT,f.get_canvas_transform()*f.player.position)
	check(pack.total("flint")==2 and pack.total("stick")==1,"loose flint and stick")
	for id in ["stone","vine","berries"]:
		var key: String = "cell_10_6" if id=="stone" else id+"0"
		f.player.position = f.sites[key].pos + Vector2(42,0)
		f.selected = 1
		var old := pack.total(id)
		for i in Pack.CATALOG[id].strikes:
			f.cooldown = 0
			mouse(MOUSE_BUTTON_LEFT,f.get_canvas_transform()*Vector2(f.sites[key].pos))
		if id=="vine":
			check(pack.total(id)==old+1 and f.drops.is_empty() and f.sites[key].wait==600.0,"grass grants one fiber directly")
			continue
		check(pack.total(id)==old and f.drops.size()==1,id+" spawned on ground")
		if id in ["vine","berries"]:
			check(f.sites[key].wait == 600.0,id+" one-day timer")
		if id == "stone":
			check(world.obstacles[key].disabled and pack.slots[1].durability==105,"boulder clears and pick wears")
			var mined: Dictionary = f.snapshot()
			check(f.sites[key].wait == 1800.0,"boulder three-day timer")
			f.tick(1799)
			check(world.obstacles[key].disabled,"boulder absent before three days")
			f.tick(1)
			check(not world.obstacles[key].disabled,"boulder returns")
			f.restore(mined)
			check(world.obstacles[key].disabled,"restore syncs collision")
		mouse(MOUSE_BUTTON_LEFT,f.get_canvas_transform()*Vector2(f.drops.values()[0].pos))
		check(pack.total(id)==old+Pack.CATALOG[id].yield_count,id+" yield")
	pack.insert(Pack.make("cord"))
	check(pack.repair(0) and pack.slots[0].durability==108 and pack.total("stick")==0 and pack.total("flint")==1,"repair cost")
	f.selected = 2
	f.drop(false)
	f.tick(180)
	check(f.drops.is_empty(),"despawn")
	for key in ["branch","pebble"]:
		f.player.position = f.sites[key].pos
		f.cooldown = 0
		var id: String = f.sites[key].id
		var old := pack.total(id)
		mouse(MOUSE_BUTTON_LEFT,f.get_canvas_transform()*Vector2(f.sites[key].pos))
		check(pack.total(id)==old+1,"gather without tools " + key)
	f.player.position = Vector2(1045,440)
	f.opened = true
	f.session.state.night = true
	await physics_frame
	await physics_frame
	await physics_frame
	check(not f.opened and f.session.state.exposure>0,"danger closes inventory")
	# The final harvest checks run several sounds in the same physics tick.
	await create_timer(0.75).timeout
	world.queue_free()
	await create_timer(0.2).timeout
	quit(1 if failed else 0)
