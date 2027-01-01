extends SceneTree

const Atlas = preload("res://scripts/atlas.gd")
const Pack = preload("res://scripts/pack.gd")
const Book = preload("res://scripts/crafting.gd")
var failed := false

func check(ok: bool,title: String) -> void:
	print("PASS " if ok else "FAIL ",title)
	failed = failed or not ok

func press(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)

func capture(name: String) -> void:
	if DisplayServer.get_name()=="headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func _initialize() -> void:
	run.call_deferred()

func click(pos: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)

func inspect(unit: Node2D) -> void:
	var event := InputEventMouseButton.new()
	event.position = unit.get_global_transform_with_canvas()*Vector2(0,-10)
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)

func run() -> void:
	var world := preload("res://scenes/main.tscn").instantiate()
	world.play_intro = false
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var c := world.get_node("Combat")
	var f := world.get_node("Foraging")
	var p := world.get_node("Player")
	var g := world.get_node("Garden")
	var w := world.get_node("Wilderness")
	var ui := world.get_node("Overlay/Recipes")
	var bag: Pack = f.bag
	var start: Vector2 = p.position
	if OS.get_cmdline_user_args().has("--dev-tools"):
		press(KEY_F6)
		check(world.get_node("Overlay/Guide").page==2,"test launcher opens F6")
		press(KEY_F6)
	check(g.plants.any(func(plant) -> bool: return plant.wild and plant.kind=="balm" and Atlas.region(plant.position)==0 and plant.position.x>world.get_node("Waters").axis(0,plant.position.y)),"wild starter rose")
	var before: int = g.plants.size()
	w.ensure_rose()
	check(g.plants.size()==before,"rose placement is idempotent")
	for id in Pack.WEARING_BLADES:
		bag.slots[0] = Pack.make(id)
		check(bag.slots[0].durability=={"thorn":200,"ice_sabre":225}.get(id,135),id+" base durability")
		bag.slots[0].durability = 1
		c.recovery = 0
		c.attack()
		check(bag.slots[0].is_empty(),id+" breaks on final swing")
	c.recovery = 0
	bag.slots[0] = Pack.make("pike")
	p.aim = Vector2.RIGHT
	var far_target = w.spawn("boar",start+Vector2(165,0),"game")
	var side_target = w.spawn("boar",start+Vector2(100,48),"game")
	c.attack()
	check(bag.slots[0].durability==134 and c.blade=="pike" and c.reach==170 and is_equal_approx(c.recovery,1.1),"pike wears durability, uses 170 reach and 1.1s cooldown")
	check(far_target.life.current==52 and side_target.life.current==64,"pike thrusts long straight line and misses off-axis")
	for enemy in [far_target,side_target]:
		c.enemies.erase(enemy)
		enemy.queue_free()
	c.recovery = 0
	bag.slots[0] = Pack.make("sword")
	p.aim = Vector2.RIGHT
	var a = w.spawn("boar",start+Vector2(35,0),"game")
	c.attack()
	check(bag.slots[0].durability==134 and c.recovery==1.25 and a.life.current==56,"normal sword single hit and cooldown")
	c.attack()
	check(a.life.current==56,"attack blocked during cooldown")
	Input.action_press("move_right")
	p.get_node("Desktop")._physics_process(1.0/60)
	Input.action_release("move_right")
	check(is_equal_approx(p.velocity.length(),p.settings.walk_speed*0.7),"attack movement")
	p.position = start
	p.aim = Vector2.RIGHT
	var b = w.spawn("boar",start+Vector2(36,14),"game")
	c.recovery = 0
	c.attack()
	check(is_equal_approx(a.life.current,51.2) and is_equal_approx(b.life.current,59.2),"both sword hits reduced")
	for enemy in [a,b]:
		c.enemies.erase(enemy)
		enemy.queue_free()
	bag.slots[0] = Pack.make("berries",3)
	c.survival.hunger = 40
	click(Vector2(650,260))
	check(f.use_left>0 and bag.total("berries")==3,"consumption waits for animation")
	f.selected = 1
	f.selected = 0
	f.advance_use(1.0)
	check(bag.total("berries")==3,"switch cancels eating")
	click(Vector2(650,260))
	f.advance_use(0.9)
	check(bag.total("berries")==3,"still consuming before one second")
	f.advance_use(0.1)
	check(bag.total("berries")==2 and c.survival.hunger>40 and not c.held,"one click eats one berry")
	bag.slots[0] = Pack.make("patch")
	c.survival.health = 60
	click(Vector2(650,260))
	f.advance_use(1.0)
	check(bag.total("patch")==0 and c.survival.health==85,"click uses patch")
	for i in 8:
		bag.slots[i] = Pack.make(["sword","thorn","ice_sabre","shell","husk","pulp","cord","melon"][i])
	g.spawn("bench_kit",start+Vector2(-74,0),false)
	var lab = g.spawn("lab_kit",start+Vector2(55,0),false)
	f.discover()
	world.get_node("Overlay/HUD").finds.clear()
	check(f.interaction_point(f.closest_building(true))==lab.position,"prompt picks closest building")
	await capture("FieldMarker")
	press(KEY_F)
	check(f.active_station=="Deconstructor","F matches prompt")
	f.core_taken = true
	bag.insert(Pack.make("axe"))
	bag.insert(Pack.make("light_plant",2))
	bag.insert(Pack.make("husk",3))
	f.discover()
	var blocked: int = Book.RECIPES.find_custom(func(r: Resource) -> bool: return r.output=="pulp")
	ui.choice = blocked
	click(ui.origin()+ui.ACTION.get_center())
	check(bag.total("melon")==1 and ui.choice==ui.guided,"wrong mix blocked and guide refocused")
	# The first extract funds the compass. Return to the lab for the Imp.
	bag.insert(Pack.make("stick",3))
	bag.insert(Pack.make("flint",2))
	bag.insert(Pack.make("cord",2))
	for output in ["glow","compass","glow","ally_light_plant"]:
		if output=="compass":
			press(KEY_ESCAPE)
			press(KEY_C)
			check(f.active_station=="Workbench","visit workbench before mixing Imp")
		elif output=="glow" and bag.total("compass")>0:
			press(KEY_ESCAPE)
			press(KEY_F)
			check(f.active_station=="Deconstructor","return to deconstructor")
		check(ui.choice==ui.guided and Book.RECIPES[ui.choice].output==output,"guide selects "+output)
		await capture("Guided_"+output)
		click(ui.origin()+ui.ACTION.get_center())
		check(bag.total(output)>0,"guided mix "+output)
	check(f.craft(blocked)!="","summon step keeps other recipes locked")
	press(KEY_ESCAPE)
	check(g.summon("light_plant") and f.summoned_once,"first summon ends the guide")
	bag.spend("ally_light_plant",1)
	var guide := world.get_node("Overlay/Guide")
	var flower = g.spawn("balm",start+Vector2(0,-85),false)
	for ally in [flower,g.allies[0]]:
		inspect(ally)
		check(paused and guide.page==3 and guide.inspected==ally,"right-click shows "+ally.kind)
		await capture("Ally_"+ally.kind)
		press(KEY_ESCAPE)
		check(not paused and guide.page==0,"close ally info")
	press(KEY_F)
	for id in ["caster","pulp","thorn"]:
		ui.choice = Book.RECIPES.find_custom(func(r: Resource) -> bool: return r.output==id and r.station=="Deconstructor")
		check(ui.choice in ui.rows,"visible "+id)
		await capture("Mixer_"+id)
	click(ui.origin()+ui.ACTION.get_center())
	check(bag.total("thorn")==1 and bag.total("shell")==1,"insufficient mix leaves stock intact")
	bag.insert(Pack.make("shell"))
	f.discover()
	click(ui.origin()+ui.ACTION.get_center())
	check(bag.total("thorn")==2 and bag.total("shell")==0,"mix button commits once")
	quit(int(failed))
