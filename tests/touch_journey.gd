extends "res://tests/touch_controls.gd"

# A fresh journey exercises the real opening, guide locks and save path.
func run() -> void:
	var world := preload("res://scenes/main.tscn").instantiate()
	world.touch_enabled = true
	var journal := world.get_node("Journal")
	journal.store.folder = "user://touch-test-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	var field := world.get_node("Foraging")
	field.layout_seed = 407
	root.add_child(world)
	preload("res://scripts/preferences.gd").skip = false
	await process_frame
	var pad := world.get_node("Touch/Controls")
	var ui := world.get_node("Overlay/Recipes")
	var player := world.get_node("Player")
	assert(pad.mode()=="wake")
	tap(Vector2(410,300))
	await physics_frame
	assert(pad.mode()=="play" and not player.has_dashed)
	var ingredients := {"stick":2,"flint":1,"vine":3}
	for id in ingredients:
		var point: Vector2 = player.position+Vector2(38,0)
		field.spawn_drop(Pack.make(id,ingredients[id]),point)
		tap(player.get_canvas_transform()*point)
		await physics_frame
		assert(field.bag.total(id)==ingredients[id])
	tap(pad.pack.shortcut_point("C"))
	await process_frame
	for id in ["cord","bench_kit"]:
		assert(ui.choice>=0 and ui.Book.RECIPES[ui.choice].output==id)
		tap(ui.origin()+ui.ACTION.get_center())
		await physics_frame
		assert(field.bag.total(id)==1)
	tap(pad.buttons.back)
	assert(not field.opened)
	for i in Pack.BAR:
		if field.bag.slots[i].get("id")=="bench_kit":
			tap(pad.pack.box(i,false).get_center())
	assert(pad.garden.active)
	for y in range(-3,4):
		var point: Vector2 = player.position.snapped(Vector2(40,40))+Vector2(80,y*40)
		if pad.garden.valid(point,"bench_kit"):
			tap(player.get_canvas_transform()*point)
			tap(pad.buttons.attack)
			assert(field.bench_position==point)
			break
	assert(field.bench_position.is_finite())
	tap(player.get_canvas_transform()*field.bench_position)
	for i in 100:
		await physics_frame
		if field.crafting_open:
			break
	assert(field.crafting_open and field.active_station=="Workbench")
	assert(field.interaction_title()=="Open")
	field._menu("")
	field.core_taken = true
	field.planted_once = true
	pad.garden.spawn("lab_kit",player.position+Vector2(-50,0),false)
	var goods := {"stick":3,"flint":2,"cord":2,"glow":6,"husk":3,"axe":1,"sword":1}
	for id in goods:
		assert(field.bag.insert(Pack.make(id,goods[id])))
	field.discover()
	field.update_guide()
	assert(ui.Book.RECIPES[field.guide.recipe_index].output=="compass")
	assert(field.craft(field.guide.recipe_index)=="")
	assert(ui.Book.RECIPES[field.guide.recipe_index].output==Pack.Atlas.hybrid("light_plant"))
	print("PASS tutorial requires Bloom Compass before Lantern Imp")
	journal.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert(paused and journal.panel.visible and not field.opened)
	var saved: Dictionary = journal.store.load_slot(1)
	assert(saved.resume.field.garden.any(func(row: Array) -> bool: return row[0]=="bench_kit"))
	assert(not saved.dawn.field.garden.any(func(row: Array) -> bool: return row[0]=="bench_kit"))
	assert(journal.store.clear_slot(1))
	print("PASS touch opening, pickup, guided crafting, placement, station and suspend save")
	quit()
