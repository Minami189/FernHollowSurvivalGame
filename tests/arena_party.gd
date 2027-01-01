extends SceneTree

# Run in separate profiles as --host and two --join clients using one code.
# Advance the shared clock in steps to synchronize three scripted fights.
const Atlas = preload("res://scripts/atlas.gd")
var seen := {}
var slot := 0
var net: Node
var arena: Node2D
var phase := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var scene := preload("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	net = scene.get_node("Coop")
	arena = net.c
	for i in 1300:
		await physics_frame
		if net.ready_to_play and net.roster.size()==3:
			break
	assert(net.roster.size()==3)
	slot = net.roster[net.multiplayer.get_unique_id()].color
	for path in ["Combat","Garden","Waves","Wilderness","Session","Player/Desktop"]:
		scene.get_node(path).set_physics_process(false)
	var last := 0
	var frames := 0
	for i in 1200:
		await physics_frame
		if net.host:
			phase = 1 if i<300 else 2 if i<490 else 3 if i<674 else 4 if i<890 else 5
			arena.survival.elapsed = phase*50.0
		else:
			phase = floori(arena.survival.elapsed/50.0)
		if phase==0:
			continue
		if phase!=last:
			if last!=0:
				print("peer ",slot," phase ",last," hp ",arena.survival.health," effects ",seen)
				if last==1:
					assert(seen.has("bloom"))
					assert(seen.has("geyser") and seen.has("leeches") and seen.has("stream") and seen.has("ring"))
				if last==2:
					assert(seen.has("seal") and seen.has("chill") and seen.has("roll_interrupt"))
					assert(seen.has("icefall") and seen.has("swipe") and seen.has("ice") and seen.has("jump") and arena.survival.health==85)
				if last==3:
					assert(seen.has("ancestors") and seen.has("banished"))
					assert(seen.has("charging") and seen.has("fall") and seen.has("quake") and seen.has("fireball") and seen.has("inferno_call"))
					assert(seen.has("caldera") and seen.has("lava") and arena.survival.health==(100 if slot==1 else 79))
			last = phase
			frames = 0
			arena.survival.health = 100
		if phase==4:
			# Host remains alive outside. Only the guests enter the pool.
			var puppy = arena.get_node("stag")
			net.hero.position = puppy.home+Vector2.RIGHT*(650 if net.host else 100)
			if not net.host and frames>=slot*60:
				arena.survival.health = 0
			if net.host and frames>=28:
				if frames==28:
					puppy.life.current = puppy.life.maximum*0.6
				arena.halls.fighting(puppy,arena,1.0/60)
				if frames==100:
					assert(is_equal_approx(puppy.life.current,puppy.life.maximum*0.6))
				if frames==180:
					assert(puppy.life.current>puppy.life.maximum*0.63)
			arena.halls.sync(arena)
			if frames in range(85,105) and arena.halls.growth>0:
				seen.one_alive = true
			if frames>165 and arena.halls.growth==0:
				seen.reopened = true
			frames += 1
			continue
		if phase==5:
			assert(seen.has("one_alive") and seen.has("reopened"))
			print("PASS synchronized boss arenas on peer ",slot)
			if net.host:
				await create_timer(2.0).timeout
			net.leave(false)
			return
		var actor = arena.get_node(Atlas.BOSSES[phase-1])
		if net.host and frames==0:
			arena.scale_boss(actor)
		if frames==42:
			assert(actor.life.maximum==Atlas.FAUNA[actor.species][3]*4.5*2.5)
		var b = actor.boss
		var room = b.room
		var offset := Vector2.RIGHT.rotated(TAU*slot/3)*168
		if phase==2 and net.host and frames==0:
			actor.position = actor.home
		if phase==2 and slot==2:
			offset = offset.normalized()*356
		net.hero.position = Atlas.home(phase-1)+offset
		if phase==2 and frames>=110:
			if net.host and frames==110:
				b.move = "furball"
				b.elapsed = 0.3
			if slot in [1,2] and b.rolling() and not seen.has("sent_hit"):
				arena.weapon_hit(actor,25,{})
				seen.sent_hit = true
			if actor.stunned>0 and b.move=="":
				seen.roll_interrupt = true
		if net.host and frames==24:
			arena.halls.wake(actor,arena)
		arena.halls.sync(arena)
		if arena.halls.focus==actor:
			if phase==3 and arena.halls.caldera.collision_layer==1:
				seen.caldera = true
			if phase==1 and arena.halls.flowers.collision_layer==1:
				seen.bloom = true
			if phase==2 and arena.halls.sealing and arena.halls.door.collision_layer==1:
				seen.seal = true
			if phase==2 and arena.weather.stacks==1:
				seen.chill = true
		if net.host:
			if phase==1:
				if frames==45:
					actor.alerted = true
					room.state.timer = 0
					room.state.pad = 0
					actor.position = actor.home+Atlas.LILY
				if frames>=45:
					actor.advance(1.0/60,arena)
			elif phase==2:
				if frames==40:
					actor.advance(1.0/60,arena)
					assert(room.state.flight>0)
					assert(room.state.landing.distance_to(actor.home+Vector2.RIGHT.rotated(TAU*2/3)*356)<54)
					b.rng.seed = 45
				if frames>40 and frames<75:
					actor.advance(1.0/60,arena)
				if frames==85:
					room.state.flight = 0
					room.state.hazards.clear()
					for attempt in 100:
						room.spikes(actor,arena)
						if room.state.hazards.back().has("maw"):
							break
						room.state.hazards.clear()
					assert(room.state.hazards[0].points.size()==18)
				if frames==158:
					room.ravage(actor,0.22)
				if frames>85:
					room.tick_hazards(actor,arena,1.0/60)
			elif phase==3:
				# Sample each cast on the wire, then isolate one ring to check damage.
				if frames in [30,53,76,99]:
					room.state.hazards.clear()
					b.volleys.clear()
					actor.position = actor.home
					b.pending = {30:"charge",53:"eruption",76:"inferno_call",99:"caldera_stomp"}[frames]
					b.start(actor,net.hero.position)
					if b.move=="charge":
						for tick in 54:
							b.advance(actor,arena,1.0/60)
					else:
						b.advance(actor,arena,b.windup()+0.01)
				if frames==99:
					var ring: Dictionary = room.state.hazards[1]
					ring.angle = TAU/3
					ring.left = 0.75
					room.state.hazards = [ring]
				if frames>99:
					room.tick_hazards(actor,arena,1.0/60)
				if frames==110:
					room.summon(actor,arena)
					room.state.summoning = 0
					room.advance_ghosts(actor,arena,0.1)
		if phase==3 and arena.volcanoes().size()==2:
			var pair = arena.volcanoes()
			if pair[0].hp>0 and not seen.has("ancestors"):
				seen.ancestors = true
				if slot==1:
					arena.hit_volcano(pair[0].base,100,net.hero.position)
			if pair[0].hp==0 and pair[1].hp==100 and not pair[0].has("fire") and not pair[1].fire.is_empty():
				seen.banished = true
		if phase==2 and frames>150:
			var adds: Array = arena.enemies.filter(func(unit): return unit.origin=="icefall")
			if not adds.is_empty():
				assert(adds.size()==1 and not adds[0].giant and adds[0].life.maximum==Atlas.FAUNA.frost_maw[3] and is_equal_approx(adds[0].get_node("View").scale.x,Atlas.BODY_SIZE.frost_maw))
				seen.icefall = true
		if b.move=="charge" and b.trail.size()>=3 and actor.position.distance_to(actor.home)>85:
			seen.charging = true
		if b.move=="inferno_call" and room.state.get("flames",{}).size()==3:
			seen.inferno_call = true
		if b.volleys.any(func(w: Dictionary) -> bool: return w.kind=="fireball"):
			seen.fireball = true
		for h in room.state.hazards:
			if h.left>0:
				seen["geyser" if h.kind=="vent" else h.kind] = true
		if room.state.flight>0:
			seen.jump = true
		if b.volleys.any(func(w: Dictionary) -> bool: return w.kind=="bubble"):
			seen.ring = true
		if room.state.stream and not b.volleys.is_empty():
			seen.stream = true
		if arena.enemies.filter(func(e: Node2D) -> bool: return e.origin=="geyser").size()==1:
			seen.leeches = true
		frames += 1
	assert(false,"Shared arena test timed out")
