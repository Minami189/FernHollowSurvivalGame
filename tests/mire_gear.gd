extends SceneTree

const Pack = preload("res://scripts/pack.gd")
const Atlas = preload("res://scripts/atlas.gd")
var failed := false

func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	failed = failed or not ok

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world()
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var p = world.get_node("Player")
	var f = world.get_node("Foraging")
	var c = world.get_node("Combat")
	var g = world.get_node("Garden")
	var journal = world.get_node("Journal")
	var waters = world.get_node("Waters")
	var art := preload("res://scripts/botanical_art.gd")
	for species in Atlas.TRACKABLE:
		if species in Atlas.BOSSES or species=="axolotl":
			continue
		var den: String = "den_"+species
		check(art.SHAPES.has(den) and art.sprite(den).get_width()>=24,"den art "+species)
	for species in ["mottle","skipper","leech","axolotl"]:
		check(art.sprite(species).get_size()==art.sprite(species+"_cursed").get_size(),"cursed sprite "+species)
	var wet := 0
	var total := 0
	for y in range(-8000,6400,48):
		for x in range(-3900,int(Atlas.bank(0,y)),48):
			total+=1
			var pos := Vector2(x,y)
			if Atlas.flooded(pos) or waters.touches_water(pos):
				wet+=1
	var share := float(wet)/total
	check(absf(share-0.60)<0.015,"swamp coverage "+str(share))
	for id in ["wood","vine","berries","stone"]:
		check(f.sites.values().any(func(s): return s.id==id and Atlas.flooded(s.pos)),"wet "+id)
	check(g.plants.any(func(s): return s.wild and Atlas.flooded(s.position)),"water plants")
	var pet = g.add_pet("light_plant",p.position)
	g.ride(pet)
	p.advance(.01,Vector2.RIGHT,Vector2.RIGHT,false)
	check(is_equal_approx(p.velocity.length(),p.settings.walk_speed*1.1) and g.in_light(p.position),"mounted speed and light")
	var follower = g.add_pet("burr",p.position+Vector2.RIGHT*45)
	follower.travel(follower.position+Vector2.RIGHT*35,1.0/60,100.0)
	check(is_equal_approx(follower.velocity.length(),110.0),"mounted companion gains 10 percent speed")
	g.ride(null)
	follower.travel(follower.position+Vector2.RIGHT*35,1.0/60,100.0)
	check(is_equal_approx(follower.velocity.length(),100.0),"dismount restores companion speed")
	g.ride(pet)
	var saved = journal.snapshot()
	check(journal.check.valid(saved),"mounted save valid")
	g.restore_party(saved.field.party)
	check(p.riding and g.mount==g.allies[0],"mount restored")
	g.hit_ally(g.mount,5000)
	check(not p.riding,"imp death dismounts")
	var old = saved.life.duplicate(true)
	old.items.resize(20)
	journal.store.expand_pack({"life":old})
	check(old.items.size()==26 and old.items[25].is_empty(),"pack upgrade")
	for id in ["sling","thornburst","splinter","ice_blaster","frost_cell","flare_gun"]:
		var bag := Pack.new()
		var recipe = f.Crafting.RECIPES.filter(func(r): return r.output==id and not r.refill)[0]
		for cost in recipe.costs:
			bag.insert(Pack.make(cost,recipe.costs[cost]))
		f.crafting.observe(bag)
		check(f.crafting.transact(recipe,bag,null,["Workbench"],0,true)=="" and bag.total(id)==1,"craft "+id)
		if id=="frost_cell":
			continue
		f.selected = 0
		f.bag.slots[0] = Pack.make(id)
		var slot: Dictionary = f.bag.slots[0]
		var ammo: int = slot.ammo
		c.spores.clear()
		c.recovery = 0
		p.aim = Vector2.RIGHT
		if id=="ice_blaster":
			c.requested = true
			c._physics_process(0.01)
			check(c.charge>0 and slot.ammo==ammo,"charge waits for release")
			c.charge = c.CHARGE_TIME
			c._physics_process(0.01)
			check(c.spores.size()==1 and c.spores[0].power==36.0,"max charged release")
			c.spores[0].left = 1
			c._physics_process(0.01)
			check(c.spores.size()==10,"ice splits")
			c.spores.clear()
			var target = c._spawn("ShardDummy",p.position+Vector2(90,0),"frost_maw")
			var before: float = target.life.current
			c.shatter({"split":true,"direction":Vector2.RIGHT,"item":Pack.CATALOG[id],"weapon":slot.serial},target.position,target.get_rid())
			c._physics_process(.01)
			check(target.life.current==before and c.spores.size()==10,"shards clear initial enemy")
		elif id=="flare_gun":
			var dummy = c._spawn("FlameDummy",p.position+Vector2(90,0))
			var hp: float = dummy.life.current
			c.attack()
			check(ammo==50 and c.recovery==0.5 and dummy.life.current==hp-10,"flame tick")
		else:
			c.attack()
			if id=="sling":
				check(c.spores[0].power==Pack.CATALOG.sword.damage and c.recovery==Pack.CATALOG.sword.interval,"sling matches sword")
			elif id=="thornburst":
				check(ammo==2 and c.spores.size()==9 and c.spores[4].direction==p.aim and c.spores[0].power==6,"nine centered barbs")
			else:
				check(c.spores.size()==7 and c.spores[0].direction.y<c.spores[6].direction.y,"splinter spread")
		check(slot.ammo==ammo-1,"single ammo "+id)
		slot.ammo = 0
		var material: String = {"thornburst":"barb","sling":"stone","ice_blaster":"frost_cell","splinter":"wood","flare_gun":"fire_gill"}[id]
		f.bag.slots[25] = Pack.make(material,4 if id=="sling" else 1)
		var event := InputEventKey.new()
		event.keycode = KEY_R
		event.physical_keycode = KEY_R
		event.pressed = true
		root.push_input(event,true)
		f.advance_use(1.6)
		check(slot.ammo>0 and f.bag.slots[25].is_empty(),"reload last backpack slot "+id)
	quit(1 if failed else 0)
