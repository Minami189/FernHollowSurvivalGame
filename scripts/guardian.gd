extends RefCounted

const DAMAGE_SCALE := 1.5
const HEAL_FRACTION := 0.05
const Events = preload("res://scripts/arena_events.gd")
var room := Events.new()

func recover(actor: CharacterBody2D,delta: float) -> void:
	if actor.life.current>0 and actor.life.current<actor.life.maximum:
		actor.life.current = minf(actor.life.maximum,actor.life.current+actor.life.maximum*HEAL_FRACTION*delta)

const ICE_RATE := 0.5
const ICE_TEMPO := 1.2
const ICE_RECOVERY := 0.17
const RAVAGE_STEP := 0.22
const ATTACK_RATE := 1.25
const BODY_SCALE := 1.5
const PURSUIT_RATE := 1.3
const Atlas = preload("res://scripts/atlas.gd")
# Relative weights per independent attack choice. Only normal moves can double.
const WEIGHTS := {
	"stag":{"smack":28,"bite":48,"gurgle":24},
	"queen":{"claw":55,"ravage":15,"screech":12,"tail":12,"furball":6},
	"maw":{"tusk":53,"charge":15,"eruption":12,"inferno_call":12,"caldera_stomp":8}
}
const NORMAL := ["smack","bite","claw","tusk"]
const DOUBLE_CHANCE := {"stag":0.10,"queen":0.0,"maw":0.0}
const TAIL_RADIUS := 207.5
const CLAW_REACH := 180.0
const RAVAGE_REACH := 212.0

static func attack_rate(species: String) -> float:
	return 1.0 if species=="maw" else ICE_RATE if species=="queen" else ATTACK_RATE

# Seconds between cast starts, independent of the attack animation rate.
const COOLDOWNS := {
	"gurgle":15.0,
	"furball":40.0,"ravage":20.0,"screech":25.0,"tail":10.0,
	"charge":9.0,"caldera_stomp":30.0,"eruption":15.0,"inferno_call":15.0
}
var cooldowns := {}
const QUICK_WINDUP := 0.15
const TRACKED_MOVES := ["gurgle","screech","charge"]
const TRACKED_LOCK_SECONDS := 0.50
# Windup, active time, recovery and damage.
const MOVES := {
	"smack":[1.25,0.28,1.1,18],"bite":[1.05,0.25,1.0,19],"gurgle":[1.45,1.25,1.2,6],
	"claw":[0.75,0.18,0.45,25],"ravage":[1.5,(9*RAVAGE_STEP+0.9)*ICE_RATE*ICE_TEMPO,0.7,25],"screech":[1.15,3.0,1.1,5],
	"snow_fan":[0.75,0.12,0.17,0],
	"tail":[0.36,0.14,0.25,14],"furball":[1.15,10.0,1.7,12],
	"tusk":[0.50,0.22,0.9,14],"charge":[0.65,3.0,1.1,18],"eruption":[1.5,5.0,1.2,0],
	"inferno_call":[1.0,5.0,1.2,8],"caldera_stomp":[1.65,3.72,1.6,0]
}
const STATE := ["cooldowns","enraged","burst","secondary","pending","double_ready","follow_up","move","elapsed","direction","aim","next_hit","pulses","facing","trail","volleys"]
var enraged := false
var burst := 0.0
var secondary := false
var extras: Array = []
var rng := RandomNumberGenerator.new()
var pending := ""
var double_ready := false
var follow_up := false
var move := ""
var elapsed := 0.0
var direction := Vector2.RIGHT
var aim := Vector2.ZERO
var next_hit := 0.0
var pulses := 0
var facing := -1.0
var trail: Array[Vector2] = []

const SHOTS := {
	"gurgle":{"count":5,"speed":204.0,"reach":360.0,"size":8.0,"damage":6},
	"bubble":{"count":16,"speed":156.0,"reach":270.0,"size":8.0,"damage":8},
	"snow":{"count":5,"speed":340.0,"reach":380.0,"size":9.0,"damage":10},
	"fireball":{"count":6,"speed":230.0,"reach":1100.0,"size":9.0,"damage":8}
}
var volleys: Array[Dictionary] = []

func snow_angle(i: int) -> float:
	return direction.angle()+(i-2)*0.34

func launch(kind: String,origin: Vector2,phase := 0.0) -> void:
	var count: int = SHOTS[kind].count
	if kind=="gurgle" and pulses%2==0:
		count -= 1
	var rays := PackedVector2Array()
	for i in count:
		var angle := snow_angle(i) if kind=="snow" else TAU*i/count
		if kind=="gurgle":
			angle = direction.angle()+(i-(count-1)*0.5)*0.19
		rays.append(Vector2.RIGHT.rotated(angle+phase))
	volleys.append({"long":room.state.stream and kind=="gurgle","kind":kind,"origin":origin,"distance":0.0,"rays":rays,"hit":[]})

func advance_volleys(actor: CharacterBody2D,arena: Node2D,delta: float) -> void:
	if volleys.is_empty():
		return
	var heroes := Events.players(arena,actor)
	if heroes.is_empty():
		volleys.clear()
		return
	var targets: Array = heroes+arena.garden.allies
	for j in range(volleys.size()-1,-1,-1):
		var wave := volleys[j]
		var info: Dictionary = SHOTS[wave.kind]
		var origin: Vector2 = wave.origin
		var previous: float = wave.distance
		# Snow travels at its own world speed, independent of cast tempo.
		var speed: float = info.speed if wave.kind=="snow" else info.speed*attack_rate(actor.species)
		var limit: float = 760.0 if wave.get("long",false) else info.reach
		wave.distance = minf(limit,previous+speed*delta)
		for i in range(wave.rays.size()-1,-1,-1):
			var ray: Vector2 = wave.rays[i]
			var a := origin+ray*previous
			var b: Vector2 = origin+ray*wave.distance
			if not arena.clear_path(a,b):
				wave.rays.remove_at(i)
				continue
			# A cluster at the impact point counts once per target per volley.
			for target in targets:
				if target.is_queued_for_deletion() or target.name in wave.hit:
					continue
				var closest := Geometry2D.get_closest_point_to_segment(target.position,a,b)
				if closest.distance_to(target.position)>info.size+10 or not arena.clear_path(closest,target.position):
					continue
				wave.hit.append(target.name)
				if target in heroes:
					Events.damage(arena,target,info.damage*(1.0 if wave.kind=="snow" else DAMAGE_SCALE),origin,Atlas.FAUNA[actor.species][0])
				else:
					arena.garden.hit_allies(target.position,0.1,info.damage*(1.0 if wave.kind=="snow" else DAMAGE_SCALE),actor)
				wave.rays.remove_at(i)
				break
		if wave.distance>=limit or wave.rays.is_empty():
			volleys.remove_at(j)

func snapshot() -> Dictionary:
	var data := {"room":room.state,"rng":rng.state,"extras":[]}
	for cast in extras:
		data.extras.append(cast.snapshot())
	for key in STATE:
		data[key] = get(key)
	return data.duplicate(true)

func restore(data: Dictionary,actor: CharacterBody2D) -> void:
	room = Events.new()
	# Retire in-progress worm attacks from older checkpoints.
	if actor.species=="maw" and (data.get("move","") in ["breach","appetite","rift","meteor"] or data.get("pending","") in ["breach","appetite","rift","meteor"] or not data.extras.is_empty() or data.volleys.any(func(w): return w.kind=="sand")):
		enraged = data.enraged
		actor.collision_layer = 4
		return
	if data.has("room"):
		room.state = data.room.duplicate(true)
	rng.state = data.rng
	for key in STATE:
		set(key,data[key].duplicate() if key=="cooldowns" else data[key])
	extras.clear()
	for record in data.extras:
		var cast = get_script().new()
		cast.restore(record,actor)
		extras.append(cast)
	if not secondary:
		actor.collision_layer = 4

const ROLL_THRESHOLD := 50.0
const ROLL_STUN := 3.0

func wake_progress() -> float:
	return 1.0-float(room.state.get("intro",0.0))/1.6 if room.state.get("awake",false) else 0.0

# Shared by rendering and weapon contact. XY is the lunge, Z is vertical scale.
func body_pose(actor: CharacterBody2D,clock: float,t: float) -> Vector3:
	var scale_y := 2.0+0.06*sin(clock*(12 if actor.velocity.length()>1 else 3))
	if move=="" and wake_progress()<1:
		scale_y = 2.0
	if move=="charge" and t>=0:
		scale_y += 0.09*sin(t*34)
	if move=="caldera_stomp" and t<0:
		scale_y += 0.3*smoothstep(-0.6,0,t)
	var lunge := Vector2.ZERO
	if move!="" and t<0:
		lunge = direction*16*sin(clampf(1+t/windup(),0,1)*PI)
	if room.state.flight>0:
		lunge.y = 108*sin(PI*room.state.flight/Events.AIR_TIME)
		scale_y *= 1.12
	return Vector3(lunge.x,lunge.y,scale_y)

func rolling() -> bool:
	return move=="furball" and elapsed>=0

func damage_roll(actor: CharacterBody2D,damage: float) -> bool:
	if not rolling() or actor.life.current<=0:
		return false
	room.state.roll_damage = room.state.get("roll_damage",0.0)+damage
	if room.state.roll_damage<ROLL_THRESHOLD:
		return false
	finish(actor)
	extras.clear()
	actor.velocity = Vector2.ZERO
	actor.stunned = ROLL_STUN
	room.state.roll_stun = true
	return true

func cast_name() -> String:
	if room.state.get("bell_stun",false) or room.state.get("roll_stun",false):
		return "Stunned"
	if room.state.get("summoning",0.0)>0:
		return "Fiery Ancestors"
	var label := ""
	if room.state.flight>0:
		label = "Leap"
	if move!="":
		label = "Lily torrent" if room.state.stream else move.capitalize()
		if rolling():
			label += "  %d/%d" % [floori(room.state.get("roll_damage",0.0)),ROLL_THRESHOLD]
		if extras.size()==2:
			label = "Triple "+label
		elif not extras.is_empty() and extras[0].move==move:
			label = "Twin "+label
		if double_ready or follow_up:
			label += " ×2"
	elif not extras.is_empty():
		label = ""
	for cast in extras:
		if cast.move!=move:
			label += (" + " if label!="" else "")+cast.move.capitalize()
	return label

func tick_cooldowns(delta: float) -> void:
	for kind in cooldowns.keys():
		cooldowns[kind] -= delta
		if cooldowns[kind]<=0.000001:
			cooldowns.erase(kind)

func choose(species: String) -> String:
	var pool: Dictionary = WEIGHTS[species].duplicate()
	for kind in cooldowns:
		pool.erase(kind)
	return pool.keys()[rng.rand_weighted(PackedFloat32Array(pool.values()))]

func plan(actor: CharacterBody2D) -> String:
	if actor.species=="queen" and room.state.get("needs_skill",false):
		var ready := ["ravage","screech","tail"].filter(func(skill): return not cooldowns.has(skill))
		if pending not in ready:
			pending = "snow_fan" if ready.is_empty() else ready[rng.randi_range(0,ready.size()-1)]
		return pending
	if pending.is_empty() or cooldowns.has(pending):
		pending = choose(actor.species)
	return pending

func reach(actor: CharacterBody2D) -> float:
	if actor.species=="maw":
		return {"charge":1200,"tusk":215}.get(plan(actor),520)
	return {"smack":73,"bite":88,"claw":CLAW_REACH,"ravage":RAVAGE_REACH,"snow_fan":SHOTS.snow.reach,"tail":TAIL_RADIUS}.get(plan(actor),155)

func windup() -> float:
	if follow_up and move in ["smack","bite"]:
		return 0.3*ATTACK_RATE
	if move in ["claw","ravage","snow_fan"]:
		return MOVES[move][0]*cast_rate("queen")
	return QUICK_WINDUP if follow_up else MOVES[move][0]

func start(actor: CharacterBody2D,point: Vector2,repeat := false) -> void:
	follow_up = repeat or (actor.species=="queen" and follow_up and pending=="claw")
	if not repeat:
		move = plan(actor)
		if move.is_empty():
			return
		pending = ""
		if actor.species=="queen":
			room.state.needs_skill = move=="claw"
	double_ready = not follow_up and move in NORMAL and rng.randf()<DOUBLE_CHANCE[actor.species]
	aim = point
	direction = actor.position.direction_to(point)
	if direction.is_zero_approx():
		direction = Vector2.RIGHT
	facing = -1.0 if direction.x<0 else 1.0
	if move=="inferno_call":
		room.state.flames = {}
		room.state.burns = {}
	if move=="charge":
		room.state.blocked = false
		aim = charge_endpoint(actor)
	elapsed = -windup()
	next_hit = 0
	pulses = 0
	trail.clear()
	if enraged:
		add_phase_attacks(actor)
	if move in COOLDOWNS:
		cooldowns[move] = COOLDOWNS[move]

# Parallel casts share the owner, but each keeps its own aim and damage clock.
func add_cast(kind: String,point: Vector2,heading: Vector2) -> void:
	var cast = get_script().new()
	cast.secondary = true
	cast.move = kind
	cast.aim = point
	cast.direction = heading
	cast.follow_up = follow_up
	cast.elapsed = -cast.windup()
	extras.append(cast)
	if kind in COOLDOWNS:
		cooldowns[kind] = COOLDOWNS[kind]

func add_phase_attacks(actor: CharacterBody2D) -> void:
	match actor.species:
		"stag":
			if move=="smack":
				var angle := rng.randf_range(0,TAU)
				for i in 2:
					var offset := Vector2.RIGHT.rotated(angle)*rng.randf_range(92,132)
					add_cast(move,aim+offset,direction)
					angle += PI+rng.randf_range(-0.85,0.85)
			elif move=="bite":
				for side in [-1,1]:
					var heading := direction.rotated(side*rng.randf_range(0.51,0.92))
					add_cast(move,actor.position+heading*actor.position.distance_to(aim),heading)
		"queen":
			if move not in NORMAL:
				# Only the primary can steer the body through a roll.
				var options := ["ravage","screech","tail"]
				options.erase(move)
				for kind in cooldowns:
					options.erase(kind)
				if options.is_empty():
					return
				add_cast(options[rng.randi_range(0,options.size()-1)],aim,direction)

func advance_extras(actor: CharacterBody2D,arena: Node2D,delta: float) -> void:
	burst = maxf(0.0,burst-delta)
	for i in range(extras.size()-1,-1,-1):
		var cast = extras[i]
		cast.advance(actor,arena,delta)
		volleys.append_array(cast.volleys)
		cast.volleys.clear()
		if cast.move.is_empty():
			extras.remove_at(i)
			if actor.species=="queen" and move.is_empty() and extras.is_empty():
				actor.rest = ICE_RECOVERY

func finish(actor: CharacterBody2D) -> void:
	room.state.erase("flames")
	room.state.erase("burns")
	room.state.erase("roll_damage")
	room.state.stream = false
	if not secondary:
		actor.rest = ICE_RECOVERY if actor.species=="queen" else MOVES[move][2]/tempo()
		actor.collision_layer = 4
	move = ""
	double_ready = false
	follow_up = false
	trail.clear()

func radius() -> float:
	match move:
		"smack": return 62
		"tail": return TAIL_RADIUS
		"claw": return CLAW_REACH
		"ravage": return RAVAGE_REACH
		"screech": return Atlas.ice_span()
		"furball": return 52*BODY_SCALE
		"gurgle": return 360
		"charge": return 52
		"inferno_call": return 38
	return 34

func half_angle() -> float:
	if move=="gurgle":
		return 0.38
	return 0.61 if move=="screech" else 1.26

const ARC_RADIUS := 165.0
const ARC_WIDTH := 32.0
const ARC_HALF := 1.0

const TUSK_BAR := Rect2(0,-158,75,316)
const TUSK_STEM := Rect2(75,-45,173,90)

func contains(origin: Vector2,point: Vector2) -> bool:
	var offset := point-origin
	match move:
		"claw","ravage":
			var local := point-aim+direction*ARC_RADIUS
			return absf(local.length()-ARC_RADIUS)<=ARC_WIDTH and absf(direction.angle_to(local))<=ARC_HALF
		"screech","gurgle":
			return offset.length()<=radius() and absf(direction.angle_to(offset))<=half_angle()
		"bite":
			var along := offset.dot(direction)
			return along>=0 and along<=196 and absf(offset.dot(direction.orthogonal()))<=32
		"tail","furball": return offset.length()<=radius()
		"tusk":
			var p := offset.rotated(-direction.angle())
			return TUSK_BAR.has_point(p) or TUSK_STEM.has_point(p)
		"charge": return offset.length()<=radius()
	return point.distance_to(aim)<=radius()

func steer(actor: CharacterBody2D,player: Node2D,delta: float,arena: Node2D) -> void:
	direction = Vector2.RIGHT.rotated(rotate_toward(direction.angle(),actor.position.direction_to(player.position).angle(),delta*1.48))
	var normal: Vector2 = actor.home.direction_to(actor.position)
	# Physical cave walls cause a fall. Open entrances only turn the roll back.
	if actor.position.distance_to(actor.home)>Atlas.rim(actor.species,normal.angle())-16 and normal.dot(direction)>0:
		direction = direction.bounce(normal)
	actor.velocity = direction*attack_rate(actor.species)*player.settings.walk_speed*3.6864
	actor.move_and_slide()
	if actor.get_slide_collision_count()>0:
		var collision := actor.get_slide_collision(0)
		direction = direction.bounce(collision.get_normal()).normalized()
		if room.state.impact_lock<=0 and collision.get_collider() is StaticBody2D:
			room.state.impact_lock = 0.38
			room.spikes(actor,arena)

func tempo() -> float:
	return 1.2*1.3 if move=="claw" else 2.0 if move=="screech" else 1.0

func cast_rate(species: String) -> float:
	return attack_rate(species)*tempo()*(ICE_TEMPO if species=="queen" else 1.0)

func charge_endpoint(actor: CharacterBody2D) -> Vector2:
	var ray := PhysicsRayQueryParameters2D.create(actor.position,actor.position+direction*1200,1)
	var wall := actor.get_world_2d().direct_space_state.intersect_ray(ray)
	return wall.get("position",ray.to)

func aim_locked(species: String) -> bool:
	if move not in TRACKED_MOVES:
		return true
	var lock := 0.10 if move=="charge" else TRACKED_LOCK_SECONDS
	return -elapsed<=lock*cast_rate(species)+0.000001

func advance(actor: CharacterBody2D,arena: Node2D,delta: float) -> void:
	var hero: CharacterBody2D = arena.player
	if not Atlas.inside(actor,hero.position):
		finish(actor)
		return
	# Identical parallel casts keep their spread. Other casts use their own clock.
	var independent: bool = not secondary or move!=actor.boss.move
	if elapsed<0 and independent and not aim_locked(actor.species):
		var heading := actor.position.direction_to(hero.position)
		if not heading.is_zero_approx():
			var turn := direction.angle_to(heading)
			for extra in extras:
				if extra.move==move and extra.elapsed<0:
					extra.direction = extra.direction.rotated(turn)
					extra.aim = hero.position+(extra.aim-aim).rotated(turn)
			direction = heading
		aim = charge_endpoint(actor) if move=="charge" else hero.position
	if move=="gurgle" and elapsed>=0:
		var angle := rotate_toward(direction.angle(),actor.position.angle_to_point(hero.position),delta*0.793)
		direction = Vector2.RIGHT.rotated(angle)
		facing = signf(direction.x) if absf(direction.x)>0.01 else facing
	var timing: Array = MOVES[move]
	delta *= cast_rate(actor.species)
	var previous := elapsed
	elapsed += delta
	if move=="ravage" and previous<=-windup()+0.00001:
		arena.get_node("../Effects").world_sound("wolf_rage",actor.position)
	if elapsed<0:
		return
	if previous<0 and not secondary:
		arena.get_node("../Effects").world_sound("claw" if move in NORMAL else "ice_hit" if actor.species=="queen" else "thump",actor.position)
	if elapsed>=(Events.STREAM_TIME*cast_rate(actor.species) if room.state.stream else timing[1]):
		if double_ready and actor.species!="queen":
			actor.rest = 0
			start(actor,hero.position,true)
		else:
			finish(actor)
		return
	if actor.species=="maw" and move!="tusk":
		mammoth(actor,arena,elapsed-maxf(previous,0))
		return
	if move=="snow_fan":
		if pulses==0:
			launch("snow",actor.position)
			pulses = 1
		return
	if move=="ravage":
		if pulses==0:
			actor.boss.room.ravage(actor,RAVAGE_STEP)
			pulses = 1
		return
	if move=="furball":
		steer(actor,hero,delta,arena)
	if elapsed+0.000001<next_hit:
		return
	var contact := move=="furball"
	var interval: float = {"gurgle":0.32,"screech":0.5}.get(move,99.0)
	if room.state.stream:
		interval = 0.25
	if not contact:
		if move=="screech" and pulses==0:
			actor.boss.room.spikes(actor,arena)
		next_hit += interval
		pulses += 1
		if move=="smack":
			launch("bubble",aim)
		elif move=="claw":
			launch("snow",actor.position)
		arena.get_node("../Effects").world_sound({"gurgle":"boil","screech":"bud_charge"}.get(move,"swing"),actor.position)
	if move=="gurgle":
		launch("gurgle",actor.position)
		return
	var amount: float = timing[3]*(1.0 if move=="claw" else DAMAGE_SCALE)
	var struck := false
	for body in Events.players(arena,actor):
		if contains(actor.position,body.position) and arena.clear_path(actor.position,body.position):
			Events.damage(arena,body,amount,actor.position,Atlas.FAUNA[actor.species][0],move)
			struck = true
	for ally in arena.garden.allies.duplicate():
		if move=="screech" and not Atlas.inside(actor,ally.position):
			continue
		if contains(actor.position,ally.position) and arena.garden.visible_target(actor,ally):
			arena.garden.hit_allies(ally.position,0.1,amount,actor)
			struck = true
	if contact and struck:
		next_hit = elapsed+0.94
		pulses += 1

const CHARGE_SPEED := 405.0
const CHARGE_TURN := 1.48*0.75

func mammoth(actor: CharacterBody2D,arena: Node2D,dt: float) -> void:
	var heroes := Events.players(arena,actor)
	if heroes.is_empty():
		return
	var fx := arena.get_node("../Effects")
	match move:
		"charge":
			if pulses==0:
				room.state.trampled = []
			var from := actor.position
			if not room.state.get("blocked",false) and dt>0:
				# Launch on the locked line, then steer at 75% of the roll turn rate.
				if pulses>0 and from.distance_to(arena.player.position)>radius():
					var angle := from.angle_to_point(arena.player.position)
					direction = Vector2.RIGHT.rotated(rotate_toward(direction.angle(),angle,CHARGE_TURN*dt))
					if absf(direction.x)>0.1:
						facing = signf(direction.x)
				actor.velocity = direction*CHARGE_SPEED
				# The windup can end a fraction of a tick before the frame boundary.
				# A step that rounds to zero at world coordinates isn't a wall hit.
				var step := actor.velocity*dt
				var end := from+step
				if end!=from:
					var offset: Vector2 = end-actor.home
					if offset.length()>Atlas.rim("maw",offset.angle())-28 and offset.dot(direction)>0:
						room.state.blocked = true
					elif actor.move_and_collide(step):
						room.state.blocked = true
			if elapsed>=next_hit and (trail.is_empty() or trail.back().distance_to(actor.position)>22):
				trail.append(actor.position)
				room.fire_mark("fall",actor.position,0.56,34)
				next_hit = elapsed+0.105
			for body in heroes+arena.garden.allies.duplicate():
				if body.name in room.state.trampled:
					continue
				var closest := from if from==actor.position else Geometry2D.get_closest_point_to_segment(body.position,from,actor.position)
				if closest.distance_to(body.position)<=radius():
					room.state.trampled.append(body.name)
					if body in heroes:
						Events.damage(arena,body,MOVES.charge[3]*DAMAGE_SCALE,from,Atlas.FAUNA.maw[0],"charge")
					else:
						arena.garden.hit_allies(body.position,0.1,MOVES.charge[3]*DAMAGE_SCALE,actor)
			pulses += 1
			if room.state.blocked:
				actor.velocity = Vector2.ZERO
				finish(actor)
		"eruption":
			if elapsed>=next_hit:
				launch("fireball",actor.position,rng.randf_range(0,TAU))
				var quakes := 5 if enraged else 4
				for i in quakes+(4 if enraged else 3):
					var angle := rng.randf_range(0,TAU)
					var point: Vector2 = actor.home+Vector2.RIGHT.rotated(angle)*sqrt(rng.randf())*(Atlas.rim("maw",angle)-65)
					if i<quakes:
						room.fire_mark("quake",point,0.85,64)
					else:
						room.fire_mark("fall",point,0.65,34)
				next_hit += 0.5
				pulses += 1
		"inferno_call":
			if pulses==0:
				fx.world_sound("trumpet",actor.position)
			var flames: Dictionary = room.state.get("flames",{})
			var burns: Dictionary = room.state.get("burns",{})
			room.state.flames = flames
			room.state.burns = burns
			var live := {}
			for hero in heroes:
				live[hero.name] = true
				var flame: Dictionary = flames.get(hero.name,{"pos":actor.position,"path":[]})
				flame.pos = Vector2(flame.pos).move_toward(hero.position,0.99*hero.settings.walk_speed*dt)
				if elapsed>=next_hit:
					flame.path.push_front(flame.pos)
					if flame.path.size()>9:
						flame.path.pop_back()
				flames[hero.name] = flame
			for key in flames.keys():
				if not live.has(key):
					flames.erase(key)
			aim = flames[heroes[0].name].pos
			var heading := actor.position.direction_to(heroes[0].position)
			if not heading.is_zero_approx():
				direction = heading
				facing = -1 if direction.x<0 else 1
			if elapsed>=next_hit:
				if pulses%4==0:
					fx.world_sound("fire",aim)
				next_hit += 0.1
				pulses += 1
			for body in heroes+arena.garden.allies.duplicate():
				if elapsed<burns.get(body.name,0.0):
					continue
				for flame in flames.values():
					if body.position.distance_to(flame.pos)>radius():
						continue
					burns[body.name] = elapsed+0.55
					if body in heroes:
						Events.damage(arena,body,MOVES.inferno_call[3]*DAMAGE_SCALE,flame.pos,Atlas.FAUNA.maw[0])
					else:
						arena.garden.hit_allies(body.position,0.1,MOVES.inferno_call[3]*DAMAGE_SCALE,actor)
					break
		"caldera_stomp":
			if pulses==0:
				fx.world_sound("thunder",actor.position)
				room.eruption(actor)
				room.state.cycle += 1
				pulses = 1
