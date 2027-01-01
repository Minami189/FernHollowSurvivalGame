extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func click(point: Vector2,button := MOUSE_BUTTON_LEFT,shift := false) -> void:
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = point
		e.button_index = button
		e.pressed = down
		e.shift_pressed = shift
		root.push_input(e,true)

func run() -> void:
	var world := preload("res://tests/fixture.gd").world()
	root.add_child(world)
	await physics_frame
	await physics_frame
	var f = world.get_node("Foraging")
	var guide = world.get_node("Overlay/Guide")
	var pack = world.get_node("Overlay/PackUI")
	var recipes = world.get_node("Overlay/Recipes")
	f.bag.slots[f.selected] = f.Pack.make("compass")
	f.learned["seen_briar"] = true
	assert(not pack.fought("briar"))
	var combat = world.get_node("Combat")
	var briar = combat._spawn("CompassBriar",f.player.position+Vector2(70,0))
	combat.strike(briar,1)
	assert(pack.fought("briar"))
	assert(f.bag.insert(f.Pack.make("husk")))
	pack.choosing_plant = true
	click(pack.tab_box(1).get_center())
	assert(pack.monsters)
	click(pack.plant_row(0).get_center())
	assert(pack.known_target()=="briar" and f.bag.total("husk")==1 and pack.cooldown()==180)
	assert(preload("res://scripts/save_check.gd").item(f.bag.slots[f.selected]))
	assert(guide.local_pings.size()==1 and guide.local_pings[0].left==60)
	f.selected = 1
	briar.position += Vector2(16,0)
	pack.track_plant()
	assert(guide.local_pings.size()==1 and guide.local_pings[0].point==briar.position)
	f.selected = 0
	f.learned.bloom_end = 0.0
	guide._process(60.0)
	assert(guide.local_pings.is_empty())
	pack.choosing_plant = true
	click(pack.plant_row(0).get_center())
	assert(pack.choosing_plant and f.learned.bloom_end==0.0)
	pack.choosing_plant = false
	assert(pack.known_target()=="")
	f.bag.slots[f.selected] = {}
	print("PASS monster tracking, free ping and expiry")
	f._menu("Pack")
	for i in range(8,26):
		var rect: Rect2 = pack.box(i,false)
		assert(pack.pack_panel().encloses(rect))
		assert(pack.slot_at(f.bag,rect.get_center())==i)
	f._menu("")
	f.summoned_once = true
	for id in f.Pack.CATALOG:
		f.crafting.discovered[id] = true
	var pot = f.crafting.gourmet
	pot.found = true
	pot.observe(f.crafting.discovered)
	f.bag.insert(f.Pack.make("wood",6))
	world.get_node("Garden").spawn("bench_kit",f.player.position+Vector2.RIGHT*60,false)
	f._menu("Workbench")
	await process_frame
	assert(recipes.rows.size()>recipes.PAGE)
	assert(recipes.first==0 and recipes.availability[recipes.choice])
	click(recipes.origin()+recipes.tile(6).get_center())
	assert(recipes.choice==recipes.rows[6])
	click(recipes.origin()+recipes.FORWARD.get_center())
	assert(recipes.first==recipes.PAGE and recipes.choice==recipes.rows[recipes.PAGE])
	f._menu("")
	guide.book.start(f)
	guide.book.tab = 3
	guide.show_page(7)
	click(guide.origin()+guide.book.meal_row(0).get_center())
	assert(guide.book.dish=="gumbo" and pot.options("gumbo").size()==12)
	for i in 12:
		var box: Rect2 = guide.book.combo(i)
		assert(not box.intersects(guide.book.COOK))
		click(guide.origin()+box.get_center())
		assert(guide.book.variation==i)
	guide.show_page(0)
	guide.show_page(1)
	var here: Vector2 = f.player.position+Vector2(210,120)
	var pivot: Vector2 = guide.project(here)
	var previous: float = guide.magnification
	click(pivot,MOUSE_BUTTON_WHEEL_UP)
	assert(guide.magnification>previous and guide.project(here).distance_to(pivot)<0.01)
	var drag := InputEventMouseMotion.new()
	drag.relative = Vector2(70,21)
	guide.dragging_map = true
	root.push_input(drag,true)
	assert(guide.project(here).distance_to(pivot+drag.relative)<0.01)
	click(guide.project(here),MOUSE_BUTTON_LEFT,true)
	assert(guide.local_pings.back().point.distance_to(here)<0.01)
	click(guide.map_button(3).get_center())
	assert(guide.project(f.player.position).distance_to(guide.size/2)<0.01)
	click(guide.map_button(0).get_center())
	assert(guide.page==0)
	print("PASS backpack hitboxes, crafting grid, all gumbo combinations, atlas zoom, drag, ping and recenter")
	quit()
