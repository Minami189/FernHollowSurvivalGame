extends RefCounted

const Atlas = preload("res://scripts/atlas.gd")
const AIR_TIME := 0.44
const STREAM_TIME := 5.0
const MAW_CHANCE := 0.50
const SPIKE_RADIUS := 31.0
const GAP := 0.69
var state := {"hazards":[],"timer":3.0,"cycle":0,"pad":11.0,"seeking":false,"stream":false,
	"flight":0.0,"takeoff":Vector2.ZERO,"landing":Vector2.ZERO,"impact_lock":0.0}

static func players(arena: Node2D,actor: CharacterBody2D) -> Array:
	var group: Array = arena.coop.live_players() if arena.coop!=null and arena.coop.host else [arena.player]
	return group.filter(func(body: Node2D) -> bool: return Atlas.inside(actor,body.position))

static func damage(arena: Node2D,body: CharacterBody2D,power: float,source: Vector2,attacker: String,effect := "") -> void:
	if attacker==Atlas.FAUNA.queen[0] and effect.is_empty():
		effect = "frost"
	if arena.coop!=null and arena.coop.host and body!=arena.coop.hero:
		arena.coop.damage(body,power,source,attacker,true,effect)
	else:
		arena.boss_hit(body,power,source,attacker,effect)

func spikes(actor: CharacterBody2D,arena: Node2D) -> void:
	var points := PackedVector2Array()
	var heroes := players(arena,actor)
	for hero in heroes:
		var spin: float = actor.boss.rng.randf_range(0,TAU)
		for i in 6:
			var point: Vector2 = hero.position
			if i>0:
				point += Vector2.RIGHT.rotated(spin+i*TAU/5)*104
			if Atlas.inside(actor,point):
				points.append(point)
	if not points.is_empty():
		var volley := {"kind":"ice","points":points,"left":1.05,"duration":1.05}
		# Roll once for the whole party before showing the landing marker.
		if actor.boss.rng.randf()<MAW_CHANCE:
			# One shared landing per volley. Prefer a satellite spike with room to land.
			var landing: Vector2 = points[0]
			var best := -INF
			for p in points:
				var offset: Vector2 = p-actor.home
				if offset.length()>Atlas.rim("queen",offset.angle())-44 or (actor.home==Atlas.CAVE and offset.y>Atlas.ICE_GATE-44):
					continue
				var space := p.distance_to(actor.position)-50.0
				for body in heroes:
					space = minf(space,p.distance_to(body.position))
				for unit in arena.enemies:
					if unit.origin=="icefall":
						space = minf(space,p.distance_to(unit.position))
				if space>best:
					landing = p
					best = space
			volley.maw = landing
		state.hazards.append(volley)
		arena.get_node("../Effects").world_sound("ice_hit",points[0])

const SWIPE_RADIUS := 94.0
const SWIPE_WIDTH := 20.0
const SWIPE_HALF := 0.95

func ravage(actor: CharacterBody2D,step: float) -> void:
	var rng: RandomNumberGenerator = actor.boss.rng
	var start := rng.randf_range(0,TAU)
	for i in 10:
		var angle := start+i*2.4+rng.randf_range(-0.5,0.5)
		var ray := Vector2.RIGHT.rotated(angle)
		var point := Atlas.arena_limit(actor,actor.position+ray*rng.randf_range(60,235),48)
		state.hazards.append({"kind":"swipe","points":PackedVector2Array([point]),"angle":angle,
			"left":0.75+i*step,"duration":0.75})

func fire_mark(kind: String,p: Vector2,delay: float,radius: float) -> void:
	state.hazards.append({"kind":kind,"points":PackedVector2Array([p]),"left":delay,"duration":delay,"radius":radius})

func eruption(actor: CharacterBody2D) -> void:
	# Successive rings open a corridor that turns as it moves outward.
	var angle: float = actor.boss.rng.randf_range(0,TAU)
	var turn := 0.46 if state.cycle%2==0 else -0.46
	for i in 5:
		var delay := 1.35+i*0.55
		state.hazards.append({"kind":"lava","points":PackedVector2Array([actor.home]),"left":delay,
			"duration":1.35,"radius":58.0+i*110,"angle":angle+i*turn})

static func overlaps(h: Dictionary,p: Vector2) -> bool:
	if h.kind in ["fall","quake"]:
		return h.points[0].distance_to(p)<=h.radius
	if h.kind=="swipe":
		var ray := Vector2.RIGHT.rotated(h.angle)
		var local: Vector2 = p-h.points[0]+ray*SWIPE_RADIUS
		return absf(local.length()-SWIPE_RADIUS)<=SWIPE_WIDTH and absf(ray.angle_to(local))<=SWIPE_HALF
	if h.kind=="lava":
		var v: Vector2 = p-h.points[0]
		return absf(v.length()-h.radius)<=58 and absf(angle_difference(v.angle(),h.angle))>GAP
	for point in h.points:
		if point.distance_to(p)<=SPIKE_RADIUS:
			return true
	return false

func tick_hazards(actor: CharacterBody2D,arena: Node2D,delta: float) -> void:
	for hazard in state.hazards.duplicate():
		var before: float = hazard.left
		hazard.left -= delta
		if before>0 and hazard.left<=0:
			if hazard.kind=="swipe":
				var point: Vector2 = hazard.points[0]
				arena.get_node("../Effects").world_sound("swing",point)
				actor.boss.launch("snow",actor.position,hazard.angle-actor.boss.direction.angle())
				for body in players(arena,actor):
					if overlaps(hazard,body.position):
						damage(arena,body,25,actor.position,Atlas.FAUNA.queen[0],"claw")
				for pet in arena.garden.allies.duplicate():
					if overlaps(hazard,pet.position):
						arena.garden.hit_allies(pet.position,0.1,25,actor)
			elif hazard.kind=="vent":
				var origin: Vector2 = hazard.points[0]
				arena.get_node("../Effects").world_sound("boil",origin)
				actor.boss.launch("bubble",origin,actor.boss.rng.randf_range(0,TAU))
				var leech = arena.wild.spawn("leech",origin,"geyser")
				leech.charge = origin.direction_to(arena.player.position)*115
				leech.alerted = true
			else:
				if hazard.kind=="ice" and hazard.has("maw"):
					var maw: CharacterBody2D = arena.wild.spawn("frost_maw",hazard.maw,"icefall")
					maw.alerted = true
				var power: float = {"ice":15.0,"fall":12.0,"quake":18.0}.get(hazard.kind,21.0)
				for body in players(arena,actor):
					if overlaps(hazard,body.position):
						damage(arena,body,power,hazard.points[0],Atlas.FAUNA[actor.species][0])
				if hazard.kind!="ice":
					for pet in arena.garden.allies.duplicate():
						if overlaps(hazard,pet.position):
							arena.garden.hit_allies(pet.position,0.1,power,actor)
				arena.get_node("../Effects").world_sound({"ice":"ice_hit","quake":"stone","lava":"thunder"}.get(hazard.kind,"fire"),hazard.points[0])
		if hazard.left< -0.38:
			state.hazards.erase(hazard)

func clear(actor: CharacterBody2D,arena: Node2D) -> void:
	state.hazards.clear()
	state.erase("ancestors")
	state.erase("trail_clock")
	state.erase("trail_hits")
	state.erase("summoning")
	state.erase("needs_skill")
	state.flight = 0.0
	state.seeking = false
	state.stream = false
	state.timer = 3.0
	state.pad = 11.0
	if actor.species in ["stag","queen"]:
		for enemy in arena.enemies.duplicate():
			if enemy.origin==("geyser" if actor.species=="stag" else "icefall"):
				arena.wild.hide_actor(enemy)

func tick(actor: CharacterBody2D,arena: Node2D,delta: float) -> bool:
	var boss = actor.boss
	state.leap_delay = maxf(0,state.get("leap_delay",0.0)-delta)
	state.impact_lock = maxf(0,state.impact_lock-delta)
	if not Atlas.inside(actor,arena.player.position):
		if actor.alerted or not state.hazards.is_empty() or state.flight>0 or state.seeking or state.stream:
			clear(actor,arena)
		return false
	tick_hazards(actor,arena,delta)
	if actor.species=="maw" and boss.enraged and actor.life.current<=actor.life.maximum*0.5:
		# Destroyed volcano records count toward waves already summoned.
		var expected := 4 if actor.life.current<=actor.life.maximum*0.25 else 2
		if state.get("ancestors",[]).size()<expected and boss.move=="" and state.get("summoning",0.0)<=0:
			summon(actor,arena)
		if state.has("ancestors"):
			advance_ghosts(actor,arena,delta)
			if state.summoning>0:
				return true
	if actor.species=="queen" and state.flight>0:
		state.flight = maxf(0,state.flight-delta)
		var progress: float = 1.0-state.flight/AIR_TIME
		actor.position = state.takeoff.lerp(state.landing,smoothstep(0,1,progress))
		if state.flight<=0:
			actor.rest = boss.ICE_RECOVERY
			arena.get_node("../Effects").world_sound("thump",actor.position)
			if boss.rng.randf()<0.30:
				spikes(actor,arena)
		return true
	if not actor.alerted:
		return false
	state.timer -= delta
	if actor.species!="stag":
		return false
	state.pad -= delta
	if state.timer<=0:
		var point: Vector2 = actor.home
		for attempt in 12:
			var angle: float = boss.rng.randf_range(0,TAU)
			point = actor.home+Vector2.RIGHT.rotated(angle)*sqrt(boss.rng.randf())*(Atlas.rim("stag",angle)-74)
			if point.distance_to(actor.home+Atlas.LILY)>110:
				break
		state.hazards.append({"kind":"vent","points":PackedVector2Array([point]),"left":3.0,"duration":3.0})
		state.cycle += 1
		state.timer = 10.0 if boss.enraged else 14.0
		arena.get_node("../Effects").world_sound("boil",point)
	if not boss.move.is_empty() or not boss.extras.is_empty() or actor.rest>0:
		return false
	if state.pad<=0 and not boss.cooldowns.has("gurgle"):
		state.seeking = true
		var pad: Vector2 = actor.home+Atlas.LILY
		actor.velocity = actor.position.direction_to(pad)*175
		actor.position = actor.position.move_toward(pad,175*delta)
		if actor.position==pad:
			state.seeking = false
			state.stream = true
			state.pad = 23.0
			boss.pending = "gurgle"
			boss.start(actor,arena.player.position)
		return true
	return false

func pursue(actor: CharacterBody2D,arena: Node2D) -> bool:
	if state.leap_delay>0:
		return false
	var farthest: Node2D
	var distance := 300.0
	var heroes := players(arena,actor)
	for hero in heroes:
		var d: float = actor.position.distance_to(hero.position)
		if d>distance:
			distance = d
			farthest = hero
	if not farthest:
		return false
	jump(actor,farthest.position)
	return true

func jump(actor: CharacterBody2D,point: Vector2) -> void:
	state.takeoff = actor.position
	state.landing = Atlas.arena_limit(actor,point+point.direction_to(actor.position)*52,105)
	state.leap_delay = 2.6
	state.flight = AIR_TIME
	actor.velocity = Vector2.ZERO

const VOLCANO_HP := 100.0
const GHOST_SPEED := 330.0
const FIRE_LIFE := 15.0
const FIRE_RADIUS := 20.0

# Each packed sample stores world coordinates and its expiry on the encounter clock.
func tick_fire(heroes: Array,arena: Node2D,delta: float) -> void:
	var now: float = state.get("trail_clock",0.0)+delta
	state.trail_clock = now
	if not state.has("trail_hits"):
		state.trail_hits = {}
	for ghost in state.ancestors:
		if ghost.hp<=0:
			continue
		var path: PackedVector3Array = ghost.get("fire",PackedVector3Array())
		while not path.is_empty() and path[0].z<=now:
			path.remove_at(0)
		ghost.fire = path
		for body in heroes:
			if state.trail_hits.get(body.name,0.0)>now:
				continue
			for mark in path:
				var source := Vector2(mark.x,mark.y)
				if source.distance_squared_to(body.position)<=FIRE_RADIUS*FIRE_RADIUS:
					state.trail_hits[body.name] = now+0.5
					damage(arena,body,4,source,Atlas.FAUNA.maw[0])
					break


func summon(actor: CharacterBody2D,arena: Node2D) -> void:
	if not state.has("ancestors"):
		state.ancestors = []
	var axis := Vector2(266,105) if state.ancestors.is_empty() else Vector2(-105,266)
	state.summoning = 1.5
	for side in [-1,1]:
		var p: Vector2 = actor.home+axis*side
		state.ancestors.append({"base":p,"hp":VOLCANO_HP,"pos":p,"dir":p.direction_to(actor.home),"wait":0.0,"hit":[]})
	arena.get_node("../Effects").world_sound("trumpet",actor.position)

func advance_ghosts(actor: CharacterBody2D,arena: Node2D,delta: float) -> void:
	state.summoning = maxf(0,state.summoning-delta)
	var heroes := players(arena,actor)
	tick_fire(heroes,arena,delta)
	if heroes.is_empty():
		return
	for i in state.ancestors.size():
		var ghost: Dictionary = state.ancestors[i]
		if ghost.hp<=0:
			continue
		if (state.summoning>0 and i>=state.ancestors.size()-2) or ghost.wait>0:
			ghost.wait = maxf(0,ghost.wait-delta)
			var target: Vector2 = heroes[i%heroes.size()].position
			var heading: Vector2 = ghost.pos.direction_to(target)
			var inward: Vector2 = ghost.pos.direction_to(actor.home)
			ghost.dir = inward if heading.dot(inward)<0.3 else heading
			continue
		var start: Vector2 = ghost.pos
		var end: Vector2 = start+ghost.dir*GHOST_SPEED*delta
		var offset: Vector2 = end-actor.home
		if offset.length()>=Atlas.rim("maw",offset.angle())-52:
			ghost.wait = 0.9
			ghost.hit.clear()
			ghost.dir = start.direction_to(actor.home)
			continue
		var path: PackedVector3Array = ghost.fire
		var point := start if path.is_empty() else Vector2(path[-1].x,path[-1].y)
		if path.is_empty():
			path.append(Vector3(start.x,start.y,state.trail_clock+FIRE_LIFE))
		while point.distance_to(end)>=26:
			point = point.move_toward(end,26)
			path.append(Vector3(point.x,point.y,state.trail_clock+FIRE_LIFE))
		ghost.fire = path
		ghost.pos = end
		for body in heroes:
			if body.name not in ghost.hit and Geometry2D.get_closest_point_to_segment(body.position,start,end).distance_to(body.position)<=38:
				ghost.hit.append(body.name)
				damage(arena,body,15,start,Atlas.FAUNA.maw[0])
