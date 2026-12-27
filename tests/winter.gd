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
	# Drive the full windup at the normal physics rate, including the tiny release frame.
	h.fighting(maw,arena,2.0)
	h.sync(arena)
	hero.position = maw.home+Vector2.LEFT*220
	hero.stun_time = 0
	hero.shield_time = 0
	hero.dash_left = 0
	health.health = 100
	maw.boss.pending = "charge"
	var start: Vector2 = maw.position
	for frame in 40:
		maw.advance(1.0/60,arena)
	check(maw.position.distance_to(start)<1,"charge waits for the full windup")
	for frame in 36:
		maw.advance(1.0/60,arena)
	var trail: Array = maw.boss.trail
	check(start.x-maw.position.x>230,"charge crosses the player's position at 60 Hz")
	check(trail.size()>=5 and trail.front().distance_to(trail.back())>180,"falling fire spans the charge lane")
	check(hero.stun_time>0,"charge stuns on contact")
	hero.position = start+Vector2.LEFT*480
	for frame in 65:
		maw.advance(1.0/60,arena)
	check(start.x-maw.position.x>450 and Atlas.inside(maw,maw.position),"charge reaches the opposite rim")
	maw.boss.move = ""
	arena.strike(maw,maw.life.maximum*0.5)
	var room = maw.boss.room
	room.tick(maw,arena,0.01)
	var pair = arena.volcanoes()
	check(pair.size()==2,"half health summons two ancestors")
	room.tick(maw,arena,1.5)
	room.tick(maw,arena,0.1)
	check(pair[0].pos!=pair[0].base and pair[1].pos!=pair[1].base,"ancestors charge")
	hero.position = pair[0].base
	health.health = 100
	hero.shield_time = 0
	room.tick_fire([hero],arena,0.01)
	room.tick_fire([hero],arena,0.25)
	check(health.health==96,"trail first tick and cooldown")
	room.tick_fire([hero],arena,0.26)
	check(health.health==92,"trail repeats")
	arena.hit_volcano(pair[0].base,100,hero.position)
	check(not pair[0].has("fire") and not pair[1].fire.is_empty(),"only linked trail clears")
	room.tick_fire([],arena,14.47)
	check(not pair[1].fire.is_empty(),"fire persists until fifteen seconds")
	room.tick_fire([],arena,0.02)
	check(pair[1].fire.is_empty(),"fire expires at fifteen seconds")
	check(pair[0].hp==0 and pair[1].hp==100,"only linked ghost disappears")
	arena.hit_volcano(pair[1].base,20,hero.position)
	maw.life.current = maw.life.maximum*0.26
	room.tick(maw,arena,0.01)
	check(pair.size()==2,"second pair waits until quarter health")
	maw.life.current = maw.life.maximum*0.25
	room.tick(maw,arena,0.01)
	check(pair.size()==4 and pair[1].hp==80 and pair[2].base!=pair[0].base and pair[3].hp==100,"quarter health adds two and preserves survivors")
	arena.hit_volcano(pair[1].base,100,hero.position)
	arena.hit_volcano(pair[2].base,100,hero.position)
	arena.hit_volcano(pair[3].base,100,hero.position)
	room.tick(maw,arena,1.6)
	room.tick(maw,arena,0.2)
	check(pair.size()==4 and pair.all(func(g): return g.hp==0),"no resummons")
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
