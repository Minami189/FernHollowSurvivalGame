extends RefCounted

const Atlas = preload("res://scripts/atlas.gd")
const NEAR := 285.0
const FAR := 510.0
const HP := 200.0
const MATURITY := 3

static func maximum(species: String) -> float:
	return 150.0 if species=="leech" else HP

static func create(point: Vector2,species: String,day: int) -> Dictionary:
	return {"pos":point,"shore":point,"species":species,"hp":maximum(species),"day":day,"born":day,"lost":0,
		"provoked":false,"awake":false,"matured":false,"flash":0.0}

static func damage(world: Node2D,index: int,amount: float) -> void:
	if world.arena.field.guest():
		world.arena.coop.request("den","",world.dens[index].pos,amount)
		return
	var den: Dictionary = world.dens[index]
	if den.hp<=0 or amount<=0 or den.species=="axolotl":
		return
	den.hp = maxf(0,den.hp-amount)
	den.flash = 0.5
	den.provoked = true
	den.awake = true
	if den.hp<=0:
		world.arena.trials.den_reward()
		world.arena.trials.drop(den.shore)
		world.arena.attacked.emit("discover")
		world.arena.field.spawn_drop(world.Pack.make("wood",3),den.shore)
		for actor in world.arena.enemies:
			if actor.den_id==index and actor.origin in ["resident_den","keeper"]:
				actor.origin = "orphan"
				actor.den_id = -1
				actor.going_home = false
	else:
		call_residents(world,index)
	world.queue_redraw()

static func call_residents(world: Node2D,index: int) -> void:
	var den: Dictionary = world.dens[index]
	var occupied: int = den.lost
	for actor in world.arena.enemies:
		if actor.origin=="resident_den" and actor.den_id==index:
			occupied |= 1<<actor.slot_id
	var pit: bool = den.species=="axolotl"
	var heavy: bool = den.species in ["mottle","skipper"]
	var slots := 5 if den.provoked else 2
	if pit:
		slots = 3
	elif heavy:
		slots = 3 if den.provoked else 1
	for i in slots:
		if occupied & (1<<i):
			continue
		var spot := Vector2.INF
		for attempt in 8:
			spot = world.garden.find_space(den.shore,124,world.rng)
			if spot.is_finite() and world.arena.clear_path(den.shore,spot):
				break
			spot = Vector2.INF
		if not spot.is_finite():
			continue
		var creature: CharacterBody2D = world.spawn(den.species,spot,"resident_den")
		creature.den_id = index
		creature.slot_id = i
		creature.home = den.shore
		creature.alerted = true

static func tick(world: Node2D,spread_work := false) -> void:
	var day: int = world.session.state.day
	var hero: Vector2 = world.arena.player.position
	var claimed := {}
	if day>=5:
		for actor in world.arena.enemies:
			if actor.giant and actor.origin not in ["icefall","pioneer"]:
				claimed[actor.species] = true
	for i in world.dens.size():
		var den: Dictionary = world.dens[i]
		if den.hp<=0:
			continue
		var pit: bool = den.species=="axolotl"
		if world.arena.coop!=null:
			hero = world.arena.coop.nearest(den.shore).position
		var gap := hero.distance_to(den.shore)
		if den.day!=day:
			den.day = day
			den.lost = 0
			world.queue_redraw()
		if gap<NEAR and (not pit or world.in_region(hero,2)):
			den.awake = true
		if gap>FAR:
			den.awake = false
		if den.awake:
			call_residents(world,i)
		if day<5 or pit or den.matured or day-den.born<MATURITY:
			continue
		if not claimed.has(den.species):
			var spot: Vector2 = world.garden.find_space(den.shore,145,world.rng)
			if spot.is_finite():
				den.matured = true
				claimed[den.species] = true
				var giant: CharacterBody2D = world.spawn(den.species,spot,"founder")
				giant.enlarge()
				giant.idle = 0.01
	if world.session.state.night:
		for actor in world.arena.enemies:
			if actor.origin not in ["founder","pioneer"]:
				continue
			if actor.origin=="pioneer" and expanded_today(world,actor,day):
				continue
			if spread_work:
				if actor not in world.pending_nests:
					world.pending_nests.append(actor)
			else:
				try_nest(world,actor,day)

static func try_nest(world: Node2D,actor: CharacterBody2D,day: int) -> void:
	if actor.origin=="founder":
		settle(world,actor,day)
	elif actor.origin=="pioneer":
		expand(world,actor,day)

static func expanded_today(world: Node2D,actor: CharacterBody2D,day: int) -> bool:
	return actor.den_id>=0 and actor.den_id<world.dens.size() and world.dens[actor.den_id].born>=day

# A roaming giant remembers its last nest even if the players destroy it.
# Unlike a keeper, it remains free to roam and build again next night.
static func expand(world: Node2D,actor: CharacterBody2D,day: int) -> void:
	if expanded_today(world,actor,day):
		return
	if world.arena.field.scatter.protected(world.arena.field,actor.position):
		return
	for attempt in 6:
		var p: Vector2 = (actor.position+Vector2.RIGHT.rotated(world.rng.randf()*TAU)*world.rng.randf_range(55,195)).snapped(Vector2.ONE*40)
		if world.near_den(p,320) or Atlas.travel_lane(p) or p.distance_to(world.arena.field.ruin_position)<800:
			continue
		if world.arena.field.scatter.protected(world.arena.field,p) or not world.garden.valid(p) or not world.arena.clear_path(actor.position,p):
			continue
		actor.den_id = world.dens.size()
		world.dens.append(create(p,actor.species,day))
		world.queue_redraw()
		return

# Water geometry stays fixed for a world. Only cache terrain checks here.
static func shorelines(world: Node2D) -> Array[Dictionary]:
	var waters := world.get_node("../Waters")
	var sites: Array[Dictionary] = []
	for pool in waters.POOLS:
		var origin := Vector2(pool[0],pool[1])
		if not world.in_region(origin,0):
			continue
		for i in 32:
			var ray := Vector2.RIGHT.rotated(i*TAU/32)
			var edge := origin+ray*Vector2(pool[2],pool[3])
			var water := edge-ray*40
			var shore := (edge+ray*95).snapped(Vector2.ONE*40)
			if waters.touches_water(water) and not waters.reserved(shore) and world.in_region(shore,0):
				sites.append({"pos":water,"shore":shore})
	return sites

# Check live obstructions nearest-first. A newly built wall or a destroyed
# den can change the answer without requiring another scan of all pools.
static func bank(world: Node2D,center: Vector2,spacing: float) -> Dictionary:
	var order: Array[Vector2] = []
	for i in world.leech_banks.size():
		order.append(Vector2(center.distance_squared_to(world.leech_banks[i].pos),i))
	order.sort()
	for pair in order:
		var site: Dictionary = world.leech_banks[int(pair.y)]
		if not world.near_den(site.pos,spacing) and world.garden.valid(site.shore):
			return site.duplicate()
	return {}

static func settle(world: Node2D,actor: CharacterBody2D,day: int) -> void:
	var start := actor.position.snapped(Vector2.ONE*40)
	var best := Vector2.INF
	var minimum := INF
	var nest := create(start,actor.species,day)
	if actor.species=="leech":
		var site := bank(world,start,320)
		if site.is_empty():
			return
		best = site.shore
		if actor.position.distance_to(best)>150 or not world.arena.clear_path(actor.position,best):
			actor.waypoint = best
			actor.idle = 0
			actor.home = best
			actor.returning = true
			return
		nest.merge(site,true)
	else:
		# Only dens within the search square plus the spacing margin can
		# veto a candidate. Late journeys may have many distant nests.
		var nearby := PackedVector2Array()
		var extent := 15*40+320
		for den in world.dens:
			if den.hp>0 and den.species!="axolotl" and start.distance_squared_to(den.pos)<=2*extent*extent:
				nearby.append(den.pos)
		var zone := Atlas.REGIONAL.find(actor.species)
		for ring in range(1,16):
			for x in range(-ring,ring+1):
				for y in range(-ring,ring+1):
					if maxi(absi(x),absi(y))!=ring:
						continue
					var candidate := start+Vector2(x,y)*40
					var gap := actor.position.distance_to(candidate)
					if gap>=minimum or too_close(candidate,nearby):
						continue
					if candidate.distance_to(world.arena.field.ruin_position)<800:
						continue
					if candidate.distance_to(world.session.fire.position)<world.rules.camp_radius:
						continue
					if zone>=0 and not world.in_region(candidate,zone):
						continue
					if not Atlas.travel_lane(candidate) and world.garden.valid(candidate) and world.arena.clear_path(actor.position,candidate):
						best = candidate
						minimum = gap
			if minimum<(ring+0.5)*40:
				break
		nest.pos = best
		nest.shore = best
	if best.is_finite():
		actor.den_id = world.dens.size()
		world.dens.append(nest)
		actor.origin = "keeper"
		actor.home = best
		actor.route.clear()
		actor.returning = true
		actor.stats.roam_radius = 80
		world.queue_redraw()

static func too_close(point: Vector2,nearby: PackedVector2Array) -> bool:
	for other in nearby:
		if point.distance_squared_to(other)<320*320:
			return true
	return false
