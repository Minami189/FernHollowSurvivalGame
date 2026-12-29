extends RefCounted

const REACH := 200.0
const HALF_ANGLE := 0.34
const MAX_AURA := 144.0

static func tick(garden: Node2D,plant: StaticBody2D,delta: float) -> void:
	var h: Dictionary = plant.heat
	var stream: bool = plant.kind=="coal"
	if not plant.wild and garden.illuminated(plant.position):
		if stream and plant.cooldown<=0:
			garden.field.spawn_drop(garden.Pack.make(plant.traits.produce),plant.position+Vector2(0,28))
			plant.cooldown = 55
	h.rest = maxf(0,h.rest-delta)
	if h.left<=0 and (not stream or h.rest>0):
		return
	var foes: Array[Node2D] = []
	if plant.wild:
		for target in [garden.player]+garden.allies+garden.plants:
			if target is StaticBody2D and (target.wild or not garden.breakable(target)):
				continue
			if target.position.distance_to(plant.position)<=REACH and garden.visible_target(plant,target):
				foes.append(target)
	else:
		foes = garden.targets(plant,plant.position,REACH)
	if stream:
		if h.left<=0:
			if foes.is_empty():
				plant.warning = 0
				return
			if not plant.aim_locked():
				plant.aim = foes[0].position
			if plant.warning<=0:
				garden.begin_cast(plant,plant.aim)
				return
			plant.warning = maxf(0,plant.warning-delta)
			if plant.warning>0:
				return
			h.heading = plant.position.angle_to_point(plant.aim)
			h.left = 5.0
			garden.plant_effect.emit("fire",plant.position,Color("ff8033"))
		elif not foes.is_empty():
			h.heading = rotate_toward(h.heading,plant.position.angle_to_point(foes[0].position),delta*0.85)
		h.radius = REACH
	else:
		h.radius = minf(MAX_AURA,h.radius+delta*36)
	plant.combat_left = garden.REGEN_DELAY
	h.pulse -= delta
	if h.pulse<=0:
		h.pulse += 0.5
		var power := 3.0 if stream else 5.0
		for target in foes:
			var gap: Vector2 = target.position-plant.position
			if gap.length()>h.radius or (stream and absf(angle_difference(h.heading,gap.angle()))>HALF_ANGLE):
				continue
			if not plant.wild:
				if garden.arena.coop==null or garden.arena.coop.host:
					garden.hurt_foe(target,power*0.5*(1.05 if plant.boosted else 1.0),plant.position,plant)
			elif target==garden.player:
				garden.arena.hurt_player(power,plant.position,"cinders" if stream else "sunfire",false)
			elif target is StaticBody2D:
				garden.damage(target,power)
			else:
				garden.hit_ally(target,power)
	h.left = maxf(0,h.left-delta)
	if h.left<=0:
		h.rest = 3.0
		h.radius = 0.0
		h.pulse = 0.0

static func paint(plant: StaticBody2D) -> void:
	var h: Dictionary = plant.heat
	var color := Color("ff6332") if plant.wild else Color("ffbf44")
	if plant.kind=="flare":
		plant.draw_circle(Vector2.ZERO,h.radius,Color(color,0.15))
		plant.draw_arc(Vector2.ZERO,h.radius,0,TAU,48,Color(color,0.85),2)
		for i in 26:
			var ray := Vector2.RIGHT.rotated(i*2.4+plant.motion*0.4)
			plant.draw_rect(Rect2(ray*h.radius-Vector2(2,2+sin(i+plant.motion*6)*5),Vector2(4,5)),Color("fff498"))
	else:
		var origin := Vector2(0,-11)
		for i in 82:
			var t := fposmod(plant.motion*1.95+i*0.618,1)
			var ray := Vector2.RIGHT.rotated(h.heading+sin(i*34.0+plant.motion*2)*HALF_ANGLE)
			var point := origin*(1-t)+ray*t*REACH
			var size := 2+roundi(6*(1-t))
			plant.draw_rect(Rect2(point.round(),Vector2.ONE*size),[Color("fff599"),color,Color("ee4a24")][i%3])
