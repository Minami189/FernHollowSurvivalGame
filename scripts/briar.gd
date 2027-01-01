extends CharacterBody2D

const Plant = preload("res://scripts/plant.gd")
const Vitality = preload("res://scripts/vitality.gd")
const Stats = preload("res://scripts/creature_stats.gd")
@export var stats: Stats
@onready var life := Vitality.new(Vitality.Team.WILD,stats.health)
@onready var home := position
const Guardian = preload("res://scripts/guardian.gd")
var boss: Guardian
const Traits = preload("res://scripts/night_traits.gd")
var trait_mask := 0:
	set(value):
		if value==trait_mask:
			return
		trait_mask = value
		refresh_size()
var origin := "resident"
var den_id := -1
var hit_stop := 0.0
var push := Vector2.ZERO
var charge := Vector2.ZERO
var chase := 0.0
var going_home := false
var provoker := 0
const PLAYER_CLOSE_AGGRO := 90.0
var attacker: Node2D = null
var pursuit_left := 0.0

func has_trait(kind: int) -> bool:
	return (trait_mask & Traits.bit(kind))!=0

func attack_multiplier() -> float:
	return 2.0 if has_trait(Traits.Kind.FRENZIED) else 1.0

func valid_attacker(arena: Node2D) -> bool:
	if not is_instance_valid(attacker) or attacker.is_queued_for_deletion() or not attacker.is_inside_tree():
		return false
	if arena.coop!=null:
		var peer = arena.coop.bodies.find_key(attacker)
		if peer!=null:
			return arena.coop.roster.get(peer,{}).get("hp",0)>0
	if attacker==arena.player:
		return arena.survival.health>0
	return attacker.hp>0

func focus_on(unit: Node2D) -> void:
	if attacker!=unit:
		attacker = unit
		route.clear()
		repath = 0

func combat_target(arena: Node2D) -> Node2D:
	if boss or origin=="retreat":
		return arena.player
	if not valid_attacker(arena):
		attacker = null
	if attacker!=null and attacker!=arena.player and position.distance_to(arena.player.position)<=PLAYER_CLOSE_AGGRO:
		focus_on(arena.player)
	var tank: Node2D = arena.garden.taunting_pet(self)
	if tank:
		alerted = true
		return tank
	return attacker if attacker else arena.player

func provoke(body: Node2D,peer) -> void:
	provoker = int(peer) if peer!=null else 0
	pursuit_left = 4.0
	if origin=="retreat":
		origin = "wild"
	if attached and body.position.distance_to(position)>40:
		attached = false
		victim_id = 0
	chase = 0
	calm = 0
	going_home = false
	returning = false
	alerted = true
	route.clear()
	repath = 0

func pursuing(point: Vector2) -> bool:
	return pursuit_left>0 or (alerted and position.distance_squared_to(point)<=250*250)

var calm := 0.0
var slot_id := -1
var victim_id := 0
var attached := false
var angry := false
var giant := false
var breach := false

func night_hunt(arena: Node2D) -> bool:
	return giant and origin in ["pioneer","founder","keeper"] and arena.survival.night and not Plant.Atlas.in_cave(arena.player.position)
var drain := 0.0
var swing := 0.0
var retreat := 0.0
var stunned := 0.0
var grass_time := 0.0
var species := "briar"
var wander_rng := RandomNumberGenerator.new()
var waypoint := Vector2.ZERO
var idle := 0.0
var returning := false
var alerted := false

func refresh_size() -> void:
	if species in Plant.Atlas.BOSSES:
		return
	var base: float = Plant.Atlas.BODY_SIZE.get(species,1.0)
	var multiplier := 1.55 if giant else 1.5 if has_trait(Traits.Kind.CURSED) else 1.0
	$View.scale = Vector2.ONE*base*multiplier
	$Shape.scale = $View.scale

func _ready() -> void:
	refresh_size()
	if species in Plant.Atlas.BOSSES:
		boss = Guardian.new()
		add_to_group("guardian_bodies")
		$Shape.scale = Vector2.ONE*Guardian.BODY_SCALE
	waypoint = position
	idle = wander_rng.randf_range(stats.idle_min,stats.idle_max)

var panic_left := 0.0
var threat: Node2D

func flee_from(body: Node2D) -> void:
	panic_left = 3.0
	threat = body

func neutral() -> bool:
	return species in ["chicken","crab"] or (species=="boar" and not angry)

func enlarge() -> void:
	giant = true
	stats.damage *= 2
	stats.health *= 2
	life.maximum = stats.health
	life.current = stats.health
	stats.roam_radius = 460
	refresh_size()

func wander(delta: float) -> void:
	if idle > 0:
		idle -= delta
		if idle <= 0:
			if origin in ["founder","pioneer"]:
				home = position
			for attempt in 8:
				var radius: float = 54.0 if species=="chicken" else stats.roam_radius
				var point := home + Vector2.RIGHT.rotated(wander_rng.randf()*TAU)*wander_rng.randf_range(0.35,0.95)*radius
				if point.distance_to(position)>14 and not test_move(transform,point-position):
					waypoint = point
					return
			idle = stats.idle_min
		return
	if position.distance_to(waypoint)<2 or test_move(transform,waypoint-position):
		idle = wander_rng.randf_range(stats.idle_min,stats.idle_max)
		return
	velocity = (waypoint-position).limit_length(stats.roam_speed*delta)/delta
	move_and_slide()
const Atlas = preload("res://scripts/atlas.gd")
const QUILL_FLIGHT := 0.36
var launch_point := Vector2.ZERO
var attack_facing := 1.0

func begin_attack(point: Vector2,obstacle := false) -> void:
	blocked_time = 0.0
	target = point
	barrier = obstacle
	attack_facing = -1.0 if point.x<position.x else 1.0
	windup = stats.windup

func aim_locked() -> bool:
	if species in ["mottle","skipper"]:
		return windup<=0.20
	if species=="quiller":
		return windup<=QUILL_FLIGHT+0.000001
	return species in ["frost_maw","rootbreaker","lantern_moth","piper","gardener"]

var flank_left := 0.0
var lane := -1
var lane_due := 0.0
var lane_offset := Vector2.ZERO
var lane_target := 0
var intent := 0
var special := {}
var barrier := false
var windup := 0.0
var rest := 0.0
var flash := 0.0
var target := Vector2.ZERO
var route := PackedVector2Array()
var repath := 0.0
var last_hunt_check := Vector2.INF
var hunt_revision := -1
var blocked_time := 0.0
var progress_anchor := Vector2.INF

# A doorway can be open on the navigation grid and blocked by other bodies.
# Only strike a visible defense on the way to the current target.
func try_breach(arena: Node2D,destination: Vector2) -> bool:
	var closest: Node2D
	var best := INF
	var forward := position.direction_to(destination)
	for obstacle in arena.garden.defenses:
		if obstacle.collision_layer==0:
			continue
		var offset: Vector2 = obstacle.footprint()-position
		if offset.length()>maxf(stats.reach,40) or offset.dot(forward)<0:
			continue
		var score := offset.length()+absf(offset.cross(forward))
		if score<best and arena.garden.visible_target(self,obstacle):
			best = score
			closest = obstacle
	if not closest:
		return false
	if stats.damage<=0:
		return false
	if rest<=0 and arena.tactics.wall_free(self,arena,closest.footprint()):
		begin_attack(closest.footprint(),true)
	return true

func disengage(delta: float,arena: Node2D,focus: Node2D = null) -> bool:
	if night_hunt(arena):
		going_home = false
		calm = 0
		chase = 0
		alerted = true
		return false
	calm = maxf(0,calm-delta)
	if origin=="icefall" or pursuing(focus.position if focus else arena.player.position):
		chase = 0
		going_home = false
		return false
	var resident := origin=="resident_den"
	if resident and (not arena.wild.dens[den_id].awake or position.distance_to(home)>460):
		going_home = true
	if chase>=4:
		going_home = true
	if not going_home:
		return false
	attacker = null
	provoker = 0
	alerted = false
	angry = false
	chase = 0
	windup = 0
	barrier = false
	returning = false
	if origin=="wave":
		calm = 1.5
		going_home = false
		velocity = Vector2.ZERO
		return true
	if position.distance_to(home)<(46 if resident else 14):
		if resident and not arena.wild.dens[den_id].awake:
			arena.wild.hide_actor(self)
			return true
		going_home = false
		calm = 2.5
		route.clear()
		waypoint = position
		idle = 1.0
		velocity = Vector2.ZERO
		return true
	repath -= delta
	if repath<=0:
		if position.distance_to(home)>800:
			arena.request_hunt(self,home)
		elif arena.plan_available():
			route = arena.path(position,home)
			repath = 0.65
	while not route.is_empty() and position.distance_to(route[0])<10:
		route.remove_at(0)
	var goal := home if route.is_empty() else route[0]
	velocity = position.direction_to(goal)*stats.speed
	move_and_slide()
	return true

func advance(delta: float, arena: Node2D) -> void:
	flank_left = maxf(0,flank_left-delta)
	if not boss and $View.scale.x>1 and (not arena.garden.panels.is_empty() or $Shape.scale.x==1):
		# Keep the large silhouette but squeeze through a one-tile doorway.
		var fit: Vector2 = Vector2.ONE if arena.garden.near_panel(position) else $View.scale
		if $Shape.scale!=fit:
			$Shape.scale = fit
	if has_trait(Traits.Kind.REGENERATING) and life.current>0 and flash<=0 and grass_time<=0:
		life.current = minf(life.maximum,life.current+life.maximum*0.04*delta)
	pursuit_left = maxf(0,pursuit_left-delta)
	swing = maxf(0,swing-delta)
	flash = maxf(0,flash-delta)
	if boss:
		hit_stop = 0
		push = Vector2.ZERO
		if not boss.room.state.get("roll_stun",false) and not boss.room.state.get("bell_stun",false):
			stunned = 0
		boss.advance_volleys(self,arena,delta)
	# Stun includes the initial knockback and also pauses attached leeches.
	var disabled := not boss and stunned>0
	if disabled:
		stunned = maxf(0,stunned-delta)
		if stunned<0.000001:
			stunned = 0
		windup = 0
	if hit_stop>0:
		hit_stop = maxf(0,hit_stop-delta)
		if hit_stop<0.000001:
			hit_stop = 0.0
		if not attached:
			velocity = push
			move_and_slide()
			push = push.move_toward(Vector2.ZERO,1600*delta)
		return
	if disabled:
		velocity = Vector2.ZERO
		if attached:
			position = arena.player.position+Vector2(10,5)
		return
	if charge!=Vector2.ZERO and origin=="geyser":
		var step := charge.limit_length(380*delta)
		if move_and_collide(step):
			charge = Vector2.ZERO
		else:
			charge -= step
		return
	if charge!=Vector2.ZERO:
		rush(arena,delta)
		return
	if attached:
		position = arena.player.position+Vector2(10,5)
		drain -= delta*attack_multiplier()
		if drain<=0:
			drain += 1
			swing = 0.22
			arena.hurt_player(stats.damage,position,species,false)
		return
	if panic_left>0:
		panic_left = maxf(0,panic_left-delta)
		var danger: Vector2 = threat.position if is_instance_valid(threat) else arena.player.position
		var escape := danger.direction_to(position)
		if escape==Vector2.ZERO:
			escape = Vector2.RIGHT
		for turn in [0.0,0.72,-0.72,1.42,-1.42]:
			var heading := escape.rotated(turn)
			if not test_move(transform,heading*8):
				escape = heading
				break
		velocity = escape*arena.player.settings.walk_speed*0.85
		move_and_slide()
		home = position
		idle = 0.45
		return
	var focus := combat_target(arena)
	if species in ["piper","lantern_moth"] and not (focus is CharacterBody2D and focus.get("kind")=="pumpkin"):
		focus = arena.player
	if origin=="hunt" and position.distance_to(home)>360 and windup<=0:
		going_home = true
		attacker = null
		alerted = false
		pursuit_left = 0.0
		focus = arena.player
	if species=="rootbreaker" and origin!="retreat":
		focus = arena.Hunter.hunt(self,arena,delta,focus)
	if not boss and origin!="retreat" and disengage(delta,arena,focus):
		return
	if calm>0:
		velocity = Vector2.ZERO
		return
	if neutral():
		velocity = Vector2.ZERO
		wander(delta)
		return
	if boss:
		boss.tick_cooldowns(delta)
	if stunned>0:
		stunned = maxf(0,stunned-delta)
		if boss:
			boss.room.tick_hazards(self,arena,delta)
			if stunned<0.000001:
				stunned = 0
				boss.room.state.erase("roll_stun")
				boss.room.state.erase("bell_stun")
		velocity = Vector2.ZERO
		windup = 0
		return
	if grass_time>0:
		grass_time = maxf(0,grass_time-delta)
		velocity = Vector2.ZERO
		windup = 0
		return
	if life.current <= 0:
		return
	var player_pos := focus.position
	var distance := position.distance_to(player_pos)
	var attack_delta := delta*Guardian.attack_rate(species) if boss else delta
	if trait_mask!=0:
		attack_delta *= attack_multiplier()
	rest = maxf(0,rest-(delta if species=="queen" else attack_delta))
	if rest<0.000001:
		rest = 0.0
	repath -= delta
	velocity = Vector2.ZERO
	if boss:
		if boss.room.tick(self,arena,delta):
			return
		boss.advance_extras(self,arena,delta)
		if boss.move.is_empty() and not boss.extras.is_empty():
			return
	if boss and not boss.move.is_empty():
		boss.advance(self,arena,delta)
		return
	if not special.is_empty() and origin!="retreat" and arena.Hunter.advance(self,arena,delta):
		return
	if windup > 0:
		if not aim_locked():
			if not barrier:
				target = position+(player_pos-position).limit_length(stats.reach)
			if species=="quiller":
				launch_point = position
		var before := windup
		windup = maxf(0,windup-attack_delta)
		if windup<0.000001:
			windup = 0
		if species=="quiller" and not barrier:
			var fired := false
			for i in 5:
				var threshold := (4-i)*0.09+0.000001
				if before>threshold and windup<=threshold:
					arena.barrage.launch(species,launch_point,target,stats.damage)
					fired = true
			if fired and position.distance_to(arena.player.position)<520:
				arena.get_node("../Effects").world_sound("quill",position)
		if windup <= 0:
			rest = Guardian.ICE_RECOVERY if species=="queen" else stats.recovery
			swing = 0.24
			if species not in ["quiller","lantern_moth","piper"] and position.distance_to(arena.player.position)<520:
				var cue := "ice_hit" if species=="frost_maw" else "stone" if species=="mottle" else "dash" if species=="skipper" else "claw"
				arena.get_node("../Effects").world_sound(cue,position)
			if barrier and species=="mottle":
				barrier = false
				arena.barrage.launch(species,position,target,stats.damage)
			elif barrier:
				barrier = false
				for plant in arena.garden.defenses:
					if not plant.wild and plant.collision_layer!=0 and plant.footprint()==target and position.distance_to(target)<=maxf(40,stats.reach)+4 and arena.garden.visible_target(self,plant):
						arena.garden.damage(plant,stats.damage)
						break
			else:
				resolve_attack(arena)
		return
	if origin=="retreat":
		retreat -= delta
		if retreat<=0 or position.distance_to(home)<12:
			arena.enemies.erase(self)
			queue_free()
			return
		velocity = position.direction_to(home)*stats.speed*1.5
		move_and_slide()
		return
	var guardian := species in Plant.Atlas.BOSSES or origin in ["guard","keeper","trial","hunt"]
	var pursuit: float = stats.detection
	if origin=="wild":
		# Outside camp, roaming packs hear a traveller from farther away.
		pursuit *= 1.0+0.65*smoothstep(850.0,2300.0,player_pos.distance_to(arena.field.session.fire.position))
	var room := Plant.Atlas.arena_scale(species)
	if night_hunt(arena) or (not boss and pursuing(player_pos)):
		alerted = true
	elif (boss and not Plant.Atlas.inside(self,player_pos)) or (guardian and not boss and (position.distance_to(home)>240*room or player_pos.distance_to(home)>335*room)):
		alerted = false
		returning = true
		route.clear()
	elif boss:
		alerted = true
	elif origin in ["wave","resident_den","geyser","icefall"]:
		alerted = true
	elif distance > stats.forget:
		if alerted:
			returning = true
		alerted = false
	elif distance <= pursuit:
		alerted = true
	if alerted:
		returning = true
	elif returning and position.distance_to(home)<5:
		returning = false
		waypoint = home
		idle = stats.idle_min
	if not alerted and not returning:
		if not boss:
			wander(delta)
		return
	var destination := player_pos if alerted else home
	if not alerted:
		attacker = null
	if alerted and not boss:
		destination = arena.tactics.approach(self,focus,arena)
	var lured := false
	if origin=="wave" and species in Atlas.WILD and pursuit_left<=0 and focus==arena.player and distance>70:
		var lure: Vector2 = arena.get_node("../Waves").scouting.get("lure",Vector2.INF)
		if position.distance_squared_to(lure)<380*380:
			lured = true
			destination = lure
			if position.distance_to(lure)<27:
				return
	if alerted and species=="axolotl" and distance>stats.reach:
		var flank := Vector2.RIGHT.rotated(slot_id*TAU/3)
		var side := player_pos+flank*minf(105,distance*0.72)
		if Plant.Atlas.BOUNDS.grow(-30).has_point(side) and arena.clear_path(player_pos,side):
			destination = side
	if boss:
		boss.facing = -1 if player_pos.x<position.x else 1
	if species=="queen" and alerted and rest<=0 and boss.room.pursue(self,arena):
		return
	if alerted and focus is Plant and species not in ["lantern_moth","piper"] and distance<=stats.reach and arena.garden.visible_target(self,focus):
		if rest<=0 and special.get("wait",0.0)<=0 and arena.tactics.permit(self,focus,arena):
			begin_attack(player_pos,true)
		return
	if alerted and not lured and distance <= (boss.reach(self) if boss else stats.reach) and arena.clear_path(position,player_pos):
		if rest <= 0:
			chase = 0
			if boss:
				boss.start(self,player_pos)
				return
			if arena.tactics.permit(self,focus,arena):
				begin_attack(player_pos)
				if not special.is_empty():
					arena.Hunter.start(self,arena)
				return
		if destination==player_pos:
			return
	if position.distance_to(destination) < 3:
		return
	if not alerted or boss or position.distance_squared_to(progress_anchor)>16*16:
		progress_anchor = position
		blocked_time = 0.0
	else:
		blocked_time += delta
	if blocked_time>=0.85 and repath<=0 and breach:
		if try_breach(arena,destination):
			return
	var point := destination
	var distant := not boss and position.distance_squared_to(destination)>800*800
	# The worker already found a route. Avoid tracing a ray across the
	# continent every tick while following it. Body collisions still apply.
	if (distant and not route.is_empty()) or blocked_time>0.35 or not arena.clear_path(position,destination) or test_move(transform,position.direction_to(destination)*18):
		# A travelling giant can keep following its existing route while the
		# target stays in the same area. Replan if blocked or off course.
		if (distant and repath<=0 and not route.is_empty() and not arena.dirty
				and hunt_revision==arena.grid_revision and route[-1].distance_squared_to(destination)<250*250
				and last_hunt_check.distance_squared_to(position)>45*45):
			last_hunt_check = position
			repath = 1.5
		if distant and repath<=0:
			arena.request_hunt(self,destination)
			if route.is_empty():
				return
		elif repath<=0 and (boss or arena.plan_available()):
			hunt_revision = -1
			breach = false
			if alerted and not boss:
				route = arena.open_route(position,destination)
				breach = route.is_empty()
				if breach:
					route = arena.raid_route(position,destination)
			else:
				route = arena.path(position,destination)
			repath = 0.35+float(get_instance_id()%11)*0.008
		while not route.is_empty() and position.distance_to(route[0]) < 9:
			route.remove_at(0)
		if not route.is_empty():
			point = route[0]
		if breach and alerted and not boss and try_breach(arena,destination):
			return
	if alerted and not boss and not night_hunt(arena):
		chase += delta
		if chase>=4:
			disengage(delta,arena,focus)
			return
	else:
		chase = 0
	velocity = position.direction_to(point)*stats.speed
	move_and_slide()


func rush(arena: Node2D,delta: float) -> void:
	var start := position
	var step := charge.limit_length(535*delta)
	var wall := move_and_collide(step)
	charge -= step
	var victim: Node2D = null
	var players: Array = arena.coop.live_players() if arena.coop!=null else [arena.player]
	for unit in players+arena.garden.light_allies():
		var near := Geometry2D.get_closest_point_to_segment(unit.position,start,position)
		if near.distance_to(unit.position)<=20 and arena.clear_path(start,unit.position):
			victim = unit
			break
	if victim and victim in players:
		if arena.coop!=null and victim!=arena.coop.hero:
			arena.coop.damage(victim,stats.damage,start,species,true)
		elif victim.dash_left<=0 and victim.shield_time<=0:
			var previous = arena.player
			arena.player = victim
			arena.hurt_player(stats.damage,start,species)
			arena.player = previous
	elif victim:
		arena.garden.hit_ally(victim,stats.damage)
	if victim or wall or charge.length()<0.01:
		charge = Vector2.ZERO
		rest = stats.recovery

func in_slash(point: Vector2) -> bool:
	var offset := point-position
	if species=="mottle":
		var heading := position.direction_to(target)
		return offset.dot(heading)>=-4 and offset.dot(heading)<=stats.reach+8 and absf(offset.dot(heading.orthogonal()))<=17
	return offset.length()<=stats.reach+12 and (offset.length()<13 or absf((target-position).angle_to(offset))<=1.1)

func resolve_attack(arena: Node2D) -> void:
	var hero: Vector2 = arena.player.position
	Traits.cast(self,arena)
	if species in ["lantern_moth","piper"]:
		arena.Hunter.finish(self,arena)
		return
	if species=="mottle":
		arena.barrage.launch("mottle",position,target,stats.damage)
		return
	if species=="skipper":
		charge = position.direction_to(target)*stats.reach
		if charge==Vector2.ZERO:
			charge = Vector2.RIGHT*stats.reach
		return
	if species=="quiller":
		return
	if species=="frost_maw":
		arena.garden.hit_allies(target,stats.impact_radius,stats.damage,self)
		# Resolve the marked ground even if a different player is now nearest.
		var bodies: Array = arena.coop.live_players() if arena.coop!=null else [arena.player]
		for body in bodies:
			if body.position.distance_to(target)>stats.impact_radius or not arena.clear_path(position,body.position):
				continue
			if arena.coop!=null and body!=arena.coop.hero:
				arena.coop.damage(body,stats.damage,position,species)
			elif body.dash_left<=0 and body.shield_time<=0:
				var previous = arena.player
				arena.player = body
				arena.hurt_player(stats.damage,position,species)
				arena.player = previous
				if body.shield_time<=0:
					body.slow_time = 3.0
		return
	if stats.reach>100:
		arena.barrage.launch("quiller",position,target,stats.damage)
		return
	for pet in arena.garden.light_allies().duplicate():
		if in_slash(pet.position) and arena.garden.visible_target(self,pet):
			arena.garden.hit_ally(pet,stats.damage)
	if in_slash(hero) and arena.clear_path(position,hero):
		if species=="leech":
			attached = true
			if arena.coop!=null:
				victim_id = arena.coop.bodies.find_key(arena.player)
			drain = 1.0
			velocity = Vector2.ZERO
			arena.hurt_player(stats.damage,position,species,false)
		else:
			arena.hurt_player(stats.damage,position,species)
