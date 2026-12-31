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

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var book := Book.new()
	for kind in Atlas.FLORA:
		var plant: Array = Atlas.FLORA[kind]
		var part: String = Atlas.FAUNA[plant[3]][1]
		var bag := Pack.new()
		bag.insert(Pack.make(plant[1],5))
		bag.insert(Pack.make("wing" if part=="husk" else "husk"))
		book.observe(bag)
		for recipe in Book.RECIPES:
			if recipe.output!=Atlas.hybrid(kind) or not recipe.costs.has(part):
				continue
			var before := bag.snapshot()
			check(not book.transact(recipe,bag,null,["Deconstructor"],0,true).is_empty() and before==bag.slots,"wrong partner rejected "+kind)
			check(recipe.costs=={plant[1]:5,part:3},"increased cost "+kind)
			bag.insert(Pack.make(part,3))
			book.observe(bag)
			check(book.transact(recipe,bag,null,["Deconstructor"],0,true).is_empty() and bag.total(recipe.output)==1,"combine "+kind)
	var world := preload("res://tests/fixture.gd").world()
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var g := world.get_node("Garden")
	var c := world.get_node("Combat")
	var p := world.get_node("Player")
	var s = world.get_node("Session").state
	var empty: Dictionary = g.party_snapshot()
	check(not g.summon("flint") and g.summon("balm") and g.summon("light_plant") and not g.summon("melon"),"capacity and invalid ally")
	s.health = 40
	s.night = true
	s.fuel = 0
	g.allies[0].hp = 25
	g.tend_party(1)
	check(s.health==40,"rose waits two seconds")
	g.tend_party(1)
	check(s.health==45 and g.allies[0].hp==32,"rose pulse and two seconds of lantern light")
	s.health = 42
	g.restore_party(empty)
	var lantern = g.add_pet("light_plant",p.position)
	var target = c._spawn("LanternTarget",p.position+Vector2(60,0))
	var hp: float = target.life.current
	lantern.hp -= 10
	var lamp_hp: float = lantern.hp
	lantern._physics_process(0.02)
	g.tend_party(1)
	check(g.in_light(p.position) and not g.in_light(p.position+Vector2(300,0)),"lantern provides local night light")
	check(target.life.current==hp and s.health==42 and lantern.hp==lamp_hp and lantern.focus=="","lantern neither attacks nor heals")
	c.enemies.erase(target)
	target.free()
	g.restore_party(empty)
	var shield = g.add_pet("loom",p.position)
	g.add_pet("loom",p.position)
	c.hurt_player(20)
	check(s.health==27,"protector reduction applies once")
	g.hit_allies(p.position,10,20,p)
	check(shield.hp==81,"protection covers party")
	g.restore_party(empty)
	var tank = g.add_pet("pumpkin",p.position)
	g.hit_allies(p.position,10,20,p)
	g.tend_party(20)
	check(tank.hp==180,"armor and immunity to darkness")
	s.fuel = 60
	s.night = false
	g.tend_party(1)
	check(tank.hp==181,"regeneration in light")
	g.hit_allies(p.position,10,400,p)
	check(g.allies.is_empty() and g.summon("melon"),"death frees capacity")
	var archer = g.allies[0]
	archer.position = Vector2(760,480)
	var foe: CharacterBody2D = c._spawn("Target",Vector2(900,480))
	press(KEY_J)
	check(g.order==1 and archer.guard==p.position,"guard anchors")
	press(KEY_J)
	archer._physics_process(0.016)
	check(g.order==2 and foe.life.current==48,"passive holds fire")
	press(KEY_J)
	archer._physics_process(0.016)
	check(g.order==0 and foe.life.current==41,"follow and ranged attack")
	c.remove_child(foe)
	c.enemies.erase(foe)
	foe.queue_free()
	p.position = Vector2(960,480)
	archer.position = Vector2(610,480)
	for y in [440,480,520]:
		g.spawn("pumpkin",Vector2(800,y),false)
	var detour := 0.0
	var jump := 0.0
	for i in 180:
		var last: Vector2 = archer.position
		await physics_frame
		detour = maxf(detour,absf(archer.position.y-480))
		jump = maxf(jump,last.distance_to(archer.position))
	print("route ",archer.position," deviation ",detour," step ",jump)
	check(detour>55 and jump<5 and archer.position.x>830 and archer.position.distance_to(p.position)<120,"goes around wall without teleport")
	var start: Vector2 = archer.position
	var drift := 0.0
	var farthest := 0.0
	for i in 135:
		await physics_frame
		drift = maxf(drift,archer.position.distance_to(start))
		farthest = maxf(farthest,archer.position.distance_to(p.position))
	check(drift>22 and farthest<=120,"idle ally roams within player leash")
	var attacker: CharacterBody2D = c._spawn("Pressure",archer.position+Vector2(24,0))
	c.set_physics_process(false)
	archer.cooldown = 0
	for i in 25:
		await physics_frame
	check(archer.position.distance_to(attacker.position)>54 and attacker.life.current<48,"archer retreats while shooting")
	c.enemies.erase(attacker)
	attacker.free()
	press(KEY_J)
	p.position = Vector2(1300,480)
	for i in 35:
		await physics_frame
	check(archer.position.distance_to(archer.guard)<80,"stays on guard")
	g.restore_party(empty)
	check(g.order==0,"back to follow for melee check")
	p.position = Vector2(900,480)
	for kind in ["pumpkin","burr","coal"]:
		g.restore_party(empty)
		var brawler = g.add_pet(kind,p.position)
		if kind!="pumpkin":
			brawler.cooldown = 5.0
		var enemy: CharacterBody2D = c._spawn("MeleeTarget_"+kind,p.position+Vector2(130,0))
		var start_gap: float = brawler.position.distance_to(enemy.position)
		for i in 45:
			brawler._physics_process(1.0/60)
		var end_gap: float = brawler.position.distance_to(enemy.position)
		if kind=="burr":
			check(brawler.position.distance_to(p.position)<75 and brawler.focus=="","Spine Hound stays near player on cooldown")
			brawler.position = p.position
			brawler.cooldown = 0
			for i in 26:
				brawler._physics_process(1.0/60)
			check(enemy.stunned>0 and brawler.cooldown>9 and brawler.focus=="","Spine Hound dashes, stuns and disengages")
		else:
			check(end_gap<start_gap and end_gap<=42.0,kind+" closes into melee range instead of kiting")
		if kind=="pumpkin":
			check(enemy.life.current<48,"shellback attacks in melee")
		c.enemies.erase(enemy)
		enemy.free()
	var stag := c.get_node("stag") as CharacterBody2D
	var stag_hp: float = stag.life.current
	# Isolate the arena boundary from other targets near the new eastern gate.
	for plant in g.plants.duplicate():
		if plant.wild and plant.position.distance_to(stag.home)<650:
			g.remove(plant)
	for other_actor in c.enemies.duplicate():
		if other_actor!=stag and other_actor.position.distance_to(stag.home)<650:
			c.enemies.erase(other_actor)
			other_actor.free()
	var outside: Vector2 = stag.home+Vector2(530,0)
	p.position = outside
	stag.position = stag.home+Vector2(200,0)
	for kind in ["melon","pumpkin","bell"]:
		g.restore_party(empty)
		var ally = g.add_pet(kind,stag.position+Vector2(30,0))
		ally.focus = str(stag.name)
		ally.cooldown = 0.0
		ally._physics_process(0.016)
		if kind=="pumpkin":
			ally.slam()
		check(ally.focus=="" and stag.life.current==stag_hp,kind+" does not attack boss while player is outside arena")
	var bridge_foe: CharacterBody2D = c._spawn("ChainBridge",stag.position+Vector2(50,0))
	g.restore_party(empty)
	var finch = g.add_pet("bell",bridge_foe.position+Vector2(20,0))
	finch.cooldown = 0.0
	finch.chain(bridge_foe)
	check(stag.life.current==stag_hp,"chain lightning skips boss while player is outside arena")
	c.enemies.erase(bridge_foe)
	bridge_foe.free()
	g.restore_party(empty)
	p.position = stag.home+Vector2(280,0)
	var active_archer = g.add_pet("melon",stag.position+Vector2(60,0))
	active_archer.cooldown = 0.0
	active_archer._physics_process(0.016)
	check(stag.life.current<stag_hp,"ally attacks boss once player is inside arena")
	g.restore_party(empty)
	var hound = g.add_pet("burr",stag.position+Vector2(20,0))
	hound._physics_process(0.016)
	check(stag.stunned==1.0 and stag.boss.room.state.get("bell_stun",false),"Spine Hound stuns boss for one second")
	world.free()
	quit(int(failed))
