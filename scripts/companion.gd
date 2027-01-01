extends CharacterBody2D

const Atlas = preload("res://scripts/atlas.gd")
var network_motion: RefCounted
var kind: String
var role: String
var maximum := 48.0
var route := PackedVector2Array()
var repath := 0.0
var guard := Vector2.ZERO
var hp := 48.0
var combat_left := 0.0
var cooldown := 0.0
var tracer := 0.0
var goal := Vector2.ZERO
var clock := 0.0
var regroup := false
var focus := ""
var remaining := 0.0
var pulse := 0.0
var mark := Vector2.ZERO
var flash := 0.0
var facing := 1.0
var offset_goal := Vector2.ZERO
var decision := 0.0
var step_index := 0
var last_order := -1
var evading := false
var bolts := PackedVector2Array()
const BEAM_RANGE := 265.0
const BEAM_LENGTH := 1.3
const BEAM_RADIUS := 14.0
const BEAM_LEASH := 2.5
const BELL_RADIUS := 370.0
const BELL_RUSH := 0.32

@onready var garden := get_parent()

func _ready() -> void:
	role = Atlas.ROLES[kind]
	if kind=="ghost" and network_motion==null:
		garden.session.state.lost_hp.connect(ring)
		garden.ally_hurt.connect(ally_hit)
	if kind=="balm":
		pulse = 2.0
	if role=="Armored":
		maximum = Atlas.TRAITS.light_plant.hp*3 if kind=="pumpkin" else 80
	maximum = maximum*2+garden.hp_bonus
	hp = maximum
	collision_layer = 0
	collision_mask = 1
	var body := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 7
	body.shape = shape
	add_child(body)

func travel(destination: Vector2,delta: float,speed := 205.0) -> void:
	repath -= delta
	var point := destination
	if test_move(transform,destination-position):
		if repath<=0:
			route = garden.arena.path(position,destination)
			repath = 0.4
		while not route.is_empty() and position.distance_to(route[0])<4:
			route.remove_at(0)
		if not route.is_empty():
			point = route[0]
	else:
		route.clear()
		repath = 0.0
	velocity = (point-position).limit_length(speed*garden.player.party_speed_multiplier()*delta)/delta
	move_and_slide()

func skill_snapshot() -> Dictionary:
	return {"combat_left":combat_left,"regroup":regroup,"focus":focus,"remaining":remaining,"pulse":pulse,"mark":mark,
		"offset":offset_goal,"decision":decision,"step":step_index,"order":last_order,"evading":evading}

func restore_skill(data: Dictionary) -> void:
	combat_left = data.get("combat_left",0.0)
	regroup = data.get("regroup",false)
	focus = data.focus
	remaining = data.remaining
	pulse = data.pulse
	mark = data.mark
	offset_goal = data.get("offset",Vector2.ZERO)
	decision = data.get("decision",0.0)
	step_index = data.get("step",0)
	last_order = data.get("order",-1)
	evading = data.get("evading",false)

func lights() -> Array[Vector2]:
	var result: Array[Vector2] = [position]
	if remaining>0:
		result.append(mark)
	return result

func slam() -> void:
	if garden.session.state.health<=0:
		return
	combat_left = garden.REGEN_DELAY
	flash = 0.36
	garden.companion_effect("thump",position,Color("ffb44f"))
	for enemy in garden.targets(self,position,84):
		if garden.boss_engaged(enemy):
			garden.hurt_foe(enemy,2.5,position,self)

func tag(enemy: Node2D) -> String:
	return str(enemy.name) if enemy is CharacterBody2D else "plant"+str(enemy.position)

func find_focus() -> Node2D:
	for enemy in garden.arena.enemies+garden.plants:
		if enemy is CharacterBody2D and (enemy.neutral() or not garden.boss_engaged(enemy)):
			continue
		if tag(enemy)==focus and (enemy is CharacterBody2D or enemy.wild):
			return enemy
	return null

func chain(first: Node2D) -> void:
	bolts = PackedVector2Array([position])
	var hit := []
	var target := first
	for i in 3:
		hit.append(target)
		bolts.append(target.position)
		garden.hurt_foe(target,10.0 if i==0 else 5.0,position,self)
		var next: Node2D
		for enemy in garden.targets(target,target.position,110):
			if enemy not in hit and garden.boss_engaged(enemy):
				next = enemy
				break
		if not next:
			break
		target = next
	tracer = 0.26
	garden.companion_effect("thunder",first.position,Color("92e9ff"))

func burst() -> void:
	garden.heal_circle(mark,148,18)
	garden.companion_effect("thump",mark,Color("fff597"))
	flash = 0.42

func fixed_hit(enemy: Node2D,amount: float) -> void:
	# The beam and retaliation specify final damage, independent of ally attack stats.
	if enemy is StaticBody2D:
		garden.damage(enemy,amount,false)
	else:
		garden.arena.strike(enemy,amount,false,position,true,kind=="ghost",self)

func ally_hit(loss: float,point: Vector2) -> void:
	if position.distance_to(point)<=BELL_RADIUS:
		ring(loss)

func ring(loss: float) -> void:
	if loss<=0 or hp<=0 or cooldown>0 or remaining>0 or garden.order==2 or garden.session.state.health<=0 or self not in garden.allies:
		return
	for enemy in garden.targets(self,position,BELL_RADIUS):
		if garden.boss_engaged(enemy):
			focus = tag(enemy)
			mark = enemy.position
			pulse = loss
			combat_left = garden.REGEN_DELAY
			remaining = BELL_RUSH
			regroup = false
			repath = 0
			return

func counter(delta: float) -> void:
	var foe := find_focus()
	if foe and garden.visible_target(self,foe):
		mark = foe.position
	remaining = maxf(0,remaining-delta)
	var gap := position.distance_to(mark)
	if gap>28 and remaining>0:
		travel(mark+mark.direction_to(position)*24,delta,1150)
		return
	remaining = 0
	cooldown = 3.0
	focus = ""
	regroup = true
	repath = 0
	mark = position
	combat_left = garden.REGEN_DELAY
	flash = 0.36
	garden.companion_effect("bell_ghost",position,Color("7aeaff"))
	for enemy in garden.targets(self,position,BELL_RADIUS):
		if garden.boss_engaged(enemy):
			fixed_hit(enemy,pulse)
	pulse = 0
	travel(garden.player.position,delta,900)

# Keep mark on the tracked enemy for the leash and co-op snapshots.
func beam_end() -> Vector2:
	return position+(mark-position)*BEAM_LENGTH

func beam(foe: Node2D,delta: float) -> void:
	if not foe or position.distance_to(foe.position)>BEAM_RANGE*BEAM_LEASH or not garden.visible_target(self,foe):
		remaining = 0
		focus = ""
		return
	mark = foe.position
	facing = -1.0 if mark.x<position.x else 1.0
	velocity = Vector2.ZERO
	pulse -= minf(delta,remaining)
	remaining = maxf(0,remaining-delta)
	while pulse<=0.00001:
		pulse += 0.5
		var tip := beam_end()
		if remaining>0.00001:
			garden.companion_effect("witch_beam",position,Color("de97ff"))
		for enemy in garden.targets(self,position,position.distance_to(tip)+BEAM_RADIUS):
			if not garden.boss_engaged(enemy):
				continue
			var contact := Geometry2D.get_closest_point_to_segment(enemy.position,position,tip)
			if contact.distance_to(enemy.position)<=BEAM_RADIUS:
				fixed_hit(enemy,5.0)
	if remaining<0.00001:
		remaining = 0

func latched() -> bool:
	if kind!="coal" or remaining<=0 or garden.order==2 or garden.session.state.health<=0:
		return false
	var foe := find_focus()
	return foe!=null and position.distance_to(foe.position)<=42 and garden.visible_target(self,foe)

func channel(delta: float) -> bool:
	combat_left = garden.REGEN_DELAY
	var foe := find_focus()
	if kind=="witch":
		beam(foe,delta)
		return true
	if kind=="flare":
		if foe:
			mark = foe.position
		remaining = maxf(0,remaining-delta)
		if remaining<=0 or not foe:
			remaining = 0
			burst()
		return false
	if not foe or position.distance_to(foe.position)>240 or not garden.visible_target(self,foe):
		remaining = 0
		return false
	mark = foe.position
	var offset := mark-position
	if kind=="burr":
		if offset.length()<32:
			# Roll strikes use the full base value before ally augments.
			garden.hurt_foe(foe,Atlas.BURR_DAMAGE,position,self)
			garden.companion_effect("burr_snap",mark,Color("edb670"))
			remaining = 0
			flash = 0.24
		else:
			velocity = offset.limit_length(560*garden.player.party_speed_multiplier()*delta)/delta
			move_and_slide()
	elif kind=="coal":
		travel(mark+mark.direction_to(position)*16,delta)
		pulse -= minf(delta,remaining)
		while pulse<=0.00001 and latched():
			pulse += 0.5
			garden.hurt_foe(foe,3.0,position,self)
			garden.companion_effect("fire",mark,Color("ff7839"))
		if pulse<=0.00001:
			pulse = 0.0
	remaining = maxf(0,remaining-delta)
	return true

# Pick short, reachable moves within the player's support radius. Keep a goal
# between decisions so changes in enemy position don't flip the route each tick.
func threatened(enemy: Node2D,p: Vector2) -> bool:
	if enemy is StaticBody2D:
		return enemy.warning>0 and enemy.aim.distance_to(p)<42
	if enemy.boss and enemy.boss.move!="":
		return enemy.boss.contains(enemy.position,p)
	if enemy.windup<=0 and enemy.charge==Vector2.ZERO:
		return false
	if enemy.species=="skipper":
		var path: Vector2 = enemy.charge if enemy.charge!=Vector2.ZERO else enemy.position.direction_to(enemy.target)*enemy.stats.reach
		return Geometry2D.get_closest_point_to_segment(p,enemy.position,enemy.position+path).distance_to(p)<35
	if enemy.stats.reach>100:
		return p.distance_to(enemy.target)<enemy.stats.impact_radius+12
	return enemy.in_slash(p)

func follow_point(hero: Vector2,delta: float,index: int,reach: float) -> Vector2:
	var guard_mode: bool = garden.order==1
	var melee := role=="Armored"
	var leash := 74.0 if guard_mode else (68.0 if melee else 118.0)
	var gap := position.distance_to(hero)
	var foes: Array[Node2D] = []
	if not melee and garden.order!=2 and gap<200:
		foes = garden.targets(self,position,reach+65).filter(func(foe: Node2D) -> bool: return garden.boss_engaged(foe))
	var kite := not foes.is_empty()
	var support := role in ["Medic","Healer","Lantern","Guardian","Protector","Counter"]
	var danger := false
	for foe in foes:
		if threatened(foe,position):
			danger = true
			break
	if danger:
		decision = minf(decision,0.08)
	decision -= delta
	if kite!=evading or last_order!=garden.order:
		decision = 0
		repath = 0
	evading = kite
	last_order = garden.order
	if gap>leash+25:
		decision = 0
		return hero
	if decision>0 and garden.arena.clear_path(hero,hero+offset_goal):
		return hero+offset_goal
	step_index += 1
	var phase := index*2.4+step_index*1.21+sin(step_index*2.05+index)*0.52
	var radius := leash*(0.52+0.35*(0.5+0.5*sin(step_index*1.78+index)))
	var preferred := hero+Vector2.RIGHT.rotated(phase)*radius
	decision = (0.10 if danger else 0.24) if kite else 1.65+0.58*sin(phase)
	var best := -INF
	offset_goal = Vector2.ZERO
	for i in 16:
		var distance := radius if i%2==0 else leash*0.96
		var candidate := hero+Vector2.RIGHT.rotated(phase+i*TAU/16)*distance
		if not (Atlas.BOUNDS.grow(-16).has_point(candidate) or Atlas.in_cave(candidate)) or not garden.arena.clear_path(hero,candidate):
			continue
		var motion := candidate-position
		var score := -candidate.distance_to(preferred)*(0.18 if kite else 0.65)-motion.length()*0.15
		if test_move(transform,motion):
			score -= 150
		for other in garden.allies:
			if other!=self:
				score -= maxf(0,46-candidate.distance_to(other.position))*3
		if kite:
			var nearest := INF
			for enemy in foes:
				nearest = minf(nearest,candidate.distance_to(enemy.position))
				var path_gap := Geometry2D.get_closest_point_to_segment(enemy.position,position,candidate).distance_to(enemy.position)
				score -= maxf(0,42-path_gap)*2
				if threatened(enemy,candidate):
					score -= 560 if support else 350
			var desired := 185.0 if support else reach*0.82
			score -= absf(nearest-desired)*(1.6 if nearest<desired else 0.8)
			if not support and nearest>reach-8:
				score -= 46
			if foes[0] is CharacterBody2D and not garden.arena.clear_path(candidate,foes[0].position):
				score -= 62
		if score>best:
			best = score
			offset_goal = candidate-hero
	return hero+offset_goal

# Keep the small terrain collider for narrow paths. Separate the wider
# sprites after steering, including stationary and channeling companions.
func separate(others: Array,delta: float) -> void:
	for other in others:
		if other==self or not is_instance_valid(other) or other.is_queued_for_deletion():
			continue
		var gap: Vector2 = position-other.position
		var distance := gap.length()
		if distance>=32.0:
			continue
		var direction := gap/distance if distance>0.001 else (Vector2.LEFT if get_instance_id()<other.get_instance_id() else Vector2.RIGHT)
		move_and_collide(direction*minf(260.0*delta,32.0-distance))

func _physics_process(delta: float) -> void:
	advance_party(delta)
	if garden.mount!=self and garden.session.state.health>0:
		separate(garden.allies,delta)
		if garden.arena.coop!=null:
			separate(garden.arena.coop.remote_pets(),delta)

func advance_party(delta: float) -> void:
	clock += delta
	cooldown -= delta
	tracer -= delta
	flash -= delta
	if absf(velocity.x)>2:
		facing = signf(velocity.x)
	queue_redraw()
	if garden.mount==self:
		if garden.session.state.health<=0:
			garden.ride(null)
		else:
			position = garden.player.position+Vector2(0,9)
			velocity = garden.player.velocity
			return
	if garden.session.state.health<=0:
		remaining = 0
		tracer = 0
		flash = 0
		focus = ""
		velocity = Vector2.ZERO
		return
	var hero: Vector2 = guard if garden.order==1 else garden.player.position
	if kind=="ghost":
		if garden.order==2:
			remaining = 0
			focus = ""
		if remaining>0:
			counter(delta)
			return
		if regroup and cooldown>0 and position.distance_to(garden.player.position)>32:
			travel(garden.player.position,delta,900)
			return
	var index: int = garden.allies.find(self)
	var melee := role=="Armored"
	var reach := float({"witch":BEAM_RANGE,"melon":235,"bell":235,"flare":235,"coal":148,"burr":180,"pumpkin":42}.get(kind,135))
	var engage_reach := 42.0 if melee else reach
	var anchor := follow_point(hero,delta,index,reach)
	var leash := 245.0*BEAM_LEASH if kind=="witch" and remaining>0 else 245.0
	if position.distance_to(hero)>leash:
		regroup = true
	if regroup and position.distance_to(hero)<86:
		regroup = false
	if regroup or garden.order==2 or role in ["Healer","Medic","Lantern","Counter"]:
		remaining = 0
		focus = ""
		travel(hero if regroup else anchor,delta)
		return
	if remaining>0 and channel(delta):
		return
	if kind=="burr" and cooldown>0:
		focus = ""
		travel(anchor,delta,245.0 if position.distance_to(hero)>90 else 90.0)
		return
	var locked := find_focus() if focus!="" else null
	if not locked:
		focus = ""
		for candidate in garden.targets(self,hero,260):
			if (kind=="burr" and candidate is StaticBody2D) or not garden.boss_engaged(candidate):
				continue
			locked = candidate
			focus = tag(candidate)
			break
	if locked:
		var distance := position.distance_to(locked.position)
		var can_roll: bool = kind=="burr" and cooldown<=0 and distance<=reach
		var close_enough: bool = distance<=engage_reach or can_roll
		if melee:
			anchor = locked.position+locked.position.direction_to(position)*24.0
		if not close_enough or not garden.visible_target(self,locked):
			anchor = locked.position if melee else locked.position+locked.position.direction_to(position)*reach*0.72
		elif cooldown<=0:
			var foe := locked
			goal = foe.position
			if goal.x!=position.x:
				facing = signf(goal.x-position.x)
			if kind=="coal" and distance>36:
				travel(goal,delta)
				return
			combat_left = garden.REGEN_DELAY
			cooldown = 1.1
			match kind:
				"witch":
					mark = goal
					remaining = 10.0
					cooldown = 25.0
					pulse = 0.5
					garden.companion_effect("witch_beam",position,Color("de97ff"))
				"bell":
					chain(foe)
				"coal","burr","flare":
					focus = tag(foe)
					mark = goal
					remaining = {"coal":3.0,"burr":0.7,"flare":2.0}[kind]
					cooldown = {"coal":4.0,"burr":10.0,"flare":5.0}[kind]
					pulse = 0.5
					if kind=="burr":
						garden.companion_effect("hound_roll",position,Color("edb670"))
						channel(delta)
						return
					if kind=="coal":
						garden.hurt_foe(foe,3.5,position,self)
					garden.companion_effect("coal_bite" if kind=="coal" else "sun_cast",position,Color.WHITE)
				_:
					var cue: String = {"melon":"seed_pop","pumpkin":"shell_hit","loom":"entangle","hazel":"grass_spell"}.get(kind,"burr_snap")
					garden.companion_effect(cue,position,Color("ffdc89"))
					tracer = 0.16
					if kind=="melon":
						cooldown = 0.9
					var damage := 7.0 if kind=="melon" or Atlas.FLORA[kind][3] in Atlas.BOSSES else 4.0
					garden.hurt_foe(foe,damage,position,self)
	var strolling: bool = focus=="" and not evading and not melee and garden.player.velocity.length()<5 and position.distance_to(hero)<120
	travel(anchor,delta,78.0 if strolling else 205.0)

func _draw() -> void:
	preload("res://scripts/companion_view.gd").paint(self)
