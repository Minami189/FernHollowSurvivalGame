extends SceneTree

const Atlas = preload("res://scripts/atlas.gd")
const Pack = preload("res://scripts/pack.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world()
	root.add_child(world)
	await physics_frame
	await physics_frame
	var c := world.get_node("Combat")
	var g := world.get_node("Garden")
	var f := world.get_node("Foraging")
	var j := world.get_node("Journal")
	var s := world.get_node("Session")
	var hero := world.get_node("Player")
	var progress = c.trials.progress
	var water := world.get_node("Waters")
	assert(world.surface_at(water.fords[0])=="wade")
	assert(world.surface_at(Atlas.LAIRS[0]+Atlas.LILY)=="grass" or world.surface_at(Atlas.LAIRS[0]+Atlas.LILY)=="dirt")
	assert(world.surface_at(Vector2(723,-744))=="grass")
	assert(not water.touches_water(Vector2(1100,-802)))
	assert(world.surface_at(Vector2(-1700,-5010))=="wade")
	assert(Atlas.LAIRS[0].y<Atlas.ISLAND.y-1300 and Atlas.LAIRS[0].y<Atlas.GROVES[10].y-1000)
	assert(g.plants.size()>=120)
	print("PASS footsteps, reward order and ",g.plants.size()," wild plants")
	assert(not f.near_chest() and f.reserve()==null)
	for center in [Atlas.ISLAND,Atlas.LAIRS[0]]:
		for i in 360:
			assert(Atlas.flooded(center+Vector2.RIGHT.rotated(i*TAU/360)*(290 if center==Atlas.ISLAND else 590)))
		assert(not c.path(Vector2(800,480),center,false).is_empty())
	hero.position = progress.LANDINGS[0]
	assert(not progress.ferry(hero))
	hero.position = Atlas.ISLAND
	assert(not Atlas.wading(hero.position) and progress.search(c))
	assert(not progress.search(c))
	hero.position = progress.LANDINGS[1]
	assert(progress.ferry(hero) and hero.position==progress.LANDINGS[0])
	assert(progress.ferry(hero) and hero.position==progress.LANDINGS[1])
	print("PASS wading routes and two-way ferry")
	hero.position = Vector2(800,480)
	s.dismantle()
	assert(not s.fire.visible and s.state.fuel==0 and s.hearth()==null)
	for id in ["fire_kit","wrap"]:
		var book = f.crafting
		var recipe = book.RECIPES.filter(func(r: Resource) -> bool: return r.output==id)[0]
		var bag := Pack.new()
		for cost in recipe.costs:
			bag.insert(Pack.make(cost,recipe.costs[cost]))
		book.observe(bag)
		assert(book.transact(recipe,bag,null,["Workbench"],0,true)=="" and bag.total(id)==1)
	f.bag.slots[0] = Pack.make("fire_kit")
	f.selected = 0
	g.select(g.TYPES.find("fire_kit"))
	var point: Vector2 = g.find_space(hero.position,114,RandomNumberGenerator.new())
	assert(g.place(point))
	hero.position = point+Vector2(36,0)
	assert(s.fire_point()==point and s.fire_fuel()==120)
	f.bag.insert(Pack.make("wood"))
	assert(s.stoke() and s.fire_fuel()>120)
	f.bag.slots[0] = Pack.make("chicken_meat")
	assert(f.cook())
	f.crafting.gourmet.advance(f,1.5)
	assert(f.bag.total("roast_chicken")==1)
	var saved: Dictionary = j.snapshot()
	assert(j.check.valid(saved))
	j.restore(saved)
	assert(not s.fire.visible and s.fire_fuel()>120 and progress.state.has(24))
	print("PASS dismantle, place, stoke, cook and restore")
	hero.position = Vector2(4750,-6400)
	c.weather.tick(c,0.1)
	hero.advance(1.0,Vector2.ZERO,Vector2.RIGHT,false)
	assert(hero.chilled and hero.cooldown_left>0)
	f.bag.insert(Pack.make("wrap"))
	c.weather.tick(c,0.1)
	hero.advance(1.0,Vector2.ZERO,Vector2.RIGHT,false)
	assert(not hero.chilled and hero.cooldown_left==0)
	hero.position = Vector2(8910,3000)
	var hp: float = s.state.health
	c.weather.timer = 0
	c.weather.tick(c,0.01)
	assert(c.weather.cracks.size()==1)
	hero.position.x += 130
	c.weather.tick(c,1.4)
	assert(s.state.health==hp)
	c.weather.tick(c,0.5)
	c.weather.timer = 0
	c.weather.tick(c,0.01)
	c.weather.tick(c,1.4)
	assert(s.state.health==hp-16)
	print("PASS cold, wrap, quake dodge and impact")
	quit()
