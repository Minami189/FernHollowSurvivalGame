extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	var net = world.get_node("Coop")
	for i in 900:
		await physics_frame
		if net.ready_to_play and net.roster.size()==2:
			break
	assert(net.roster.size()==2)
	var g = net.garden
	var door := Vector2(880,480)
	var wall := door+Vector2.UP*40
	net.hero.position = door+Vector2.LEFT*64
	if net.host:
		g.spawn("door_kit",door,false).configure_piece(true)
		g.damage(g.spawn("stone_wall",wall,false),50)
		g.spawn("stone_floor",door+Vector2.RIGHT*40,false)
		g.spawn("bench_kit",door+Vector2.RIGHT*40,false)
		net.sync_world()
	for i in 80:
		await physics_frame
	assert(g.panels[door].angle!=0 and g.panels[door].collision_layer==1)
	assert(g.panels[wall].hp==100 and g.panels[wall].angle!=0)
	if not net.host:
		g.toggle_door(door)
		net.f.collect(net.f.Pack.make("stone"))
		g.manage(g.panels[wall],KEY_H)
	for i in 90:
		await physics_frame
	assert(g.panels[wall].hp==140)
	assert(g.floors.has(door+Vector2.RIGHT*40))
	assert(g.plants.any(func(unit):return unit.position==door+Vector2.RIGHT*40 and unit.kind=="bench_kit"))
	assert(g.panels[door].angle!=0 and g.panels[door].collision_layer==0)
	assert(net.journal.check.valid(net.journal.snapshot()))
	if not net.host:
		g.toggle_door(door)
		net.request("remove","bench_kit",door+Vector2.RIGHT*40)
	for i in 60:
		await physics_frame
	assert(g.panels[door].collision_layer==1)
	assert(g.floors.has(door+Vector2.RIGHT*40))
	assert(not g.plants.any(func(unit):return unit.position==door+Vector2.RIGHT*40 and unit.kind=="bench_kit"))
	print("PASS co-op door orientation, opening, closing and repair")
	if net.host:
		for i in 50:
			await physics_frame
	quit()
