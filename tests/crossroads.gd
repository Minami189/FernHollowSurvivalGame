extends SceneTree

const Pack = preload("res://scripts/pack.gd")
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world()
	root.add_child(world)
	await physics_frame
	await physics_frame
	var field = world.get_node("Foraging")
	var garden = world.get_node("Garden")
	var journal = world.get_node("Journal")
	var bag = field.bag
	var water = world.get_node("Waters")
	assert(water.fords.size()==2 and water.opened.size()==3)
	for i in water.fords.size():
		assert(water.slots.has(i))
		assert(Pack.Atlas.wading(water.fords[i]))
	for p in world.highlands.rocks:
		assert(not water.touches_water(p,34),"Boulder covers water at "+str(p))
	print("PASS two fords and dry boulder walls")
	var legacy: Dictionary = journal.snapshot()
	legacy.map_cover.resize(130000)
	legacy.field.bridges = [true,true,true,false,false,false]
	legacy.hero.position = Vector2(3960,-1170)
	var bytes := var_to_bytes({"slot":1,"sequence":1,"dawn":legacy,"resume":legacy})
	var file := FileAccess.open("user://bridge_test.tmp",FileAccess.WRITE)
	file.store_32(journal.store.MAGIC)
	file.store_32(11)
	file.store_buffer(journal.store.digest(bytes))
	file.store_buffer(bytes)
	file.close()
	var converted: Dictionary = journal.store.read("user://bridge_test.tmp")
	assert(converted.resume.field.bridges==[true,true,false] and converted.dawn.field.bridges==[true,true,false])
	assert(not water.touches_water(converted.resume.hero.position,10))
	print("PASS legacy repairs and safe bank at removed crossing")
	var previous: Dictionary = journal.snapshot()
	previous.hero.position = Vector2(-2980,880)
	previous.combat.actors.stag.home = Vector2(550,-2570)
	previous.combat.actors.stag.position = previous.combat.actors.stag.home
	previous.combat.actors.stag.hp = 100
	previous.field.sites.erase("branch")
	previous.field.garden.resize(48)
	bytes = var_to_bytes({"slot":1,"sequence":1,"dawn":previous,"resume":previous})
	file = FileAccess.open("user://bridge_test.tmp",FileAccess.WRITE)
	file.store_32(journal.store.MAGIC)
	file.store_32(15)
	file.store_buffer(journal.store.digest(bytes))
	file.store_buffer(bytes)
	file.close()
	converted = journal.store.read("user://bridge_test.tmp")
	assert(converted.resume.combat.actors.stag.position==Pack.Atlas.resting_point("stag",Pack.Atlas.LAIRS[0]))
	assert(converted.resume.combat.actors.stag.hp==100)
	assert(not water.touches_water(converted.resume.hero.position,10))
	assert(converted.resume.map_cover==previous.map_cover)
	assert(converted.resume.field.garden.size()>105)
	print("PASS moved boss and new pond migration")
	for route in Pack.Atlas.TRAILS:
		for j in range(1,route.size()):
			var a: Vector2 = route[j-1]
			var b: Vector2 = route[j]
			var segments := ceili(a.distance_to(b)/12)
			for i in segments:
				var p := a.lerp(b,float(i)/segments)
				var cell := Vector2i((p/200).floor())
				for x in range(cell.x-1,cell.x+2):
					for y in range(cell.y-1,cell.y+2):
						for rock in world.highlands.buckets.get(Vector2i(x,y),[]):
							assert(p.distance_to(rock)>59,"Trail blocked by ridge at "+str(p))
				if water.touches_water(p,16):
					assert(water.fords.any(func(dock: Vector2) -> bool: return p.distance_to(dock)<205),"Trail hits water away from a ford at "+str(p))
	print("PASS trails meet water only at crossings")
	for i in water.banks.size():
		if water.tones[i]!=1:
			continue
		var shore: Rect2 = water.banks[i].grow(56)
		for j in water.banks.size():
			if water.tones[j] in [2,3]:
				assert(not shore.intersects(water.banks[j]),"Mixed ice and swamp or fire at "+str(shore))
	print("PASS dry ground separates ice, swamp and fire")
	var fire = field.session.fire
	var start: Vector2 = fire.position
	var fuel: float = field.session.state.fuel
	for id in ["sword","pike","thorn","ice_sabre","axe","pick"]:
		var stack := Pack.make(id)
		bag.slots[0] = stack
		stack.durability -= 8
		for level in range(1,5):
			Pack.set_xp(stack,Pack.XP[level])
			assert(stack.durability==roundi(Pack.CATALOG[id].durability*pow(1.2,level))-8)
		for key in Pack.CATALOG[id].repair:
			bag.insert(Pack.make(key,Pack.CATALOG[id].repair[key]))
		assert(bag.repair(0) and stack.durability==Pack.max_durability(stack))
		assert(not bag.repair(0))
	bag.slots[0] = Pack.make("pick")
	bag.slots[0].xp = 49
	field.wear_tool(true)
	assert(bag.slots[0].durability==129)
	print("PASS compounding durability and repairs")
	garden.pointer = garden.get_canvas_transform()*start
	var key := InputEventKey.new()
	key.keycode = KEY_M
	key.pressed = true
	garden._unhandled_input(key)
	assert(garden.moving_fire and not garden.place(start))
	key.keycode = KEY_ESCAPE
	garden._unhandled_input(key)
	assert(not garden.moving_fire and fire.position==start)
	garden.begin_fire_move()
	var rng := RandomNumberGenerator.new()
	rng.seed = 75
	var point: Vector2 = garden.find_space(field.player.position,127,rng)
	assert(garden.place(point) and fire.position==point and field.session.state.fuel==fuel)
	var saved: Dictionary = journal.snapshot()
	assert(journal.check.valid(saved))
	journal.restore(journal.dawn)
	assert(fire.position==start)
	journal.restore(saved)
	assert(fire.position==point and bag.slots[0].durability==129)
	print("PASS campfire placement, cancellation, save and rollback")
	if OS.has_environment("CROSSROADS_LEGACY"):
		journal.store.folder = OS.get_environment("CROSSROADS_LEGACY")
		assert(journal.resume(1))
		assert(journal.save_now() and journal.resume(1))
		print("PASS old journey conversion and resave")
	quit()
