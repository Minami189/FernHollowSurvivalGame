extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world()
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	var c = world.get_node("Combat")
	var t = c.trials
	t.restore({"levels":{"Edge":2,"Fangs":2,"Tempo":5,"Briars":4},"offers":[["Fangs","Grove","Spikes"]]},[])
	assert(t.offers.size()==5 and t.attack_rate()==1.2)
	assert(is_equal_approx(t.damage(3,false),3.9))
	assert(is_equal_approx(t.damage(6,true,1.0/9)*9,56))
	for offer in t.offers:
		for key in offer:
			assert(t.allowed(key))
	var snap: Dictionary = t.snapshot()
	t.restore(snap,[])
	assert(t.offers==snap.offers)
	print("PASS caps, compensation, spread, save round trip")
	t.levels.clear()
	var point := Vector2(1030,480)
	c.player.position = point-Vector2(230,0)
	var tower = c.garden.spawn("bell",point+Vector2(40,0),false)
	var beetle = c._spawn("Hunter",point,"rootbreaker")
	beetle.origin = "wave"
	beetle.advance(0.01,c)
	assert(beetle.special.mark==tower.position and beetle.windup==0)
	beetle.advance(2.1,c)
	assert(beetle.windup>0)
	c.strike(beetle,10,false,tower.position)
	assert(beetle.life.current==95 and beetle.windup>0)
	assert(beetle.push==Vector2.ZERO and beetle.hit_stop==0)
	c.strike(beetle,8)
	assert(beetle.life.current==81 and beetle.windup==0 and beetle.special.distract==3)
	assert(c.Hunter.hunt(beetle,c,0.25,c.player)==c.player)
	assert(beetle.push.length()>0)
	print("PASS marked plant, front armor, rear interruption, peel")
	c.strike(beetle,500)
	beetle = c._spawn("Biter",point,"rootbreaker")
	beetle.origin = "wave"
	beetle.advance(0.01,c)
	beetle.advance(2.1,c)
	var health: float = tower.hp
	for i in 13:
		c.garden.hurt_foe(beetle,c.garden.Atlas.BELL_DAMAGE,tower.position,tower)
		beetle.advance(0.1,c)
	assert(beetle.position==point and tower.hp<health)
	print("PASS Rootbreaker bites through repeated Storm Bell hits")
	c.garden.remove(tower)
	c.strike(beetle,500)
	var pack := []
	for i in 5:
		var unit = c._spawn("Test"+str(i),point+Vector2(i*20,0),"briar")
		unit.origin = "wave"
		unit.alerted = true
		pack.append(unit)
	c.tactics.tick(c,1)
	assert(pack[2].lane==2)
	assert(c.tactics.permit(pack[0],c.player,c))
	assert(not c.tactics.permit(pack[1],c.player,c))
	c.tactics.tick(c,0.36)
	assert(not c.tactics.permit(pack[2],c.player,c))
	assert(c.tactics.permit(pack[1],c.player,c))
	print("PASS approach order and stagger")
	var waves = world.get_node("Waves")
	var moth = c._spawn("Moth",point,"lantern_moth")
	var piper = c._spawn("Piper",point+Vector2.DOWN*50,"piper")
	var gardener = c._spawn("Thorns",point,"gardener")
	for unit in [piper,moth,gardener]:
		unit.origin = "wave"
		unit.alerted = true
	moth.target = c.player.position
	c.Hunter.finish(moth,c)
	c.night_garden.tick(c,0.1)
	assert(c.player.pollen)
	c.night_garden.tick(c,3)
	assert(not c.player.pollen)
	piper.begin_attack(c.player.position)
	c.Hunter.start(piper,c)
	assert(piper.special.escort!="")
	c.Hunter.finish(piper,c)
	assert(c.get_node(piper.special.escort).flank_left==4)
	c.strike(piper,1)
	assert(piper.windup==0)
	print("PASS pollen and interrupted Piper")
	c.player.position = point-Vector2(85,0)
	gardener.special.bloom = 0.0
	assert(c.Hunter.advance(gardener,c,0.01) and not gardener.special.buds.is_empty())
	c.night_garden.cut(c,gardener.special.buds[0])
	gardener.special.buds.assign([point+Vector2(0,100)])
	gardener.special.vertical = false
	c.night_garden.tick(c,1.6)
	assert(c.night_garden.walls.size()==1)
	c.night_garden.tick(c,4.0)
	assert(c.night_garden.walls.is_empty())
	print("PASS destructible buds and temporary hedge")
	waves.begin(9)
	gardener.life.current = 101
	waves.dawn()
	assert(waves.scouting.has("hunt") and gardener.life.current==101 and gardener.origin=="hunt")
	waves.scout(10)
	assert("gardener" not in waves.lineup(12,2))
	c.player.position = waves.scouting.point
	waves.scout(10)
	assert(waves.scouting.done)
	waves.begin(10)
	waves.announce()
	waves.launch()
	var cost := 0
	for kind in waves.pending:
		cost += c.Hunter.COST.get(kind,1)
	assert(cost==waves.rules.strength(10,0)-1)
	var journal = world.get_node("Journal")
	c.survival.day = 10
	c.survival.night = true
	c.survival.elapsed = 20.0
	var snapshot: Dictionary = journal.snapshot()
	assert(journal.check.valid(snapshot))
	journal.restore(snapshot)
	gardener = c.get_node("Thorns")
	assert(gardener.origin=="hunt" and gardener.life.current==101 and waves.scouting.has("hunt"))
	c.strike(gardener,500)
	assert(not waves.scouting.has("hunt"))
	assert(c.field.drops.values().any(func(drop): return drop.item.id=="night_seed"))
	print("PASS hunt persists once, scouting removes escort, Night Seed drops")
	var field = c.field
	const Pack = preload("res://scripts/pack.gd")
	for recipe in field.crafting.RECIPES:
		if recipe.output not in ["watch_bell","raid_lure"]:
			continue
		for id in recipe.costs:
			field.bag.insert(Pack.make(id,recipe.costs[id]))
		field.crafting.observe(field.bag)
		assert(field.crafting.transact(recipe,field.bag,Pack.new(),["Workbench"],0,true)=="")
		assert(field.bag.total(recipe.output)==1)
	for i in field.bag.slots.size():
		if field.bag.slots[i].get("id")=="raid_lure":
			field.selected = i
			break
	c.player.position = point
	field.eat()
	assert(waves.scouting.lure==point and field.bag.total("raid_lure")==0)
	assert(journal.check.valid(journal.snapshot()))
	c.survival.elapsed += 10.1
	waves.tick(0)
	assert(not waves.scouting.has("lure"))
	c.survival.night = false
	waves.tick(0)
	c.survival.elapsed = c.survival.duration()-10
	waves.scouting.done = false
	assert(waves.banner().contains("Tonight"))
	assert(waves.portraits().size()==3 and not waves.banner().contains("Rootbreaker"))
	waves.begin(6)
	waves.launched = 2
	waves.sectors.assign([0])
	assert(waves.portraits()==["rootbreaker","lantern_moth"] and not waves.banner().contains("Moth"))
	var hud = world.get_node("Overlay/HUD")
	var sight = c._spawn("SightTest",c.get_global_transform_with_canvas().affine_inverse()*(hud.size/2),"lantern_moth")
	field.learned.erase("seen_lantern_moth")
	sight.visible = false
	hud.observe_raiders()
	assert(not field.learned.has("seen_lantern_moth"))
	sight.visible = true
	hud.observe_raiders()
	assert(field.learned.has("seen_lantern_moth"))
	print("PASS silhouette discovery and wave portraits")
	print("PASS trophy recipes, Dusk Bell forecast and ten-second lure")
	quit()
