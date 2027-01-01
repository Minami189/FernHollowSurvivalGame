extends RefCounted

const Atlas = preload("res://scripts/atlas.gd")
const TIMES := {"rootbreaker":[1.2,0.9],"lantern_moth":[1.0,4.5],"piper":[1.5,5.0],"gardener":[0.95,1.75]}
const COST := {"rootbreaker":3,"lantern_moth":2,"piper":3,"gardener":5}
const CALL := {"rootbreaker":"burr_snap","lantern_moth":"bud_charge","piper":"whisper","gardener":"growl"}
const MARK := 2.0

static func setup(actor: CharacterBody2D) -> void:
	actor.stats.windup = TIMES[actor.species][0]
	actor.stats.recovery = TIMES[actor.species][1]
	actor.special = {"face":Vector2.DOWN,"distract":0.0,"wait":0.0,"mark":Vector2.INF,"scan":0.0}
	match actor.species:
		"lantern_moth":
			actor.special.merge({"patch":Vector2.ZERO,"left":0.0})
		"piper":
			actor.special.merge({"escort":"","call":0.0})
		"gardener":
			actor.special.merge({"buds":[],"left":0.0,"bloom":2.0})

static func receive(actor: CharacterBody2D,source: Vector2,player_hit: bool) -> float:
	if actor.species=="piper" and actor.windup>0 and not actor.barrier:
		actor.windup = 0.0
		actor.rest = actor.stats.recovery
		actor.special.escort = ""
	if actor.species!="rootbreaker":
		return 1.0
	if player_hit:
		actor.special.distract = 3.0
		actor.special.mark = Vector2.INF
	var dot: float = actor.special.face.dot(actor.position.direction_to(source))
	if dot<=-0.5:
		if actor.windup>0:
			actor.windup = 0
			actor.barrier = false
			actor.rest = actor.stats.recovery
		return 1.75
	return 0.5 if dot>=0.5 else 1.0

static func hunt(actor: CharacterBody2D,arena: Node2D,delta: float,focus: Node2D) -> Node2D:
	var data: Dictionary = actor.special
	data.distract = maxf(0,data.distract-delta)
	data.wait = maxf(0,data.wait-delta)
	data.scan -= delta
	if actor.windup>0:
		return focus
	if data.distract<=0 and not (focus is CharacterBody2D and focus.get("kind")=="pumpkin"):
		if data.scan<=0 or data.mark!=Vector2.INF:
			var marked: Node2D
			var best := 380.0
			for plant in arena.garden.defenses:
				if plant.kind not in Atlas.FLORA or plant.wild or plant.hp<=0 or plant.position.distance_to(arena.player.position)>360:
					continue
				var d: float = plant.position.distance_to(actor.position)
				if d<best and (data.mark==Vector2.INF or data.mark==plant.position):
					marked = plant
					best = d
			data.scan = 0.35
			if marked:
				if data.mark!=marked.position:
					arena.get_node("../Effects").world_sound("burr_snap",marked.position)
					data.wait = MARK
				data.mark = marked.position
				focus = marked
			else:
				data.mark = Vector2.INF
		if data.mark==Vector2.INF and focus is StaticBody2D:
			focus = arena.player
	else:
		data.mark = Vector2.INF
	if actor.rest<=0:
		data.face = actor.position.direction_to(focus.position)
	return focus

static func start(actor: CharacterBody2D,arena: Node2D) -> void:
	var hero: CharacterBody2D = arena.player
	if actor.species=="lantern_moth" and actor.target==hero.position:
		var lead := hero.velocity.limit_length(175)*0.72
		if arena.clear_path(hero.position,hero.position+lead):
			actor.target += lead
	elif actor.species=="piper":
		var best := 355.0
		actor.special.escort = ""
		for ally in arena.enemies:
			if ally.species in Atlas.WILD and ally.alerted and ally.origin=="wave":
				var d := actor.position.distance_to(ally.position)
				if d<best:
					best = d
					actor.special.escort = str(ally.name)
		if actor.special.escort=="":
			actor.windup = 0
			actor.rest = 1.0
			return
	arena.get_node("../Effects").world_sound(CALL[actor.species],actor.position)

static func finish(actor: CharacterBody2D,arena: Node2D) -> void:
	if actor.species=="lantern_moth":
		actor.special.patch = actor.target
		actor.special.left = 3.0
	elif actor.species=="piper":
		var escort := arena.get_node_or_null(NodePath(actor.special.escort))
		if escort and escort.get("species") in Atlas.WILD:
			escort.flank_left = 4.0
			actor.special.call = 4.0

static func advance(actor: CharacterBody2D,arena: Node2D,delta: float) -> bool:
	var d: Dictionary = actor.special
	if actor.species=="piper":
		d.call = maxf(0,d.call-delta)
		if actor.windup>0 and not actor.barrier and not arena.clear_path(actor.position,arena.player.position):
			actor.windup = 0
			actor.rest = actor.stats.recovery
			d.escort = ""
			return true
	if actor.species!="gardener" or actor.windup>0 or not actor.alerted:
		return false
	var hero: Vector2 = arena.player.position
	if actor.position.distance_to(hero)>340 or not arena.clear_path(actor.position,hero):
		return false
	d.bloom -= delta
	if d.bloom<=0 and d.left<=0:
		d.bloom = 9.0
		d.left = 5.4
		# Two short parallel runs leave the axis towards the Gardener open.
		d.vertical = absf(hero.x-actor.position.x)<absf(hero.y-actor.position.y)
		var axis := Vector2.RIGHT if d.vertical else Vector2.DOWN
		for side in [-1,1]:
			var point: Vector2 = (hero+axis*side*76).round()
			if arena.clear_path(hero,point):
				d.buds.append(point)
		arena.get_node("../Effects").world_sound("entangle",actor.position)
	return d.left>4.0 and not d.buds.is_empty()
