extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world()
	# Keep random resource colliders out of the fixed attack lane.
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	var c = world.get_node("Combat")
	var g = c.garden
	var p = c.player
	var point := Vector2(1030,480)
	p.position = point-Vector2(230,0)
	var foe = c._spawn("Fighter",point)
	var tower = g.spawn("bell",point+Vector2(30,0),false)
	var pet = g.add_pet("melon",point-Vector2(25,0))
	assert(g.visible_target(foe,tower) and g.visible_target(tower,foe),"Fixture needs a clear line of attack in both directions")
	g.defend(tower,0.01)
	g.defend(tower,1.0)
	assert(foe.attacker==tower)
	g.hurt_foe(foe,1,pet.position,pet)
	assert(foe.combat_target(c)==tower)
	foe.hit_stop = 0
	foe.advance(0.01,c)
	assert(foe.target==tower.position and foe.windup>0)
	foe.advance(1,c)
	assert(tower.hp<tower.maximum)
	c.strike(foe,1)
	assert(foe.combat_target(c)==p)
	var tank = g.add_pet("pumpkin",point+Vector2(0,40))
	assert(foe.combat_target(c)==tank)
	g.order = 2
	assert(foe.combat_target(c)==p)
	var other = c._spawn("Second",point)
	g.hurt_foe(other,1,pet.position,pet)
	c.strike(foe,1)
	assert(other.combat_target(c)==pet)
	p.position = point-Vector2(90,0)
	assert(other.combat_target(c)==p)
	p.position = point-Vector2(230,0)
	assert(other.combat_target(c)==p)
	var third = c._spawn("Third",point)
	g.hurt_foe(third,1,pet.position,pet)
	g.hit_ally(pet,1000)
	g.hurt_foe(third,1,tower.position,tower)
	assert(third.combat_target(c)==tower)
	print("PASS first attacker, retaliation, taunt, proximity, nearby alerts and dead target replacement")
	quit()
