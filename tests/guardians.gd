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
	arena.attacked.connect(func(cue: String) -> void:
		if cue=="growl":
			growls += 1
	)
	check(world.get_node("Effects").voices.growl.stream.get_length()>1,"growl stream loaded")
	hero.position = Atlas.LAIRS[0]+Vector2.DOWN*95
	hero.advance(1.0/60,Vector2.RIGHT,Vector2.RIGHT,false)
	check(is_equal_approx(hero.velocity.x,153.0),"wading speed")
	check(not hero.test_move(hero.transform,Vector2.LEFT*162),"walk across shallows")
	hero.position = Vector2(800,480)
	hero.advance(1.0/60,Vector2.RIGHT,Vector2.RIGHT,false)
	check(is_equal_approx(hero.velocity.x,170.0),"dry land speed")
	for kind in Atlas.FAUNA:
		var probe: CharacterBody2D = arena._spawn("FloorTest"+kind,hero.position+Vector2.RIGHT*100,kind)
		check(probe.stats.speed>=hero.settings.walk_speed*0.85 and probe.stats.roam_speed>=hero.settings.walk_speed*0.85,"speed floor "+kind)
		arena.enemies.erase(probe)
		probe.free()
	for id in Atlas.BOSSES:
		var actor := arena.get_node(id) as CharacterBody2D
		var b: Guardian = actor.boss
		check(actor.get_node("Shape").scale==Vector2.ONE*1.5,"larger body "+id)
		actor.push = Vector2.ZERO
		arena.strike(actor,1)
		check(actor.push==Vector2.ZERO,"bosses cannot be knocked back "+id)
		actor.life.current = actor.stats.health
		actor.hit_stop = 0.0
		actor.flash = 0.0
		check(actor.stats.speed>=hero.settings.walk_speed*0.85,"walk floor "+id)
		if id=="queen":
			b.pending = "claw"
			hero.position = actor.position+Vector2.LEFT*210
			actor.advance(1.0/60,arena)
			check(b.room.state.flight==0 and actor.velocity.x<0,"Rimefang walks close")
			hero.position = actor.position+Vector2.DOWN*360
			actor.advance(1.0/60,arena)
			check(b.room.state.flight>0 and actor.velocity.is_zero_approx(),"Rimefang jumps far")
			b.room.tick(actor,arena,0.45)
			check(b.room.state.flight==0 and is_equal_approx(actor.rest,0.17),"landing recovery")
		b.rng.seed = 147
		var rate := 0.5 if id=="queen" else 1.25
		var normal := 0
		var doubles := 0
		var invalid := 0
		var counts := {}
		for sample in 10000:
			b.cooldowns.clear() # Measure the distribution with all moves ready.
			b.start(actor,actor.home+Vector2.LEFT*80)
			counts[b.move] = counts.get(b.move,0)+1
			if b.move in Guardian.NORMAL:
				normal += 1
				doubles += int(b.double_ready)
			elif b.double_ready:
				invalid += 1
			b.volleys.clear()
			b.finish(actor)
		check(normal>(3000 if id=="queen" else 5000) and counts.size()==Guardian.WEIGHTS[id].size(),"weighted moves "+id+" "+str(counts))
		check(invalid==0 and absf(float(doubles)/normal-(0.10 if id=="stag" else 0.0))<0.025,"normal double chance "+id+" "+str(doubles)+"/"+str(normal))
		for move in Guardian.WEIGHTS[id]:
			var base_rate := Guardian.attack_rate(id)
			rate = base_rate*(1.2 if id=="queen" else 1.0)*(1.56 if move=="claw" else 2.0 if move=="screech" else 1.0)
			b.cooldowns.clear()
			b.room = Guardian.Events.new()
			b.pending = move
			actor.position = actor.home
			b.volleys.clear() # Isolate each attack when skipping recovery.
			actor.rest = 0
			actor.alerted = true
			hero.position = actor.position+Vector2.LEFT*68
			hero.stun_time = 0
			hero.slow_time = 0
			health.health = 100
			actor.advance(0.016,arena)
			check(b.move==move and b.elapsed<0,"windup "+move)
			if b.move=="":
				continue
			b.double_ready = false
			var timing: Array = Guardian.MOVES[move]
			if move=="gurgle":
				check(b.contains(actor.position,actor.position+Vector2(-305,106)) and not b.contains(actor.position,actor.position+Vector2(-90,50)),"bubble cone widens")
				check(not b.contains(actor.position,actor.position+Vector2(-361,0)),"bubble range")
			if move=="bite":
				check(b.contains(actor.position,actor.position+Vector2.LEFT*183) and not b.contains(actor.position,hero.position+Vector2.DOWN*45),"bite lane")
			if move=="screech":
				check(b.contains(actor.home+Vector2.RIGHT*530,actor.home+Vector2.LEFT*530),"wall to wall screech")
				check(b.contains(actor.position,actor.position+Vector2(-230,86)) and not b.contains(actor.position,actor.position+Vector2(-75,86)),"cone widens")
			if move=="charge":
				actor.advance(0.54,arena)
				check(not b.aim_locked(id),"charge still tracking with 110 ms left")
				hero.position = actor.position+Vector2.UP*68
				actor.advance(0.01,arena)
				var endpoint := b.aim
				check(b.aim_locked(id) and b.direction==Vector2.UP and endpoint.y<actor.position.y-300,"charge tracks to rim until 100 ms left")
				hero.position = actor.position+Vector2.LEFT*68
				actor.advance(0.09,arena)
				check(b.aim==endpoint and b.direction==Vector2.UP,"late dodge leaves charge lane locked")
			elif move in ["gurgle","screech"]:
				hero.position = actor.position+Vector2(75,14)
				actor.advance(-b.elapsed/rate-0.50,arena)
				var mark: Vector2 = hero.position
				var locked_heading := b.direction
				check(b.aim==mark and b.direction.x>0 and b.facing<0,"boss tracks without flipping during "+move)
				hero.position += Vector2.UP*100
				actor.advance(0.48,arena)
				check(b.aim==mark and b.direction==locked_heading,"final 500 ms locked "+move)
				hero.position = mark
			else:
				var locked_aim := b.aim
				var locked_dir := b.direction
				var saved_hero := hero.position
				hero.position = actor.position+Vector2(75,14)
				check(b.aim_locked(id),"telegraph locked at start "+move)
				actor.advance(0.05,arena)
				check(b.aim==locked_aim and b.direction==locked_dir,"telegraph does not follow "+move)
				hero.position = saved_hero
			var remaining := -b.elapsed/rate
			actor.advance(remaining-0.005,arena)
			check(b.elapsed<0,"still charging "+move)
			actor.advance(0.006,arena)
			check(b.elapsed>=0 and b.elapsed<0.002,"release timing "+move)
			if move=="eruption":
				check(b.windup()==1.5 and b.volleys.size()==1 and b.room.state.hazards.size()==7,"eruption opening salvo")
				var quake: Dictionary = b.room.state.hazards[0]
				check(Atlas.inside(actor,quake.points[0]) and quake.kind=="quake","quake in arena")
				hero.position = quake.points[0]
				b.room.tick_hazards(actor,arena,0.86)
				check(health.health==82,"quake damage")
				hero.position = actor.home+Vector2.LEFT*68
			if move=="caldera_stomp":
				check(b.room.state.hazards.size()==5 and is_equal_approx(b.room.state.hazards.back().left,3.55),"five rings reach rim in 3.55 seconds")
				var ring: Dictionary = b.room.state.hazards[0]
				var gap: Vector2 = Vector2.RIGHT.rotated(ring.angle)*ring.radius
				check(not Guardian.Events.overlaps(ring,actor.home+gap) and Guardian.Events.overlaps(ring,actor.home-gap),"stomp safe opening")
			if move=="inferno_call":
				check(absf(b.aim.distance_to(actor.position)-b.elapsed*170*0.99)<0.001,"tracking speed")
				hero.position = actor.home+Vector2.DOWN*60
			if move=="smack":
				check(b.volleys.size()==1 and b.volleys[0].origin==b.aim and b.volleys[0].rays.size()==16,"bubble ring at impact")
			if move=="claw":
				check(is_equal_approx(b.windup()/rate,0.75),"slash cast")
				check(b.volleys.size()==1 and b.volleys[0].rays[2].dot(b.direction)>0.99,"forward snow "+move)
			if move=="furball" or move=="charge":
				check(is_equal_approx(actor.velocity.length(),313.344 if move=="furball" else 405.0),"moving "+move)
				hero.position = actor.position+Vector2.DOWN*24
				var heading := b.direction
				actor.advance(0.0128,arena)
				if move=="charge":
					check(actor.velocity.y<0 and absf(heading.angle_to(b.direction))<=Guardian.CHARGE_TURN*0.0128+0.0001,"charge travels along locked heading")
					check(hero.stun_time>0.7 and b.room.state.hazards[0].kind=="fall","charge stun and falling embers")
					hero.position = actor.home+Vector2.RIGHT*150
					b.advance(actor,arena,0.05)
					check(absf(heading.angle_to(b.direction)-0.05*1.48*0.75)<0.0001,"charge steers at 75 percent turn rate")
				if move=="furball":
					check(absf(heading.angle_to(b.direction))<0.03 and hero.stun_time>0,"limited turn and stun")
					hero.advance(0.016,Vector2.ONE,Vector2.LEFT,true)
					check(hero.dash_left==0,"stun blocks dash")
			if move=="gurgle":
				check(health.health==health.life.maximum and b.volleys[0].rays.size()==5,"gurgle starts as moving bubbles")
				b.advance_volleys(actor,arena,0.31)
			if move not in ["ravage","inferno_call","caldera_stomp"]:
				check(health.health<health.life.maximum,"hits "+move)
			if move=="tusk":
				check(b.windup()==0.5,"half second tusk")
				check(b.contains(actor.home,actor.home+Vector2(-20,150)) and b.contains(actor.home,actor.home+Vector2(-240,0)) and not b.contains(actor.home,actor.home+Vector2(-180,112)),"reverse T hit area")
			if move=="tail":
				check(b.contains(actor.position,actor.position+Vector2.RIGHT*207) and not b.contains(actor.position,actor.position+Vector2.RIGHT*208),"tail radius 207.5")
				check(is_equal_approx(timing[0]/rate,0.6),"tail windup in real seconds")
				check(is_equal_approx(hero.recoil.length_squared()/102400.0,5.0),"fivefold stopping distance")
			if move=="claw":
				check(is_equal_approx(b.radius(),180.0),"claw reach")
				check(b.contains(actor.position,b.aim) and not b.contains(actor.position,b.aim-b.direction*48),"only outer slash arc hits")
			if move=="ravage":
				check(is_equal_approx(b.radius(),212.0),"Ravage reach")
				check(is_equal_approx(b.windup()/rate,1.5) and b.room.state.hazards.size()==10,"roar then ten swipes")
				check(health.health==100,"roar does no damage")
				var swipe: Dictionary = b.room.state.hazards[0]
				hero.position = swipe.points[0]
				arena.weather.stacks = 0
				check(swipe.duration==0.75 and Guardian.Events.overlaps(swipe,hero.position),"marked swipe")
				b.room.tick_hazards(actor,arena,0.75)
				check(health.health==75 and b.volleys.size()==1,"swipe damage and snow %s %s"%[health.health,b.volleys.size()])
			var snapshot := b.snapshot()
			b.restore(snapshot,actor)
			check(b.snapshot()==snapshot,"move state "+move)
			actor.get_node("View").queue_redraw()
			await process_frame
			var volleys := 1
			var seconds := b.elapsed/rate
			while b.move!="" and b.elapsed<timing[1]+0.2:
				actor.advance(1.0/60,arena)
				seconds += 1.0/60
				if move=="eruption" and not b.volleys.is_empty() and b.volleys.back().distance==0:
					volleys += 1
			check((move=="charge" and b.room.state.blocked) or absf(seconds-timing[1]/rate)<0.017,"active duration "+move)
			if move=="eruption":
				check(volleys==10 and timing[1]==5.0,"ten salvos across five seconds")
			if move=="inferno_call":
				check(timing[1]==5.0 and health.health<100,"flame tracks changed direction and burns")
			if move=="smack":
				check(not b.volleys.is_empty() and health.health==61,"one bubble hit at center and ring lasts into recovery")
			if move=="screech":
				check(health.health==40,"six screech hits and one icicle impact")
			check(b.move=="" and actor.rest>0 and (move=="charge" or absf(b.elapsed-timing[1])<0.021),"duration and recovery "+move)
			if id=="queen":
				check(actor.rest==0.17,"170 ms recovery "+move)
				actor.advance(0.16,arena)
				check(b.move=="" and is_equal_approx(actor.rest,0.01),"no early cast "+move)
			else:
				actor.advance(timing[2]/rate-0.01,arena)
				check(is_equal_approx(actor.rest,0.01*base_rate),"recovery speed "+move)
			if move=="claw":
				check(b.plan(actor) in ["ravage","tail","screech"],"skill after claw")
			elif move in Guardian.NORMAL and id=="stag":
				b.pending = move
				b.start(actor,hero.position)
				b.double_ready = true
				actor.rest = 0
				b.elapsed = timing[1]-0.001
				actor.advance(0.01,arena)
				check(actor.rest==0 and b.follow_up and b.move==move and is_equal_approx(b.elapsed,-0.375 if id=="stag" else -0.15),"quick double "+move)
				actor.advance(b.windup()/rate+0.001,arena)
				check(b.elapsed>=0 and not b.double_ready,"second strike "+move)
				actor.advance(timing[1]/rate,arena)
				check(b.move=="" and actor.rest>0,"no third strike "+move)
		actor.position = actor.home
		hero.position = actor.position+Vector2.LEFT*78
		b.start(actor,hero.position)
		hero.position = actor.home+Vector2.DOWN*385*Atlas.arena_scale(id)
		actor.advance(0.05,arena)
		check(b.move=="" and actor.collision_layer==4,"leaving cancels "+id)
		# Travel past melee range, gaps between shots, and damage capped per wave.
		var kind: String = {"stag":"bubble","queen":"snow","maw":"fireball"}[id]
		b.direction = Vector2.RIGHT
		for dodge in [true,false]:
			health.health = 100
			hero.position = actor.home+Vector2.RIGHT.rotated(0.18 if dodge else 0.0)*150
			b.launch(kind,actor.home)
			b.advance_volleys(actor,arena,0.1)
			check(is_equal_approx(b.volleys[0].distance,34.0 if kind=="snow" else Guardian.SHOTS[kind].speed*0.1*Guardian.attack_rate(id)),"projectile speed "+kind)
			for tick in 310:
				b.advance_volleys(actor,arena,1.0/60)
			check(b.volleys.is_empty(),"projectiles expire "+kind)
			check(health.health==(100 if dodge else 100-Guardian.SHOTS[kind].damage*(1.0 if kind=="snow" else 1.5)),"dodge "+kind if dodge else "ranged hit "+kind)
		hero.position = actor.home+Vector2.LEFT*100
		b.launch(kind,actor.home)
		arena.strike(actor,1,false,hero.position,true,true)
		actor.advance(0.1,arena)
		check(b.cast_name()=="Stunned" and is_equal_approx(actor.stunned,0.9) and b.volleys[0].distance>0,"bell stuns boss without pausing projectiles "+id)
		arena.strike(actor,1)
		actor.advance(0.9,arena)
		check(actor.stunned==0 and not b.room.state.has("bell_stun"),"bell expires after one second "+id)
		b.volleys.clear()
		actor.life.current = actor.life.maximum
		check_phase(actor,arena)
		check_cooldowns(actor,arena)
	check_rimefang_followup(arena)
	check_rooms(arena)
	world.queue_free()
	await process_frame
	quit(1 if failed else 0)


func check_rimefang_followup(arena: Node2D) -> void:
	var ice := arena.get_node("queen") as CharacterBody2D
	var b := Guardian.new()
	ice.boss = b
	ice.position = ice.home
	ice.rest = 0
	arena.player.position = ice.home+Vector2.RIGHT*110
	b.room.state.awake = true
	b.room.state.needs_skill = true
	b.cooldowns = {"tail":8.0,"ravage":16.0,"screech":21.0}
	ice.advance(0.016,arena)
	check(b.move=="snow_fan" and b.elapsed<0,"Rimefang casts when all non-roll skills are cooling down")
	if b.move=="snow_fan":
		var saved := b.snapshot()
		b.restore(saved,ice)
		check(b.snapshot()==saved,"snow fan saves during warning")
		ice.advance(0.74,arena)
		check(b.volleys.is_empty(),"snow fan respects windup")
		ice.advance(0.02,arena)
		check(b.volleys.size()==1 and b.volleys[0].rays.size()==5,"one five-shot fan")
		ice.advance(0.25,arena)
		check(b.move=="" and ice.rest==Guardian.ICE_RECOVERY and is_equal_approx(b.cooldowns.tail,8.0-0.016-0.74-0.02-0.25),"recovery and other cooldowns preserved")
		b.room.state.needs_skill = true
		b.cooldowns.erase("tail")
		check(b.plan(ice)=="tail","prefer a ready follow-up")
		arena.player.position = ice.home+Vector2.RIGHT*208
		ice.advance(0.18,arena)
		check(b.move.is_empty() and ice.velocity.x>0,"approach outside tail range")
		ice.position = ice.home
		arena.player.position = ice.home+Vector2.RIGHT*200
		ice.advance(0.016,arena)
		check(b.move=="tail" and b.elapsed<0 and b.radius()==Guardian.TAIL_RADIUS,"start Tail Whip at 200 units")
	ice.rest = 0

func check_rooms(arena: Node2D) -> void:
	var ice := arena.get_node("queen") as CharacterBody2D
	var hero := arena.player as CharacterBody2D
	ice.boss = Guardian.new()
	var b: Guardian = ice.boss
	b.rng.seed = 72
	ice.position = ice.home
	hero.position = ice.home+Vector2.LEFT*170
	b.room.state.awake = true
	b.room.state.intro = 0.0
	var start := ice.position+Vector2(-150,-66)
	var end := ice.position+Vector2(150,-66)
	var hit: Dictionary = arena.weapon_ray(PhysicsRayQueryParameters2D.create(start,end,5))
	check(hit.get("collider")==ice,"projectile connects above the shadow")
	arena.angle = 0
	arena.reach = 120
	arena.spread = 0.5
	check(arena.BossTarget.new(ice).melee(arena),"melee connects with extended sprite")
	b.move = "furball"
	b.elapsed = 0
	b.cooldowns.furball = 40
	b.elapsed = -0.1
	arena.weapon_hit(ice,50,{})
	b.elapsed = 0
	arena.weapon_hit(ice,49,{})
	check(b.rolling() and b.room.state.roll_damage==49,"windup damage excluded")
	b.finish(ice)
	b.move = "furball"
	arena.weapon_hit(ice,1,{})
	check(b.rolling() and b.room.state.roll_damage==1,"new roll starts fresh")
	var partial := b.snapshot()
	b.restore(partial,ice)
	arena.weapon_hit(ice,48,{})
	check(b.rolling() and b.room.state.roll_damage==49,"49 damage preserves roll after restore")
	arena.weapon_hit(ice,1,{})
	check(b.move=="" and ice.stunned==3 and ice.velocity==Vector2.ZERO and b.cooldowns.furball>0,"50 damage interrupts and preserves cooldown")
	arena.strike(ice,1,false,hero.position,true,true)
	check(ice.stunned==3,"bell preserves the longer roll stun")
	ice.advance(2.99,arena)
	check(ice.stunned>0,"stun lasts three seconds")
	ice.advance(0.02,arena)
	check(ice.stunned==0 and not b.room.state.has("roll_stun"),"roll stun expires")
	hero.position = ice.home+Vector2.RIGHT*375
	ice.position = ice.home+Vector2.RIGHT*410
	b.move = "furball"
	b.direction = Vector2.RIGHT
	for frame in 75:
		b.steer(ice,hero,1.0/60,arena)
		if not b.room.state.hazards.is_empty():
			break
	check(not b.room.state.hazards.is_empty(),"rolling into cave wall drops spikes")
	var summons := func(unit): return unit.origin=="icefall"
	b.room.clear(ice,arena)
	b.rng.seed = 128
	var marked := 0
	for i in 1000:
		b.room.spikes(ice,arena)
		marked += int(b.room.state.hazards.pop_back().has("maw"))
	check(marked>445 and marked<555,"one 50 percent roll per volley "+str(marked))
	for i in 100:
		b.room.spikes(ice,arena)
		if b.room.state.hazards.back().has("maw"):
			break
		b.room.tick_hazards(ice,arena,1.5)
		check(not arena.enemies.any(summons),"unmarked ice has no summons")
	b.room.tick_hazards(ice,arena,1.04)
	check(not arena.enemies.any(summons),"no summon before impact")
	b.room.tick_hazards(ice,arena,0.02)
	b.room.tick_hazards(ice,arena,0.02)
	var adds: Array = arena.enemies.filter(summons)
	check(adds.size()==1 and not adds[0].giant and adds[0].stats.damage==25 and adds[0].life.maximum==Atlas.FAUNA.frost_maw[3],"one normal Frost Maw on marked volley")
	b.room.clear(ice,arena)
	check(not arena.enemies.any(summons),"clear ice summons")
	var falls := 0
	for i in 500:
		b.room.state.hazards.clear()
		ice.position = ice.home
		b.enraged = i%2==0
		b.room.jump(ice,hero.position)
		b.room.tick(ice,arena,0.45)
		if not b.room.state.hazards.is_empty():
			falls += 1
	check(falls>120 and falls<180,"landing spike rate "+str(falls)+"/500")
	var swamp := arena.get_node("stag") as CharacterBody2D
	swamp.boss = Guardian.new()
	b = swamp.boss
	b.rng.seed = 654
	swamp.position = swamp.home
	swamp.alerted = true
	swamp.rest = 0
	hero.position = swamp.home+Vector2.LEFT*170
	var sites := {}
	for i in 30:
		b.room.state.timer = 0
		b.room.tick(swamp,arena,0.01)
		var point: Vector2 = b.room.state.hazards[0].points[0]
		if Atlas.wading(point):
			sites[point] = true
		if i!=29:
			b.room.state.hazards.clear()
	check(sites.size()==30,"random geysers stay in the shallows")
	b.room.tick_hazards(swamp,arena,2.99)
	check(b.volleys.is_empty(),"geyser warning")
	b.room.tick_hazards(swamp,arena,0.02)
	check(b.volleys.size()==1 and b.volleys[0].rays.size()==16,"geyser shoots a bubble ring")
	b.room.state.pad = 0
	for frame in 120:
		b.room.tick(swamp,arena,1.0/60)
	check(swamp.position==swamp.home+Atlas.LILY and b.room.state.stream and b.move=="gurgle","lily torrent")
	b.room.clear(swamp,arena)
	check(not arena.enemies.any(func(e: Node2D) -> bool: return e.origin=="geyser"),"clear summoned leeches")

func check_phase(actor: CharacterBody2D,arena: Node2D) -> void:
	var b: Guardian = actor.boss
	var hero: CharacterBody2D = arena.player
	var id: String = actor.species
	var prior := growls
	actor.position = actor.home
	hero.position = actor.home+Vector2.LEFT*115
	arena.strike(actor,actor.life.maximum/2-1)
	check(not b.enraged and growls==prior,"above half "+id)
	arena.strike(actor,1)
	check(b.enraged and b.burst==1 and growls==prior+1,"phase at half "+id)
	if DisplayServer.get_name()!="headless":
		check(arena.get_node("../Effects").voices.growl.playing,"growl plays "+id)
	arena.strike(actor,1)
	check(growls==prior+1,"one growl "+id)
	for move in Guardian.WEIGHTS[id]:
		b.cooldowns.clear()
		actor.position = actor.home
		hero.position = actor.home+Vector2.LEFT*115
		arena.survival.health = 100
		b.volleys.clear()
		b.pending = move
		b.start(actor,hero.position)
		b.double_ready = false
		var count := 2 if id=="stag" and move in Guardian.NORMAL else 1 if id=="queen" and move not in Guardian.NORMAL else 0
		check(b.extras.size()==count,"simultaneous casts "+move)
		if id=="queen":
			check(b.radius()>{"claw":102,"tail":132,"ravage":95,"screech":328,"furball":63}[move],"larger ice area "+move)
			if count:
				check(b.extras[0].move!=move and b.extras[0].move not in Guardian.NORMAL,"distinct ability "+move)
		if move=="smack":
			check(b.extras[0].aim.distance_to(b.extras[1].aim)>125,"separate smash targets")
			hero.position = b.extras[0].aim
		if move=="bite":
			hero.position = actor.home+b.extras[0].direction*115
			check(not b.contains(actor.position,hero.position),"side bite outside main lane")
		for extra in b.extras:
			if extra.move in Guardian.COOLDOWNS:
				check(b.cooldowns.has(extra.move),"secondary starts timer "+extra.move)
		var saved := b.snapshot()
		b.restore(saved,actor)
		check(b.snapshot()==saved,"parallel snapshot "+move)
		for tick in ceili(700/Guardian.attack_rate(id)):
			actor.advance(1.0/60,arena)
			if b.move=="" and b.extras.is_empty():
				break
		if id=="queen":
			check(actor.rest==0.17,"recovery starts after last cast "+move)
		if count==2:
			check(arena.survival.health<100,"side strike damages "+move)
		check(b.move=="" and b.extras.is_empty() and actor.collision_layer==4,"combo ends "+move)


func check_cooldowns(actor: CharacterBody2D,arena: Node2D) -> void:
	var b: Guardian = actor.boss
	var times := {"gurgle":15,"furball":40,"ravage":20,"screech":25,"tail":10,"charge":9,"caldera_stomp":30,"eruption":15,"inferno_call":15}
	actor.position = actor.home
	arena.player.position = actor.home+Vector2.LEFT*100
	b.enraged = false
	for kind in Guardian.WEIGHTS[actor.species]:
		b.room.state.erase("needs_skill")
		if not times.has(kind):
			continue
		b.cooldowns.clear()
		b.pending = kind
		b.start(actor,arena.player.position)
		check(b.cooldowns.get(kind)==times[kind],"timer starts "+kind)
		b.finish(actor)
		var saved := b.snapshot()
		b.tick_cooldowns(1)
		b.restore(saved,actor)
		actor.rest = 1.0 # Isolate cooldown checks from automatic attack selection.
		actor.advance(0.5,arena)
		check(is_equal_approx(b.cooldowns[kind],times[kind]-0.5),"unscaled timer "+kind)
		b.tick_cooldowns(times[kind]-0.51)
		b.pending = kind
		check(b.plan(actor)!=kind,"blocked before expiry "+kind)
		b.tick_cooldowns(0.01)
		b.pending = kind
		check(not b.cooldowns.has(kind) and b.plan(actor)==kind,"ready at expiry "+kind)
	b.cooldowns = Guardian.COOLDOWNS.duplicate()
	var blocked := true
	for i in 100:
		if b.choose(actor.species) not in Guardian.NORMAL:
			blocked = false
	check(blocked,"fallback to normals "+actor.species)
	b.enraged = true
	if actor.species=="maw" or actor.species=="queen":
		var primary := "eruption" if actor.species=="maw" else "furball"
		b.cooldowns.erase(primary)
		b.pending = primary
		b.start(actor,arena.player.position)
		check(b.move==primary and b.extras.is_empty(),"phase two respects cooldowns "+primary)
		b.finish(actor)
