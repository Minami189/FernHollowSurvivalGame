extends RefCounted

# The host reserves approach lanes independently for each victim. All positions
# are transient, so loading a save or losing a player cannot leave a slot taken.
const CLOSE := ["briar","leech","boar"]
const HEAVY := ["mottle","skipper","frost_maw","rootbreaker","gardener"]
var next_attack := {}
var last_striker := {}
var refresh := 0.0
var clock := 0.0

func reset() -> void:
	next_attack.clear()
	last_striker.clear()
	clock = 0
	refresh = 0

func tick(arena: Node2D,delta: float) -> void:
	clock += delta
	refresh -= delta
	if refresh>0:
		return
	refresh = 0.22
	for id in next_attack.keys():
		if next_attack[id]<=clock:
			next_attack.erase(id)
			last_striker.erase(id)
	var groups := {}
	for foe in arena.enemies:
		foe.lane = -1
		if foe.boss or foe.neutral() or not foe.alerted or foe.attached or foe.origin=="retreat" or foe.stunned>0 or foe.grass_time>0:
			continue
		var victim: Node2D = foe.attacker if foe.valid_attacker(arena) else (arena.coop.nearest(foe.position) if arena.coop!=null else arena.player)
		if not victim or foe.position.distance_squared_to(victim.position)>380*380:
			continue
		if not groups.has(victim):
			groups[victim] = []
		groups[victim].append(foe)
	for victim in groups:
		var pack: Array = groups[victim]
		if pack.size()<2:
			continue
		var center: Vector2 = victim.position
		pack.sort_custom(func(a,b): return a.position.distance_squared_to(center)<b.position.distance_squared_to(center))
		var close := 0
		var far := 0
		for unit in pack:
			unit.lane_target = victim.get_instance_id()
			if unit.species in CLOSE:
				unit.lane = close
				close += 1
			else:
				unit.lane = far
				far += 1

func approach(foe: CharacterBody2D,victim: Node2D,arena: Node2D) -> Vector2:
	var goal := victim.position
	if (foe.lane<0 or foe.lane_target!=victim.get_instance_id()) and foe.flank_left<=0 and foe.species not in ["lantern_moth","piper"]:
		return goal
	var offset := foe.position-goal
	var range_left := offset.length()
	var heading := offset.normalized()
	var side := 1.0 if foe.lane%2==0 else -1.0
	var travel: Vector2 = victim.velocity.limit_length(180) if victim is CharacterBody2D else Vector2.ZERO
	var candidate := goal
	if foe.flank_left>0 and range_left>foe.stats.reach:
		candidate += heading.rotated(side*1.35)*minf(122,range_left*0.78)
	elif foe.species in ["lantern_moth","piper"] and foe.rest>0:
		candidate += heading.rotated(side*0.5)*185
	elif foe.species in CLOSE:
		if foe.lane>=2:
			candidate += heading.rotated(side*0.68)*minf(133,65+foe.lane*9)
		elif foe.lane==1 and range_left>foe.stats.reach:
			candidate += heading.rotated(-1.2)*foe.stats.reach*0.8
	elif foe.species in ["skipper","mottle"] and range_left>foe.stats.reach:
		candidate += travel*0.32+heading.orthogonal()*side*foe.stats.reach*0.42
	elif foe.species=="quiller" and (foe.rest>0 or not arena.clear_path(foe.position,goal)):
		candidate += heading.rotated(side*0.7)*168
	# Avoid a second set of physics rays per body per frame. The short-lived
	# offset follows its victim while the normal steering still checks walls.
	if candidate==goal:
		return goal
	if foe.lane_due<=clock:
		foe.lane_due = clock+0.16
		foe.lane_offset = candidate-goal if arena.clear_path(foe.position,candidate) and arena.clear_path(goal,candidate) else Vector2.ZERO
	return goal+foe.lane_offset

func permit(foe: CharacterBody2D,victim: Node2D,arena: Node2D) -> bool:
	var id := victim.get_instance_id()
	if foe.lane>=2 and foe.lane_target==id and foe.species in CLOSE:
		return false
	if next_attack.get(id,0.0)>clock and is_instance_valid(last_striker.get(id)) and last_striker[id]!=foe and last_striker[id].life.current>0:
		return false
	if foe.species in HEAVY:
		for other in arena.enemies:
			if other!=foe and other.species in HEAVY and other.windup>0 and other.intent==id:
				return false
	foe.intent = id
	next_attack[id] = clock+0.35
	last_striker[id] = foe
	return true

func wall_free(foe: CharacterBody2D,arena: Node2D,point: Vector2) -> bool:
	for other in arena.enemies:
		if other!=foe and other.windup>0 and other.barrier and other.target==point:
			return false
	return true
