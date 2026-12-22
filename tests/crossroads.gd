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
					assert(water.bridges.any(func(dock: Vector2) -> bool: return p.distance_to(dock)<110))
	print("PASS trails meet water only at crossings")
	var fire = field.session.fire
	var start: Vector2 = fire.position
	var fuel: float = field.session.state.fuel
	for id in ["sword","pike","thorn","axe","pick"]:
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
