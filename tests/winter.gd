extends SceneTree

const Atlas = preload("res://scripts/atlas.gd")
const Guardian = preload("res://scripts/guardian.gd")
var failed := false
var growls := 0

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
	for node in world.find_children("*","Node",true,false):
		node.set_physics_process(false)
		node.set_process(false)
	var hero := world.get_node("Player") as CharacterBody2D
	var arena := world.get_node("Combat")
	var health = arena.survival
	var h = arena.halls
	var weather = arena.weather
	var journal = world.get_node("Journal")
	var stag = arena.get_node("stag")
	var queen = arena.get_node("queen")
	var maw = arena.get_node("maw")
	hero.position = Atlas.LAIRS[1]
	check(hero.test_move(hero.transform,Vector2.DOWN*100),"ice chasm blocks walking off shelf")
	check(not hero.test_move(hero.transform,Vector2.UP*36),"ladder surface landing clear")
	health.elapsed = 151
	weather.tick(arena,9.99)
	check(weather.snow and hero.frost_slow and weather.stacks==0,"storm starts with slowdown only")
	weather.tick(arena,0.01)
	check(weather.stacks==1,"ten seconds per stack")
	var fire = world.get_node("Garden").spawn("fire_kit",hero.position+Vector2.RIGHT*90,false)
	fire.fuel = 40
	weather.tick(arena,10)
	check(weather.stacks==0 and weather.exposed==0,"campfire clears exposure")
	fire.fuel = 0
	for i in 3:
		weather.tick(arena,10)
	check(weather.stacks==3 and health.health==80 and hero.immobilized,"blizzard freeze")
	hero.advance(1.1,Vector2.RIGHT,Vector2.RIGHT,true)
	check(hero.position==Atlas.LAIRS[1],"frozen hero cannot dash")
	weather.tick(arena,1.2)
	hero.advance(0.11,Vector2.ZERO,Vector2.RIGHT,false)
	check(weather.stacks==0 and not hero.immobilized,"thaw after 1.2 seconds")
	check(h.travel(arena) and Atlas.in_cave(hero.position),"descend ladder")
	weather.tick(arena,1)
	check(not weather.snow and not hero.frost_slow,"no blizzard in cave")
	check(h.travel(arena) and not Atlas.in_cave(hero.position),"climb out")
	check(not world.get_node("Waters").touches_water(hero.position,16),"return lands on dry shelf")
	check(h.travel(arena),"descend again")
	check(queen.position==Atlas.CAVE+Atlas.RIME_REST,"Rimefang sleeps at back of cave")
	hero.position = queen.position+Vector2.DOWN*164
	h.fighting(queen,arena,0.1)
	h.sync(arena)
	weather.tick(arena,0.1)
	check(h.sealing and hero.immobilized and h.focus==queen,"entrance locks movement")
	var dawn: Dictionary = journal.snapshot()
	check(journal.check.valid(dawn),"cave save with intro")
	await physics_frame
	check(hero.test_move(Transform2D(0,hero.position),Vector2.DOWN*860),"gate blocks exit")
	check(hero.test_move(Transform2D(0,Atlas.RETURN_LADDER),Vector2.UP*900),"gate blocks entry")
	h.fighting(queen,arena,2)
	h.sync(arena)
	weather.tick(arena,0.1)
	check(not hero.immobilized and h.ice==1,"fight resumes behind gate")
	health.health = 100
	for i in 2:
		arena.boss_hit(hero,10,queen.home,Atlas.FAUNA.queen[0],"frost")
	weather.tick(arena,0.01)
	check(weather.stacks==2 and hero.frost_slow and health.health==80,"two hits slow")
	arena.boss_hit(hero,25,queen.home,Atlas.FAUNA.queen[0],"claw")
	check(health.health==35 and hero.immobilized,"third strike freezes")
	health.health = 0
	h.fighting(queen,arena,0.1)
	h.sync(arena)
	check(h.ice==0 and h.focus==null,"ice gate reopens on wipe")
	health.health = 100
	hero.position = stag.home+Vector2.RIGHT*240
	h.fighting(stag,arena,0.01)
	check(not stag.alerted,"Puppy sleeps until approached")
	arena.strike(stag,1)
	h.sync(arena)
	check(h.growth>0 and h.focus==stag,"ranged damage wakes puppy")
	await physics_frame
	for i in 24:
		check(hero.test_move(Transform2D(0,stag.home),Vector2.RIGHT.rotated(i*TAU/24)*520),"bloom wall %d"%i)
	health.health = 0
	h.fighting(stag,arena,0.01)
	h.sync(arena)
	check(h.growth==0 and h.focus==null,"flowers reopen on wipe")
	health.health = 100
	check(stag.position==stag.home+Atlas.PUPPY_REST,"puppy rests on the giant pad after wipe")
	hero.position = stag.position+Vector2.DOWN*120
	h.fighting(stag,arena,0.1)
	h.sync(arena)
	check(h.growth>0,"proximity wakes puppy")
	arena.strike(stag,50000)
	h.sync(arena)
	check(h.growth==0 and h.focus==null,"victory opens wall")
	hero.position = maw.home+Vector2.DOWN*135
	h.fighting(maw,arena,0.1)
	h.sync(arena)
	check(h.focus==maw and maw.boss.room.state.intro>0,"Pyretusk entrance")
	check(h.caldera.collision_layer==1 and hero.test_move(hero.transform,Vector2.LEFT*650),"fire pits seal the west gate")
	hero.position = Vector2.ZERO
	h.fighting(maw,arena,0.1)
	h.sync(arena)
	check(h.caldera.collision_layer==0 and h.heat==0,"fire pits recede on wipe")
	hero.position = maw.home+Vector2.DOWN*135
	h.fighting(maw,arena,0.1)
	h.sync(arena)
	arena.strike(maw,50000)
	h.sync(arena)
	check(h.caldera.collision_layer==0 and h.heat==0,"fire pits recede on victory")
	journal.restore(dawn)
	h.rollback(arena)
	check(hero.position==Atlas.RETURN_LADDER and not h.sealing and h.ice==0 and h.focus==null,"mid-fight dawn rollback reopens cave")
	world.queue_free()
	await process_frame
	quit(1 if failed else 0)
