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
		var part: String = Atlas.FAUNA[plant[3]][2]
		var bag := Pack.new()
		bag.insert(Pack.make(plant[1],2))
		bag.insert(Pack.make("quill" if part=="core" else "core"))
		book.observe(bag)
		for recipe in Book.RECIPES:
			if recipe.output!=Atlas.hybrid(kind) or not recipe.costs.has(part):
				continue
			var before := bag.snapshot()
			check(not book.transact(recipe,bag,null,["Deconstructor"],0,true).is_empty() and before==bag.slots,"wrong partner rejected "+kind)
			bag.insert(Pack.make(part))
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
	check(s.health==45 and g.allies[0].hp==30,"rose pulse heals five in darkness")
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
	check(shield.hp==33,"protection covers party")
	g.restore_party(empty)
	var tank = g.add_pet("pumpkin",p.position)
	g.hit_allies(p.position,10,20,p)
	g.tend_party(20)
	check(tank.hp==84,"armor and immunity to darkness")
	s.fuel = 60
	s.night = false
	g.tend_party(1)
	check(tank.hp==85,"regeneration in light")
	g.hit_allies(p.position,10,300,p)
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
	check(g.order==0 and foe.life.current==40,"follow and ranged attack")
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
	world.free()
	quit(int(failed))
