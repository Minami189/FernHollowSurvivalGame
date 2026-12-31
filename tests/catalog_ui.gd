extends SceneTree
const Pack=preload("res://scripts/pack.gd")
const Icons=preload("res://scripts/icons.gd")
func _initialize() -> void:
	run.call_deferred()

func click(point: Vector2) -> void:
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = point
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		root.push_input(e,true)

# Only transparent pixels reachable from the exterior belong to the background.
func check_rock(image: Image) -> void:
	var area := Rect2i(Vector2i.ZERO,image.get_size())
	var outside := {Vector2i.ZERO:true}
	var edge: Array[Vector2i] = [Vector2i.ZERO]
	while not edge.is_empty():
		var p: Vector2i = edge.pop_back()
		for direction: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var q := p+direction
			if area.has_point(q) and not outside.has(q) and image.get_pixelv(q).a==0:
				outside[q] = true
				edge.append(q)
	for x in area.size.x:
		for y in area.size.y:
			assert(outside.has(Vector2i(x,y)) or image.get_pixel(x,y).a==1.0)

func run() -> void:
	var world := preload("res://tests/fixture.gd").world()
	root.add_child(world)
	await physics_frame
	await physics_frame
	var f = world.get_node("Foraging")
	for sprite in world.scenery.values():
		assert(sprite.scale==Vector2.ONE*2)
	for cliff in world.highlands.cliffs:
		assert(cliff.scale==Vector2.ONE*2)
	for texture in f.PLANTS.values():
		assert(texture.get_size()==Vector2(32,26))
	for habitat in f.HABITATS:
		for i in 2:
			assert(habitat[i].get_size()==Vector2(32,26))
		for i in range(2,5):
			check_rock(habitat[i].get_image())
	print("PASS solid mineable rock interiors")
	print("PASS environment art uses two world units per pixel")
	var example := "\n..abc\n.def\n"
	var rows := PackedStringArray(["..abc",".def"])
	assert(Icons.Art.sprite_rows(example)==rows)
	assert(Icons.Art.sprite_rows(example.replace("\n","\r\n"))==rows)
	print("PASS identical pixel rows with Windows and Unix line endings")
	var recipes = world.get_node("Overlay/Recipes")
	var pack = world.get_node("Overlay/PackUI")
	for id in Pack.CATALOG:
		assert(id in Icons.ART or id in Icons.Art.SHAPES)
		for cell in [recipes.tile(0),pack.box(0,false),pack.box(9,false),pack.box(1,true)]:
			var rect := Icons.ui_rect(id,cell.get_center())
			assert(rect.has_area() and cell.encloses(rect))
			var native: Vector2 = Icons.bounds[id].size
			assert(rect.size.x>native.x and rect.size.y>native.y)
			assert(Icons.native_size(id)==native)
			assert(rect.size.x<=36 and rect.size.y<=36)
			if id in ["leech_sac","frost_eye","glow","pulp","antler"]:
				assert(rect.size==native*2)
			elif id in ["axe","chest_kit","light_plant","berries","chicken_meat"]:
				assert(rect.size==(native*1.5).round())
			assert(Icons.ui_rect(id,Vector2.ZERO).size==rect.size)
			assert(native.x<=32 and native.y<=32)
			assert(rect.get_center().distance_to(cell.get_center())<0.72)
		var ground := Icons.pickup_rect(id)
		var baseline := (Icons.native_size(id)*1.25).round()
		assert(ground.size.x>=baseline.x and ground.size.y>=baseline.y)
		if id in ["sword","axe","pick","pumpkin_armor","ally_balm"]:
			assert(ground.size==baseline)
		if id in ["berries","stick","stone","vine","flint"]:
			assert(ground.size==(Icons.native_size(id)*2*0.69).round())
		if id in ["leech_sac","spines","chicken_meat"]:
			var expected: Vector2 = {"leech_sac":Vector2(17,19),"spines":Vector2(19,19),"chicken_meat":Vector2(18,17)}[id]
			assert(ground.size==expected,"%s pickup expected %s, got %s" % [id,expected,ground.size])
		assert(ground.get_center().length()<0.72)
		f.crafting.discovered[id] = true
	for small in ["patch","berries","leech_sac","spines","frost_eye","stone","stick","flint","wall_kit"]:
		assert(Icons.bounds[small].size.x < Icons.bounds.chicken_meat.size.x)
	print("PASS visible artwork and centering for ",Pack.CATALOG.size()," items")
	f.summoned_once = true
	var garden = world.get_node("Garden")
	garden.spawn("bench_kit",f.player.position+Vector2.RIGHT*60,false)
	f._menu("Workbench")
	await process_frame
	recipes.filters.query = "axe"
	recipes._filter("Workbench")
	var axe: int = recipes.ingredient_links.axe
	recipes.choice = axe
	var r = recipes.Book.RECIPES[axe]
	click(recipes.origin()+recipes.ingredient_box(r,r.costs.keys().find("cord")).get_center())
	assert(recipes.choice==recipes.ingredient_links.cord)
	click(recipes.origin()+recipes.RETURN.get_center())
	assert(recipes.choice==axe and recipes.filters.query=="axe")
	recipes.filters.query=""
	recipes._filter("Workbench")
	var shot: int = recipes.ingredient_links.seed_shot
	recipes.choice = shot
	click(recipes.origin()+recipes.ingredient_box(recipes.Book.RECIPES[shot],0).get_center())
	assert(recipes.choice==recipes.ingredient_links.pulp and not f.craft(recipes.choice,false).is_empty())
	click(recipes.origin()+recipes.RETURN.get_center())
	assert(recipes.choice==shot)
	world.get_node("Garden").spawn("lab_kit",f.player.position+Vector2.LEFT*60,false)
	f._menu("Deconstructor")
	var pet: int = recipes.ingredient_links.ally_melon
	recipes.select_link(pet)
	click(recipes.origin()+recipes.ingredient_box(recipes.Book.RECIPES[pet],0).get_center())
	assert(recipes.choice==recipes.ingredient_links.pulp)
	click(recipes.origin()+recipes.RETURN.get_center())
	assert(recipes.choice==pet)
	f._menu("")
	print("PASS ingredient navigation across filters and stations")
	var guide = world.get_node("Overlay/Guide")
	guide.show_page(2)
	click(guide.origin()+guide.ROOM_BUTTON.get_center())
	assert(guide.page==9)
	var room = guide.item_room
	assert(room.drops.size()==Pack.CATALOG.size())
	for i in room.drops.size():
		click(room.position+room.drops[i].pos)
		assert(room.focus==i and room.at(room.slot(i%Pack.STORAGE))==i)
		assert(room.chest.slots[i].id==room.drops[i].item.id)
	guide.show_page(0)
	print("PASS debug world ground and chest comparison")
	quit()
