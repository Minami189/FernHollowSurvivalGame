extends SceneTree

var failed := false

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	failed = failed or not ok

func _initialize() -> void:
	run.call_deferred()

func click(p: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = p
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event,true)

func run() -> void:
	var world := preload("res://tests/fixture.gd").world(true)
	root.add_child(world)
	var field := world.get_node("Foraging")
	check(not world.has_node("Ambience"),"no bird ambience")
	var session := world.get_node("Session")
	await physics_frame
	await physics_frame

	var initial: Dictionary = field.snapshot()
	var fixed := true
	var clearance := true
	var aligned := true
	var randomized := true
	for i in 50:
		field.layout_seed = i+1
		field.scatter_resources()
		for key in field.sites:
			var site: Dictionary = field.sites[key]
			if site.get("fixed",false):
				fixed = fixed and initial.sites[key].pos == site.pos
			else:
				randomized = randomized and site.pos.is_finite() and site.wait == 0
				for building in [session.fire.position,field.ruin_position,field.bench_position,field.chest_position]:
					clearance = clearance and site.pos.distance_to(building) >= 200
			if site.has("radius"):
				aligned = aligned and world.obstacles[key].position == site.pos
	check(clearance,"200 unit clearance in 50 layouts")
	check(fixed,"handcrafted trees stay fixed")
	check(aligned,"all rock colliders match")
	check(randomized and field.sites.berries0.pos != initial.sites.berries0.pos,"all resources placed")
	field.restore(initial)
	var player := world.get_node("Player")
	var tree: Vector2 = field.sites["cell_6_7"].pos
	field.selected = 4
	click(field.get_canvas_transform()*tree)
	await physics_frame
	check(field.bag.slots[4].ammo==30 and field.notice=="Move closer","far click does not fire")
	player.position = tree+Vector2(42,0)
	await physics_frame
	click(field.get_canvas_transform()*tree)
	await physics_frame
	check(field.bag.slots[4].ammo==30 and field.notice=="Select Axe","wrong tool does not shoot")
	field.selected = 0
	click(field.get_canvas_transform()*(tree-Vector2(0,86)))
	check(field.sites["cell_6_7"].hits==1,"click canopy")
	var original: Vector2 = field.sites["cell_10_6"].pos
	field.sites["cell_10_6"].wait = 0.2
	var saved: Dictionary = field.snapshot()
	field.tick(1)
	var point: Vector2 = field.sites["cell_10_6"].pos
	check(original!=point and world.obstacles["cell_10_6"].position==point,"regrowth relocates boulder")
	field.restore(saved)
	field.tick(1)
	check(field.sites["cell_10_6"].pos==point,"random state restored")
	world.queue_free()
	await create_timer(0.2).timeout
	quit(1 if failed else 0)
