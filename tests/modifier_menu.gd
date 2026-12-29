extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func click(point: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		root.push_input(event,true)

func run() -> void:
	var world := preload("res://tests/fixture.gd").world(false)
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var g = world.get_node("Overlay/Guide")
	var c = world.get_node("Combat")
	g.rng.seed = 407
	g.show_page(2)
	g.index = g.entries.find("briar")
	var origin: Vector2 = g.origin()
	for i in [0,1,6,4]:
		click(origin+g.modifier_box(i).get_center())
	assert(g.spawn_mask==69)
	click(origin+g.DETAIL_TOGGLE.get_center())
	assert(g.show_recipes)
	click(origin+g.DETAIL_TOGGLE.get_center())
	if DisplayServer.get_name()!="headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/traits.png")
	click(origin+Vector2(327,382))
	var unit = c.enemies.back()
	assert(unit.species=="briar" and unit.trait_mask==69 and unit.life.maximum==144 and unit.attack_multiplier()==2)
	g.show_page(2)
	g.index = g.entries.find("axolotl")
	click(origin+g.modifier_box(6).get_center())
	g.perform(KEY_ENTER)
	for i in 3:
		assert(c.enemies[-1-i].species=="axolotl" and c.enemies[-1-i].trait_mask==5)
	g.show_page(2)
	click(origin+g.CLEAR_TRAITS.get_center())
	assert(g.spawn_mask==0)
	print("PASS modifier checkboxes, cap, spawn, pack and clear")
	quit()