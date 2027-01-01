extends SceneTree

const Pack = preload("res://scripts/pack.gd")
const Book = preload("res://scripts/crafting.gd")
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

func click(point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.pressed = true
	event.button_index = MOUSE_BUTTON_LEFT
	root.push_input(event,true)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world(true)
	root.add_child(world)
	await physics_frame
	await physics_frame
	var field := world.get_node("Foraging")
	field.summoned_once = true # Free crafting after the tutorial.
	var ui := world.get_node("Overlay/Recipes")
	var pack: Pack = field.bag
	var chest: Pack = field.chest
	field.get_node("../Garden").spawn("chest_kit",Vector2(880,440),false)
	chest.slots[5] = Pack.make("light_plant")
	chest.slots[6] = Pack.make("pumpkin")
	chest.slots[7] = Pack.make("melon",3)
	field.discover()
	var player := world.get_node("Player")
	var ids := {}
	for i in Book.RECIPES.size():
		ids[Book.RECIPES[i].id] = i
	check(ids.size()==Book.RECIPES.size(),"unique recipe IDs")
	check(field.craft(ids.melon)!="" and chest.total("melon")==3,"station required")
	check(not ids.has("husk"),"raw drops never need processing")
	world.get_node("Garden").spawn("lab_kit",Vector2(873,540),false)
	player.position = field.lab_position
	press(KEY_F)
	await physics_frame
	check(field.crafting_open and field.opened and not paused,"craft UI live")
	click(ui.origin()+ui.tile(ui.rows.find(ids.melon)-ui.first).get_center())
	check(ui.choice==ids.melon,"mouse recipe selection")
	if DisplayServer.get_name()!="headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/craft.png")
	check(chest.total("melon")==3 and pack.total("pulp")==0,"preview does not spend")
	click(ui.origin()+ui.ACTION.get_center())
	check(chest.total("melon")==2 and pack.total("pulp")==3,"mouse craft from nearby chest")
	press(KEY_ENTER)
	check(chest.total("melon")==1 and pack.total("pulp")==6,"keyboard repeat exact costs")
	press(KEY_ESCAPE)
	check(not field.crafting_open and not field.opened,"close crafting")
	for id in ["pumpkin","light"]:
		var r: Book.Recipe = Book.RECIPES[ids[id]]
		check(field.craft(ids[id])=="" and pack.total(r.output)==3,id+" processing")
	var save: Dictionary = field.snapshot()
	var before := pack.snapshot()
	check(field.craft(ids.caster)!="" and pack.snapshot()==before,"missing ingredient atomic")
	pack.insert(Pack.make("husk",2))
	check(Book.RECIPES[ids.caster].costs.has("husk") and Book.RECIPES[ids.thorn].costs.has("husk"),"recipes consume raw husks")
	field.restore(save)
	check(not field.crafting.discovered.has("husk") and field.crafting.discovered.has("pulp"),"discovery snapshot rollback")
	field.crafting.discovered.clear()
	field.restore(save)
	check(field.crafting.unlocked(Book.RECIPES[ids.refill]) and not field.crafting.unlocked(Book.RECIPES[ids.caster]),"restore needs every material")
	pack.insert(Pack.make("vine",1))
	chest.insert(Pack.make("vine",2))
	player.position = Vector2(400,500)
	check(field.craft(ids.cord)!="" and pack.total("vine")==1 and chest.total("vine")==2,"far chest excluded")
	player.position = field.lab_position
	check(field.craft(ids.cord)=="" and chest.total("vine")==0 and pack.total("vine")==0,"split cost across containers")
	check(field.craft(ids.caster)=="" and pack.total("caster")==2 and pack.total("pulp")==2,"biological caster")
	check(field.craft(ids.thorn)=="" and pack.total("thorn")==2 and pack.total("husk")==0,"biological blade")
	player.position = Vector2(400,500)
	field.selected = 4
	check(field.craft(ids.refill)!="" and pack.total("pulp")==2,"full weapon protected")
	pack.slots[4].ammo = 0
	pack.slots[4].mutation = "fixture"
	field.selected = 0
	check(field.craft(ids.refill)!="" and pack.total("pulp")==2,"wrong slot protected")
	field.selected = 4
	check(field.craft(ids.refill)=="" and pack.slots[4].ammo==15 and pack.total("pulp")==1,"portable replenishment")
	pack.slots[4].ammo = 29
	check(field.craft(ids.refill)=="" and pack.slots[4].ammo==30 and pack.slots[4].mutation=="fixture","cap and preserve instance")
	pack.insert(Pack.make("cord"))
	check(field.craft(ids.ration)!="","workbench range")
	world.get_node("Garden").spawn("bench_kit",Vector2(787,416),false)
	player.position = field.bench_position
	check(field.craft(ids.ration)=="" and pack.total("ration")==1,"workbench output")
	var tight := Pack.new(1)
	tight.insert(Pack.make("vine",4))
	var stored := chest.snapshot()
	check(field.crafting.transact(Book.RECIPES[ids.cord],tight,chest,[],0,true)!="" and tight.total("vine")==4 and chest.snapshot()==stored,"overflow rolls back both containers")
	tight.spend("vine",1)
	check(field.crafting.transact(Book.RECIPES[ids.cord],tight,null,[],0,true)=="" and tight.total("cord")==1,"reuse consumed slot")
	for id in ["axe","pick"]:
		var r: Book.Recipe = Book.RECIPES[ids[id]]
		for material in r.costs:
			pack.insert(Pack.make(material,r.costs[material]))
		check(field.craft(ids[id])=="" and pack.total(id)==2,"replacement "+id)
	pack.insert(Pack.make("vine"))
	player.position = Vector2(826,442)
	press(KEY_F)
	check(field.active_station=="Workbench" and ui.rows.has(ids.cord) and ui.rows.has(ids.post) and not ui.rows.has(ids.lab_kit),"nearer bench wins over chest")
	ui.choice = ids.post
	press(KEY_RIGHT)
	check(ui.choice==ui.rows[(ui.rows.find(ids.post)+1)%ui.rows.size()],"bench keyboard selection stays filtered")
	player.position = Vector2(852,445)
	press(KEY_F)
	check(field.storing and not field.crafting_open,"nearer chest replaces bench")
	player.position = Vector2(877,503)
	press(KEY_F)
	check(field.active_station=="Deconstructor" and not field.storing,"nearer deconstructor replaces chest")
	check(ui.rows.has(ids.melon) and ui.rows.all(func(i: int) -> bool: return Book.RECIPES[i].station=="Deconstructor"),"lab recipes only")
	press(KEY_F)
	check(not field.opened,"same F target toggles closed")
	press(KEY_F)
	player.position = Vector2(400,500)
	await physics_frame
	await physics_frame
	check(not field.opened and field.active_station=="","leave range closes station")
	press(KEY_F)
	check(not field.opened,"out of range F ignored")
	press(KEY_C)
	check(ui.rows.has(ids.cord) and not ui.rows.has(ids.refill) and ui.rows.all(func(i: int) -> bool: return Book.RECIPES[i].station=="Pack") and field.crafting_open,"C limits recipes to portable materials")
	field.opened = false
	field.crafting_open = false
	var supplies := Pack.new()
	var recipe = Book.RECIPES[ids.compass]
	for part in recipe.costs:
		supplies.insert(Pack.make(part,recipe.costs[part]))
	field.crafting.observe(supplies)
	check(field.crafting.transact(recipe,supplies,null,["Workbench"],0,true)=="" and supplies.total("compass")==1,"craft compass")
	field.selected = 0
	pack.slots[0] = supplies.take(0,1)
	var panel = world.get_node("Overlay/PackUI")
	var garden = world.get_node("Garden")
	garden.spawn("bell",player.position+Vector2.RIGHT*10,false)
	var near_bell = garden.spawn("bell",player.position+Vector2.RIGHT*35,true)
	var far_bell = garden.spawn("bell",player.position+Vector2.DOWN*72,true)
	press(KEY_X)
	check(panel.choosing_plant,"compass opens")
	await process_frame
	var bell_button: Vector2 = panel.plant_row(Pack.Atlas.FLORA.keys().find("bell")).get_center()
	click(bell_button)
	check(panel.choosing_plant and not pack.slots[0].has("target_plant"),"compass blocks undiscovered plants")
	pack.slots[0].target_plant = "bell"
	panel.track_plant()
	check(panel.known_target()=="" and not panel.compass_point.is_finite(),"compass ignores unknown saved target")
	pack.slots[0].erase("target_plant")
	garden._physics_process(0.0)
	check(not panel.fought("bell"),"sight alone is insufficient")
	garden.damage(near_bell,1)
	check(panel.fought("bell"),"combat unlocks compass")
	pack.insert(Pack.make("chime"))
	click(bell_button)
	check(not panel.choosing_plant and panel.compass_point==near_bell.position,"compass selects nearest wild plant")
	garden.remove(near_bell)
	panel.track_plant()
	check(panel.compass_point==far_bell.position and pack.total("chime")==1,"free compass retargets")
	field.learned.bloom_end = field.world_seconds()
	check(panel.known_target()=="","tracking expires")
	click(Vector2(310,210))
	check(panel.choosing_plant,"compass opens on left click")
	world.queue_free()
	await create_timer(0.2).timeout
	quit(1 if failed else 0)
