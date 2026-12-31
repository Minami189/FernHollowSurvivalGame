extends SceneTree

const Pack = preload("res://scripts/pack.gd")
func _initialize():
	run.call_deferred()

func run():
	var world=preload("res://tests/fixture.gd").world()
	world.get_node("Foraging").layout_seed=407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var f=world.get_node("Foraging")
	var p=world.get_node("Player")
	var c=world.get_node("Combat")
	var pot=f.crafting.gourmet
	var ui=world.get_node("Overlay/Guide")
	c.wild.populate_game()
	var crabs=c.enemies.filter(func(a): return a.species=="crab")
	print("crabs ",crabs.size())
	assert(crabs.size()>0)
	c.strike(crabs[0],500)
	assert(f.drops.values().any(func(d):return d.item.id=="crab_meat"))
	var station=f.Crafting.RECIPES.filter(func(r):return r.output=="kitchen_kit")[0]
	assert(not f.crafting.unlocked(station))
	p.position=pot.BOOK+Vector2(0,46)
	assert(c.Atlas.region(pot.BOOK)==0 and pot.BOOK.x>c.Atlas.bank(0,pot.BOOK.y))
	assert(c.Atlas.trail_distance(pot.BOOK)<100)
	assert(c.clear_path(p.position,pot.BOOK+Vector2(0,80)))
	var prefs = preload("res://scripts/preferences.gd")
	var previous_skip = prefs.skip
	prefs.skip = true
	assert(not f.guiding())
	p.position = pot.BOOK+Vector2(-98,10)
	assert(f.closest_building(true)==pot.COOKS)
	var interact := InputEventKey.new()
	interact.pressed=true
	interact.keycode=KEY_F
	interact.physical_keycode=KEY_F
	root.push_input(interact,true)
	assert(pot.asked and not pot.found)
	var cooks = world.get_node("Cooks")
	assert(cooks.voice.playing and cooks.voice.stream==cooks.LINES[0])
	cooks.voice.finished.emit()
	assert(cooks.voice.playing and cooks.voice.stream==cooks.LINES[1])
	p.position = pot.BOOK+Vector2(98,10)
	assert(f.closest_building(true)==pot.COOKS)
	f.collect(Pack.make("berries",2))
	root.push_input(interact,true)
	assert(pot.simmer<0 and f.bag.total("berries")==2)
	f.collect(Pack.make("boar_meat"))
	root.push_input(interact,true)
	assert(pot.simmer==5 and not pot.found and not f.bag.total("berries") and not f.bag.total("boar_meat"))
	pot.advance(f,2)
	var saved = pot.snapshot()
	pot.sync(saved)
	pot.advance(f,3)
	assert(pot.simmer==0 and not pot.found)
	root.push_input(interact,true)
	assert(pot.found)
	assert(f.bag.total("glazed_boar")==1)
	assert(not cooks.voice.playing and cooks.departure==0)
	cooks._process(0.8)
	assert(cooks.departure>0)
	cooks._process(2.0)
	assert(cooks.departure<0)
	pot.sync(pot.snapshot())
	assert(cooks.departure<0 and not cooks.voice.playing)
	f.bag.spend("glazed_boar",1)
	assert(f.closest_building(true)!=pot.COOKS)
	p.position=pot.BOOK+Vector2(0,46)
	prefs.skip = previous_skip
	print("PASS cooks with tutorial off, ingredient handoff, simmer and reward")
	assert(f.crafting.unlocked(station))
	pot.observe({"berries":true})
	pot.observe({"vine":true})
	assert(pot.options("mash").is_empty())
	for id in ["berries","vine","crab_meat","chicken_meat","boar_meat"]:
		f.collect(Pack.make(id,10))
	print(pot.known)
	assert(pot.known.size()==8)
	var kitchen=world.get_node("Garden").spawn("kitchen_kit",p.position+Vector2.RIGHT*52,false)
	assert(f.closest_building(true)=="Cooking Station")
	root.push_input(interact,true)
	assert(ui.page==7 and ui.book.tab==3)
	ui.show_page(0)
	var garden=world.get_node("Garden")
	var post=garden.spawn("post",p.position+Vector2.LEFT*64,false)
	f.bag.slots[6]=Pack.make("glow")
	f.selected=6
	for button in [MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_RIGHT]:
		var click:=InputEventMouseButton.new()
		click.position=garden.get_global_transform_with_canvas()*(post.position-Vector2(0,28))
		click.pressed=true
		click.button_index=button
		root.push_input(click,true)
	assert(post.fuel==60 and not post.post_on and f.bag.total("glow")==0)
	print("PASS interaction keys and clicks")
	var data=world.get_node("Journal").snapshot()
	assert(world.get_node("Journal").check.valid(data))
	for id in pot.DISHES:
		var cost=pot.options(id)[0]
		assert(pot.start(f,id,cost))
		pot.advance(f,4.99)
		assert(f.bag.total(id)==0)
		pot.advance(f,.01)
		assert(f.bag.total(id)==1)
		f.selected=f.bag.slots.find_custom(func(s):return s.get("id")==id)
		f.session.state.hunger=0
		f.session.state.health=10
		f.eat()
		f.advance_use(1.34)
		assert(f.bag.total(id)==1)
		f.advance_use(.01)
		assert(f.bag.total(id)==0)
		assert(f.session.state.hunger==pot.DISHES[id][1] and f.session.state.health==10+pot.DISHES[id][2])
		print("PASS ",id)
	var fx=world.get_node("Effects")
	for id in ["chicken","crab"]:
		var prey=c.wild.spawn(id,p.position+Vector2.DOWN*72,"game")
		prey.idle = 1.0
		prey.advance(.01,c)
		assert(prey.velocity==Vector2.ZERO and prey.panic_left==0)
		var nearby=c.wild.spawn(id,prey.position+Vector2.RIGHT*60,"game")
		var far=c.wild.spawn(id,prey.position+Vector2.RIGHT*260,"game")
		var other=c.wild.spawn("chicken" if id=="crab" else "crab",prey.position+Vector2.LEFT*48,"game")
		c.strike(nearby,500)
		assert(prey.panic_left>0 and far.panic_left==0 and other.panic_left==0)
		prey.advance(.01,c)
		assert(is_equal_approx(prey.velocity.length(),p.settings.walk_speed*.85) and prey.velocity.y>0)
		c.strike(far,1)
		assert(far.panic_left==3)
		c.strike(prey,500)
	assert(fx.particles.any(func(particle):return particle.has("ghost")))
	for key in ["vine0","branch","pebble","berries0","cell_10_6"]:
		var site=f.sites[key]
		var old=site.pos
		site.wait=0.1
		f.site_changed.emit(key)
		f.tick(.1)
		assert(site.wait==0 and site.pos!=old and not f.scatter.protected(f,site.pos))
		assert(f.scatter.region(old)==f.scatter.region(site.pos))
	print("PASS fleeing, ghosts and safe regrowth")
	print("PASS gourmet")
	quit()
