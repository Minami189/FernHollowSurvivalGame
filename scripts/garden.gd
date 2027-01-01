extends Node2D

signal healed(target: Node2D)
signal ally_hurt(loss: float,point: Vector2)
signal plant_effect(cue: String, point: Vector2, tint: Color)

const Plant = preload("res://scripts/plant.gd")
const Pack = preload("res://scripts/pack.gd")
const Atlas = preload("res://scripts/atlas.gd")
static var TYPES := ["light_plant","pumpkin","melon","post"]+Atlas.EXTRA+Atlas.KITS.keys()
var allies: Array[Node2D] = []
@export var ally_limit := 2
@onready var base_limit: int = ally_limit
var hp_bonus := 0
var serial := 0
@export var support_radius := 148.0
@export var healing_rate := 2.0
@export var protection := 0.25
var order := 0
const ORDERS := ["Follow","Guard","Passive"]
const LIGHT := 144.0
const RANGE := 220.0
const PLANT_DROP_CHANCE := 0.60
const GRID := 40
var vertical := false
var panels := {}
var defenses: Array[Plant] = []
var floors := {}

# Keep the saved grid key stable. Move the wall and its physics to the
# common edge of the floor run, carrying the alignment through gaps in paving.
func edge_shift(point: Vector2,axis: Vector2,ignore: Node2D = null) -> Vector2:
	var normal := Vector2(axis.y,axis.x)
	var sides := 0
	for sign_value in [-1,1]:
		var cell := point
		while true:
			if floors.has(cell+normal*GRID):
				sides |= 1
			if floors.has(cell-normal*GRID):
				sides |= 2
			cell += axis*GRID*sign_value
			if not panels.has(cell) or panels[cell]==ignore:
				break
	# The collider is 16 wide. Its inner face, not its center, meets the floor.
	var inset := GRID/2-8
	return normal*inset if sides==1 else -normal*inset if sides==2 else Vector2.ZERO

func fit_panel(panel: Plant,ghost := false) -> void:
	var ignore: Node2D = moving if ghost else null
	var mask := panel_mask(panel.position,ignore)
	panel.snap_panel(mask,ghost)
	var offset := Vector2.ZERO
	if panel.angle==0 or panel.branches:
		offset += edge_shift(panel.position,Vector2.RIGHT,ignore)
	if panel.angle!=0:
		offset += edge_shift(panel.position,Vector2.DOWN,ignore)
	panel.align_edge(offset)

func near_panel(point: Vector2) -> bool:
	var center := point.snapped(Vector2.ONE*GRID)
	for x in range(-2,3):
		for y in range(-2,3):
			if panels.has(center+Vector2(x,y)*GRID):
				return true
	return false

func piece(kind: String) -> bool:
	return kind in Atlas.PANELS or kind in Atlas.FLOORS

func toggle_door(point: Vector2,peer := 1) -> void:
	for door in plants:
		if door.kind!="door_kit" or (door.position!=point and door.footprint()!=point):
			continue
		if field.guest():
			arena.coop.request("door","",door.position)
			return
		if door.fuel>0:
			var bodies: Array = arena.enemies+allies+[player]
			if arena.coop!=null:
				bodies.append_array(arena.coop.bodies.values())
			for body in bodies:
				var shape := body.get_node_or_null("Shape") as CollisionShape2D
				var radius: float = shape.shape.radius*shape.scale.x if shape and shape.shape is CircleShape2D else 10.0
				for part in door.get_children():
					if part.disabled:
						continue
					var box := Rect2(door.position+part.position-part.shape.size/2,part.shape.size)
					var nearest: Vector2 = body.position.clamp(box.position,box.end)
					if nearest.distance_squared_to(body.position)<radius*radius:
						if peer==1:
							field.tell("Doorway blocked")
						else:
							arena.coop.vault_notice.rpc_id(peer,"Doorway blocked")
						return
		door.configure_piece(door.angle!=0,door.fuel==0)
		$"../Effects".world_sound("door_open" if door.fuel>0 else "door_close",door.footprint())
		changed()
		if arena.coop!=null:
			arena.coop.sync_world()
		return
@onready var field := $"../Foraging"
@onready var arena := $"../Combat"
@onready var player := $"../Player"
@onready var session := $"../Session"
var wilting: Array = []
const REGEN_DELAY := 5.0
var plants: Array[Plant] = []
var active := false
var wires := preload("res://scripts/light_wire.gd").new()
var pointer := Vector2.ZERO
var plant_boxes: Array[Plant] = []
var box_highlight := Vector2.INF
var choice := 0
var moving: Plant
var preview: Node2D
var moving_fire := false

var mount: Node2D

func ride(pet: Node2D) -> void:
	if pet!=null and (pet not in allies or pet.kind!="light_plant" or pet.hp<=0 or session.state.health<=0):
		return
	mount = null if pet==mount else pet
	player.riding = mount!=null
	if mount:
		mount.position = player.position+Vector2(0,9)

func party_snapshot() -> Dictionary:
	var records := []
	for pet in allies:
		records.append([pet.kind,pet.position,pet.guard,pet.hp,pet.cooldown,str(pet.name),pet.route.duplicate(),pet.repath,pet.skill_snapshot()])
	return {"mount":str(mount.name) if is_instance_valid(mount) else "","hart_cooldown":player.hart_cooldown,"bush":player.shield_time,"serial":serial,"order":order,"pets":records,
		"grass":player.grass_time,"slow":player.slow_time}

func restore_party(data: Dictionary) -> void:
	ride(null)
	for pet in allies:
		remove_child(pet)
		pet.queue_free()
	allies.clear()
	player.shield_time = clampf(data.get("bush",0.0),0,player.SHIELD_SECONDS)
	player.hart_cooldown = clampf(data.get("hart_cooldown",player.shield_time+18.0 if player.shield_time>0 else 0.0),0,player.HART_COOLDOWN)
	player.grass_time = data.get("grass",0.0)
	player.slow_time = data.get("slow",0.0)
	queue_redraw()
	serial = data.get("serial",0)
	order = data.get("order",0)
	for row in data.get("pets",[]):
		var pet := add_pet(row[0],row[1],row[5])
		pet.guard = row[2]
		pet.hp = row[3]
		pet.cooldown = row[4]
		pet.route = row[6]
		pet.repath = row[7]
		if row.size()>8:
			pet.restore_skill(row[8])
		if data.get("mount","")==row[5]:
			ride(pet)

const PLANTED_DAYS := 6
const OLD_PLANTED_DAYS := 2

func lifetime_extension(record: Dictionary) -> float:
	# Old saves stored an absolute deadline (or packed time) based on two cycles.
	if record.has("planted_days"):
		return 0.0
	return (PLANTED_DAYS-OLD_PLANTED_DAYS)*session.state.tuning.cycle_seconds

func snapshot() -> Array:
	var result := []
	for plant in plants:
		result.append([plant.kind,plant.position,plant.wild,plant.hp,plant.fuel,plant.cooldown,plant.warning,plant.aim,plant.angle,plant.heat.duplicate(),plant.facing_left,plant.production_left])
		if plant.combat_left>0:
			result.back()[9].combat_left = plant.combat_left
		if plant.kind=="post":
			result.back().append(plant.post_on)
			if plant.wire_from.is_finite():
				result.back().append(plant.wire_from)
		elif plant.kind in Atlas.CONTAINERS:
			result.back().append(plant.chest_id)
		elif breakable(plant):
			result.back()[9].planted_days = PLANTED_DAYS
			result.back().append(plant.decay_at)
	return result

func restore(records: Array) -> void:
	wires.start = Vector2.INF
	cancel()
	for plant in plants.duplicate():
		remove(plant)
	for row in records:
		var key: String = row[12] if row[0] in Atlas.CONTAINERS and row.size()>12 else str(row[1])
		var plant := spawn(row[0],row[1],row[2],key)
		plant.hp = row[3]
		plant.fuel = row[4]
		if row[0]=="post" and row.size()>12:
			plant.post_on = row[12]
			if row.size()>13:
				plant.wire_from = row[13]
		elif breakable(plant) and row.size()>12:
			plant.decay_at = row[12]+lifetime_extension(row[9])
		plant.cooldown = row[5]
		plant.warning = row[6]
		plant.aim = row[7]
		plant.facing_left = row[10] if row.size()>10 else (plant.aim!=Vector2.ZERO and plant.aim.x<plant.position.x)
		plant.angle = row[8] if row.size()>8 else 0.0
		if piece(plant.kind):
			plant.configure_piece(plant.angle!=0,plant.fuel>0)
		if row.size()>9:
			plant.heat = row[9].duplicate()
			plant.combat_left = plant.heat.get("combat_left",0.0)
			plant.heat.erase("combat_left")
			plant.heat.erase("planted_days")
		if row.size()>11:
			plant.production_left = row[11]
	refresh_panels()

func find_space(center: Vector2, radius: int, rng: RandomNumberGenerator, keep_lane := false) -> Vector2:
	for attempt in 80:
		var p := (center+Vector2(rng.randi_range(-radius,radius),rng.randi_range(-radius,radius))).snapped(Vector2.ONE*GRID)
		if valid(p) and (not keep_lane or not Atlas.travel_lane(p)):
			return p
	return Vector2.INF

func recall(unit: Node2D) -> bool:
	var mobile := unit in allies
	if not mobile and (unit not in plants or unit.wild or unit.kind not in Atlas.FLORA):
		return false
	var stack := Pack.make(Atlas.hybrid(unit.kind) if mobile else unit.kind)
	stack.ally_hp = unit.hp
	stack.ally_max = unit.maximum
	stack.ally_rest = maxf(0,unit.cooldown)
	stack.ally_combat = unit.combat_left
	if not mobile:
		stack.planted_days = PLANTED_DAYS
		stack.plant_life = maxf(0,unit.decay_at-field.world_seconds())
	if not field.bag.insert(stack):
		return false
	if mobile:
		if mount==unit:
			ride(null)
		allies.erase(unit)
		remove_child(unit)
		unit.queue_free()
	else:
		if field.guest():
			arena.coop.request("remove","",unit.position)
		remove(unit)
	field.discover()
	field.tell(Pack.CATALOG[stack.id].title+" returned to pack")
	return true

func restore_ally(unit: Node2D,stack: Dictionary) -> void:
	if unit is Plant and stack.has("plant_life"):
		unit.decay_at = minf(unit.decay_at,field.world_seconds()+stack.plant_life+lifetime_extension(stack))
	if stack.has("ally_hp"):
		unit.hp = minf(unit.hp,stack.ally_hp+maxf(0,unit.maximum-stack.ally_max))
		unit.cooldown = stack.ally_rest
		unit.combat_left = stack.get("ally_combat",0.0)

func summon(id: String,stack := {}) -> bool:
	if not Atlas.ROLES.has(id):
		return false
	var remaining: int = field.pet_recovery(stack)
	if remaining>0:
		field.tell("Recovering • "+field.recovery_text(remaining))
		return false
	if allies.size()>=ally_limit:
		field.tell("Companion limit")
		return false
	var point := find_space(player.position,96,field.scatter.rng)
	if not point.is_finite():
		field.tell("Need open ground")
		return false
	var ally := add_pet(id,point)
	restore_ally(ally,stack)
	field.summoned_once = true
	field.tell(Pack.CATALOG[Atlas.hybrid(id)].title+" joined • "+Atlas.ROLES[id])
	return true

func add_pet(id: String,point: Vector2,key := "") -> Node2D:
	var pet := preload("res://scripts/companion.gd").new()
	if key.is_empty():
		serial += 1
		key = "Companion%d"%serial
	pet.name = key
	pet.position = point
	pet.kind = id
	pet.guard = player.position
	add_child(pet)
	allies.append(pet)
	return pet

func clear_of_plants(p: Vector2, gap: float) -> bool:
	for plant in plants:
		if p.distance_to(plant.position)<gap:
			return false
	return true

func valid(p: Vector2,kind := "") -> bool:
	if p.distance_to(field.Gourmet.BOOK)<104 or arena.trials.progress.landing(p)>=0 or arena.trials.progress.near(p)>=0:
		return false
	if $"../Waters".reserved(p) or get_parent().highlands.reserved(p):
		return false
	if p.snapped(Vector2.ONE*GRID)!=p or not Atlas.BOUNDS.grow(-35).has_point(p):
		return false
	for point in [session.fire.position if session.fire.visible else Vector2.INF,field.ruin_position]:
		if p.distance_to(point)<55:
			return false
	for key in field.local_sites(p,175):
		var site: Dictionary = field.sites[key]
		if site.get("cleared",false):
			continue
		if site.get("fixed",false) and absf(site.pos.x-p.x)<60 and site.pos.y>p.y and site.pos.y-p.y<135:
			return false
		if (site.wait<=0 or site.get("fixed",false)) and p.distance_to(site.pos)<maxf(field.site_radius(site),10)+28:
			return false
	for drop in field.drops.values():
		if p.distance_to(drop.pos)<30:
			return false
	for actor in arena.enemies+allies+[player]:
		if p.distance_to(actor.position)<38:
			return false
	if $"../Wilderness".near_den(p,54):
		return false
	var build := kind=="post" or (kind in Atlas.KITS and kind not in Atlas.FLOORS)
	for existing in plants:
		if build and existing.kind in Atlas.FLOORS and existing.position==p:
			continue
		if p.distance_squared_to(existing.position)<GRID*GRID:
			return false
	return true

func spawn(kind: String, p: Vector2, wild: bool, storage_key := "") -> Plant:
	var plant := Plant.new()
	plant.setup(kind,wild)
	if kind in Atlas.CONTAINERS:
		plant.chest_id = storage_key if storage_key!="" else Crypto.new().generate_random_bytes(12).hex_encode()
		if kind=="plant_box" and not plant.chest_id.begins_with(Pack.BOX_PREFIX):
			plant.chest_id = Pack.BOX_PREFIX+plant.chest_id
		field.register_storage(plant.chest_id)
		if kind=="plant_box":
			plant_boxes.append(plant)
	if breakable(plant):
		plant.decay_at = field.world_seconds()+PLANTED_DAYS*session.state.tuning.cycle_seconds
		plant.maximum = plant.maximum*2+hp_bonus
		plant.hp = plant.maximum
	plant.position = p
	plant.phase = fposmod(p.x*0.037+p.y*0.073,TAU)
	add_child(plant)
	plants.append(plant)
	changed()
	return plant

func panel_mask(point: Vector2,ignore: Node2D = null) -> int:
	var mask := 0
	var bit := 1
	for dir in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		var neighbor = panels.get(point+dir*GRID)
		if neighbor and neighbor!=ignore:
			mask |= bit
		bit <<= 1
	return mask

func refresh_panels() -> void:
	for panel in panels.values():
		fit_panel(panel)

func changed() -> void:
	queue_redraw()
	wires.points.clear()
	panels.clear()
	defenses.clear()
	floors.clear()
	for plant in plants:
		if plant.kind in Atlas.PANELS or breakable(plant):
			defenses.append(plant)
		if plant.kind in ["plant_box","post"]:
			wires.points[plant.position] = plant
		if plant.kind in Atlas.FLOORS:
			floors[plant.position] = plant
		if plant.kind in Atlas.PANELS:
			panels[plant.position] = plant
	refresh_panels()
	arena.dirty = true
	for actor in arena.enemies:
		actor.route.clear()
		actor.repath = 0

func remove(plant: Plant) -> void:
	if plant==moving:
		cancel()
	if plant.kind=="plant_box":
		plant_boxes.erase(plant)
	plants.erase(plant)
	remove_child(plant)
	plant.queue_free()
	changed()

func breakable(plant: Plant) -> bool:
	return not plant.wild and plant.kind not in Atlas.KITS and plant.kind!="post"

func damage(plant: Plant, amount: float,local_hit := true) -> void:
	if local_hit and plant.wild and plant.hp>0 and amount>0:
		field.learned["fought_"+plant.kind] = true
	if field.guest() and plant.wild:
		arena.coop.request("plant","",plant.position,amount)
		return
	if plant.kind in Atlas.PANELS and amount>0:
		if not field.guest() and plant.collision_layer!=0:
			plant.hp -= amount
			$"../Effects".world_sound("masonry_hit" if plant.kind=="stone_wall" else "timber_hit",plant.footprint())
			plant.queue_redraw()
			if plant.hp<=0:
				remove(plant)
		return
	if plant.kind in Atlas.KITS or plant.kind=="post" or amount<=0:
		return
	if plant.wild:
		amount *= arena.sun_multiplier(plant)
	if plant.kind=="pumpkin" and plant.boosted:
		amount /= 1.05
	if plant.kind=="flare":
		plant.heat.left = 5.0
		plant.heat.radius = maxf(36,plant.heat.radius)
	var loss := minf(plant.hp,amount)
	if plant.wild and loss>0:
		$"../Effects".impacts.burst(plant.position-Vector2(0,12),field.player.position.direction_to(plant.position),loss,plant.get_instance_id())
	plant.combat_left = REGEN_DELAY
	plant.hp -= amount
	if not plant.wild and loss>0 and not field.guest():
		report_ally_hit(loss,plant.position)
	plant.flash = 0.5
	if plant.hp<=0:
		if plant.wild:
			$"../Wilderness".reseed(plant)
		if plant.kind in Atlas.FLORA and not field.guest():
			$"../Effects".world_sound("wilt",plant.position)
			wilting.append({"point":plant.position,"kind":plant.kind,"left":3.0,"drop":randf()<PLANT_DROP_CHANCE})
		remove(plant)

func visible_target(source: CollisionObject2D, target: CollisionObject2D) -> bool:
	if target is CharacterBody2D and target.is_in_group("briars") and (target.collision_layer==0 or (source!=player and target.neutral())):
		return false
	var ray := PhysicsRayQueryParameters2D.create(source.position,target.position,1,[source.get_rid(),target.get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func shines(plant: Plant) -> bool:
	return not plant.wild and (plant.traits.get("light",false) or (plant.fuel>0 and (plant.kind=="fire_kit" or (plant.kind=="post" and plant.post_on and session.state.night))))

func light_allies() -> Array:
	return allies if arena.coop==null else allies+arena.coop.remote_pets()

func in_light(point: Vector2, include_lantern := true) -> bool:
	if arena.implants.lit(arena,point):
		return true
	for pet in light_allies():
		if pet.kind=="flare" or (include_lantern and pet.kind=="light_plant"):
			for center in pet.lights():
				if point.distance_to(center)<=LIGHT:
					return true
	for plant in plants:
		if shines(plant) and point.distance_to(plant.position)<=light_radius(plant):
			return true
	return false

func light_radius(plant: Plant) -> float:
	return session.state.tuning.light_radius if plant.kind=="fire_kit" else (LIGHT*1.05 if plant.boosted else LIGHT)

func illuminated(p: Vector2, include_lantern := true) -> bool:
	var s = session.state
	return Atlas.in_cave(p) or not s.night or (session.fire.visible and s.fuel>0 and p.distance_to(session.fire.position)<=s.tuning.light_radius) or in_light(p,include_lantern)

func taunting_pet(actor: Node2D) -> Node2D:
	if order!=2 and session.state.health>0:
		for pet in allies:
			if pet.kind=="pumpkin" and actor.position.distance_to(pet.position)<=160 and visible_target(actor,pet):
				return pet
	if arena.coop!=null and arena.coop.host:
		for id in arena.coop.companions:
			var owner: Dictionary = arena.coop.roster.get(id,{})
			if owner.get("hp",0)<=0 or owner.get("passive",false):
				continue
			for pet in arena.coop.companions[id]:
				if pet.kind=="pumpkin" and pet.hp>0 and actor.position.distance_to(pet.position)<=160 and visible_target(actor,pet):
					return pet
	return null

func targets(source: Node2D,center: Vector2,radius: float) -> Array[Node2D]:
	var found: Array[Node2D] = []
	for foe in arena.enemies+plants:
		if foe is Plant and not foe.wild:
			continue
		if foe.position.distance_to(center)<=radius and visible_target(source,foe):
			found.append(foe)
	found.sort_custom(func(a: Node2D,b: Node2D) -> bool: return center.distance_squared_to(a.position)<center.distance_squared_to(b.position))
	return found

func boss_engaged(foe: Node2D) -> bool:
	if not (foe is CharacterBody2D and foe.boss):
		return true
	return Atlas.inside(foe,player.position)

func hurt_foe(foe: Node2D,power: float,source := Vector2.INF,attacker: Node2D = null) -> float:
	if foe is Plant:
		var before: float = foe.hp
		damage(foe,arena.trials.damage(power,false),false)
		return before-maxf(0,foe.hp)
	var before: float = foe.life.current
	arena.strike(foe,power,false,source,false,false,attacker)
	return before-maxf(0,foe.life.current)

func protect_player() -> bool:
	if player.shield_time>0:
		return true
	if player.hart_cooldown>0:
		return false
	for pet in allies:
		if pet.kind=="hazel" and pet.hp>0:
			player.shield_time = player.SHIELD_SECONDS
			player.hart_cooldown = player.HART_COOLDOWN
			companion_effect("grass_spell",player.position,Color("baf877"))
			return true
	return false

func heal_ally(target: Node2D,amount: float) -> void:
	var maximum: float = target.maximum
	if amount>0 and target.hp>0 and target.hp<maximum:
		target.hp = minf(maximum,target.hp+amount)
		target.queue_redraw()
		healed.emit(target)

func passive_time(unit: Node2D,delta: float) -> float:
	var blocked := minf(delta,unit.combat_left)
	unit.combat_left = maxf(0,unit.combat_left-delta)
	return (delta-blocked)*(1.1 if arena.trials.count("Overgrowth") else 1.0)

func heal_circle(center: Vector2,radius: float,amount: float,passive := false) -> void:
	if session.state.health>0 and player.position.distance_to(center)<=radius:
		session.state.heal(amount)
	for pet in allies:
		if pet.position.distance_to(center)<=radius:
			if passive and (pet.combat_left>0 or not illuminated(pet.position,pet.kind!="light_plant")):
				continue
			heal_ally(pet,amount)

func supported(point: Vector2,role: String) -> bool:
	for pet in allies:
		if pet.role==role and pet.position.distance_to(point)<=support_radius:
			return true
	return false

func damage_factor(point: Vector2) -> float:
	return 1.0-protection if supported(point,"Protector") else 1.0

func companion_effect(cue: String,point: Vector2,tint: Color) -> void:
	if arena.coop==null:
		if cue.begins_with("heal_"):
			$"../Effects".petals(point,cue.trim_prefix("heal_"))
		else:
			plant_effect.emit(cue,point,tint)
	else:
		arena.coop.companion_effect(cue,point,tint)

func tend_party(delta: float) -> void:
	var life = session.state
	if life.health>0 and supported(player.position,"Healer"):
		if life.health<life.life.maximum:
			companion_effect("heal_reed",player.position,Color.WHITE)
		life.heal(delta*healing_rate)
	for pet in allies:
		var seconds := passive_time(pet,delta)
		if seconds>0 and pet.hp<pet.maximum and illuminated(pet.position,pet.kind!="light_plant"):
			var rate := 1.0+healing_rate if supported(pet.position,"Healer") else 1.0
			heal_ally(pet,rate*seconds)
	for rose in allies:
		if life.health<=0 or rose.kind!="balm":
			continue
		rose.pulse -= delta
		if rose.pulse<=0.000001:
			rose.pulse += 2.0
			if player.position.distance_to(rose.position)<=support_radius and life.health<life.life.maximum:
				companion_effect("heal_balm",player.position,Color.WHITE)
			heal_circle(rose.position,support_radius,5,true)

func tick_wilting(delta: float) -> void:
	if wilting.is_empty():
		return
	for i in range(wilting.size()-1,-1,-1):
		var row: Dictionary = wilting[i]
		if row.left>0 and row.left<=delta and not field.guest():
			$"../Effects".world_sound("sprout" if row.drop else "puff",row.point)
		row.left -= delta
		if row.left<=-0.38:
			if row.drop and not field.guest():
				field.spawn_drop(Pack.make(row.kind),row.point)
			wilting.remove_at(i)
	queue_redraw()

var collection_delay := 0.0

func collect_extracts(box: Plant) -> void:
	if field.guest() or (arena.coop!=null and arena.coop.editors.has(box.chest_id)):
		return
	var stock: Pack = field.storage.get(box.chest_id)
	if not stock or not stock.extracts_only:
		return
	for key in field.drops.keys():
		var drop: Dictionary = field.drops[key]
		if drop.has("remaining") or box.position.distance_squared_to(drop.pos)>Atlas.BOX_RADIUS*Atlas.BOX_RADIUS:
			continue
		if stock.insert(drop.item):
			field.drops.erase(key)
			field.queue_redraw()

func produce(plant: Plant,delta: float) -> void:
	if plant.wild or plant.hp<=0 or plant.kind not in Atlas.FLORA or field.guest():
		return
	plant.production_left -= delta
	while plant.production_left<=0.000001:
		plant.production_left += Plant.PRODUCTION_INTERVAL
		field.harvest_drop(Atlas.FLORA[plant.kind][1],plant.position+Vector2.DOWN*28)

func _physics_process(delta: float) -> void:
	tick_wilting(delta)
	tend_party(delta)
	var ferns: Array[Plant] = []
	var defense_points := PackedVector2Array()
	for ally in allies:
		defense_points.append(ally.position)
	var now: float = field.world_seconds()
	collection_delay -= delta
	var collect: bool = collection_delay<=0 and not field.guest()
	if collect:
		collection_delay = 1.0
	var expired: Array[Plant] = []
	for source in plants:
		if piece(source.kind):
			continue
		if source.decay_at>0 and now>=source.decay_at and not field.guest():
			expired.append(source)
			continue
		produce(source,delta)
		if collect and source.kind=="plant_box":
			collect_extracts(source)
		if breakable(source):
			defense_points.append(source.position)
		if source.kind=="loom" and not source.wild:
			ferns.append(source)
	if collect:
		wires.refuel(self)
	for plant in expired:
		wilting.append({"point":plant.position,"kind":plant.kind,"left":3.0,"drop":false})
		$"../Effects".world_sound("wilt",plant.position)
		remove(plant)
	for plant in plants:
		plant.boosted = false
		if plant.wild or plant.kind=="loom" or plant.kind not in Atlas.FLORA:
			continue
		for fern in ferns:
			if fern.position.distance_to(plant.position)<=fern.traits.aura:
				plant.boosted = true
				break
	if field.opened and active:
		cancel()
	for plant in plants.duplicate():
		if not plant.is_inside_tree() or piece(plant.kind):
			continue
		var shared_shooter: bool = arena.coop!=null and plant.wild and plant.kind in ["melon","balm"]
		var shared_active: bool = shared_shooter and arena.coop.host and arena.coop.active_at(plant.position)
		if not shared_active and plant.wild and plant.warning<=0 and plant.position.distance_squared_to(player.position)>1100000 and not near_defense(plant.position,defense_points):
			continue
		if plant.kind in Atlas.FLORA:
			plant.animate(delta)
		if plant.kind=="burr":
			plant.angle = fmod(plant.angle+delta*1.7,TAU)
		var rate := 1.05 if plant.boosted and plant.kind=="coal" else 1.0
		plant.cooldown = maxf(0,plant.cooldown-delta*rate)
		plant.flash = maxf(0,plant.flash-delta)
		plant.beam = maxf(0,plant.beam-delta)
		if plant.kind in ["fire_kit","kitchen_kit"]:
			plant.animate(delta)
		if (plant.kind=="fire_kit" and not field.guest()) or (plant.kind=="post" and plant.post_on and session.state.night):
			plant.fuel = maxf(0,plant.fuel-delta*session.speed)
			if plant.fuel<0.00001:
				plant.fuel = 0.0
		plant.powered = shines(plant)
		if not plant.wild and plant.kind in Atlas.FLORA:
			var seconds := passive_time(plant,delta)
			if seconds>0 and plant.hp<plant.maximum and not field.guest() and illuminated(plant.position):
				heal_ally(plant,seconds)
		if plant.kind in ["coal","flare"]:
			preload("res://scripts/fire_flora.gd").tick(self,plant,delta)
		elif plant.wild:
			if shared_shooter and not arena.coop.host:
				# Only the host locks aim, launches bullets and tests collisions.
				plant.warning = maxf(0,plant.warning-delta)
			else:
				hostile(plant,delta)
		elif plant.kind=="hazel" or plant.traits.has("range"):
			var lit := illuminated(plant.position)
			if lit or plant.in_flight() or plant.kind=="hazel" or plant.traits.get("night_fire",false):
				defend(plant,delta)
			else:
				plant.warning = 0
		elif illuminated(plant.position):
			if plant.cooldown<=0:
				if plant.traits.has("heal") and plant.position.distance_to(player.position)<=125 and session.state.health>0:
					if session.state.health<session.state.life.maximum:
						$"../Effects".petals(player.position,plant.kind)
					session.state.heal(plant.traits.heal*(1.05 if plant.boosted else 1.0))
					plant.cooldown = 2.5
		plant.queue_redraw()

func touches_burr(plant: Plant,point: Vector2) -> bool:
	var offset := point-plant.position
	if offset.length()<=29:
		return true
	for i in 4:
		if offset.distance_to(plant.burr_offset(i))<=22:
			return true
	return false

func begin_cast(plant: Plant, point: Vector2) -> void:
	plant.aim = plant.position if plant.kind=="pumpkin" else point
	plant.facing_left = point.x<plant.position.x
	plant.combat_left = REGEN_DELAY
	plant.warning = plant.windup()
	plant_effect.emit("bud_charge",plant.position,Color.WHITE)

func release(plant: Plant) -> void:
	plant.combat_left = REGEN_DELAY
	var cue: String = {"pumpkin":"thump","balm":"swing","bell":"thunder","burr":"burr_snap","hazel":"grass_spell","loom":"entangle"}.get(plant.kind,"seed_pop")
	plant.beam = 0.32 if plant.kind=="pumpkin" else 0.24 if plant.kind=="bell" else 0.13
	plant_effect.emit(cue,plant.aim,Color(Atlas.FLORA[plant.kind][5]))

func near_defense(point: Vector2,defense_points: PackedVector2Array) -> bool:
	for ally in defense_points:
		if point.distance_squared_to(ally)<44100:
			return true
	return false

func plant_target(plant: Plant,reach: float) -> Node2D:
	var nearest: Node2D
	var best := reach
	var heroes: Array = [player]
	if arena.coop!=null and plant.kind in ["melon","balm"]:
		heroes = arena.coop.live_players()
		heroes.sort_custom(func(a: Node2D,b: Node2D) -> bool:
			return plant.position.distance_squared_to(a.position)<plant.position.distance_squared_to(b.position))
	for unit in heroes+allies+plants:
		if unit is Plant and not breakable(unit):
			continue
		var distance := plant.position.distance_to(unit.position)
		if distance>best or (plant.kind=="burr" and not touches_burr(plant,unit.position)):
			continue
		if visible_target(plant,unit):
			if unit in heroes:
				return unit
			best = distance
			nearest = unit
	return nearest

func hostile(plant: Plant, delta: float) -> void:
	if plant.cooldown>0 and plant.warning<=0:
		return
	var reach: float = plant.traits.get("hex",plant.traits.get("aura",180 if plant.traits.get("range",0)>100 else 86))
	var victim := plant_target(plant,reach)
	if plant.kind=="burr":
		if not victim:
			plant.warning = 0
		elif plant.warning>0:
			plant.warning = maxf(0,plant.warning-delta)
			if plant.warning<=0:
				plant.aim = victim.position
				release(plant)
				if victim==player:
					arena.hurt_player(9,plant.position,"Burr Crown")
				elif victim is Plant:
					damage(victim,9)
				else:
					hit_ally(victim,9)
				plant.cooldown = 1.2-plant.windup()
		else:
			begin_cast(plant,victim.position)
		return
	if plant.traits.get("needs_light",false) and not plant.in_flight() and not illuminated(plant.position):
		plant.warning = 0
		return
	if plant.warning<=0:
		if victim:
			begin_cast(plant,victim.position)
		return
	if plant.kind=="pumpkin":
		plant.aim = plant.position
	elif not plant.aim_locked() and victim:
		plant.aim = victim.position
	var firing := plant.kind in ["melon","balm"]
	var flying := plant.in_flight()
	plant.warning = maxf(0,plant.warning-delta)
	if firing and not flying and (plant.in_flight() or plant.warning<=0):
		arena.barrage.launch(plant.kind,plant.position,plant.aim,9.0)
		release(plant)
	if plant.warning>0:
		return
	plant.cooldown = 1.65
	if firing:
		return
	var radius := 86.0 if plant.kind=="pumpkin" else 24.0
	var struck := hit_allies(plant.aim,radius,9,plant)
	for ally in plants.duplicate():
		if breakable(ally) and ally.position.distance_to(plant.aim)<=radius and visible_target(plant,ally):
			damage(ally,9)
			struck = true
	var caught: bool = player.position.distance_to(plant.aim)<=radius and visible_target(plant,player)
	if caught or struck or plant.kind not in ["hazel","loom"]:
		release(plant)
	if plant.kind=="hazel" and (caught or struck):
		plant.cooldown = 20.0
	if caught and player.shield_time<=0:
		if plant.kind=="hazel":
			player.grass_time = 2.0
			field.tell("Turned to grass!")
		elif plant.kind=="loom":
			player.slow_time = 2.5
			field.tell("Entangled")
		else:
			arena.hurt_player(9,plant.position,"mutated plants")

func hit_allies(point: Vector2,radius: float,amount: float,source: CollisionObject2D) -> bool:
	var hit := false
	for ally in light_allies().duplicate():
		if point.distance_to(ally.position)<=radius and visible_target(source,ally):
			hit = true
			hit_ally(ally,amount)
	return hit

func report_ally_hit(loss: float,point: Vector2) -> void:
	ally_hurt.emit(loss,point)
	if arena.coop!=null:
		if field.guest():
			arena.coop.request("pet_hit","",point,loss)
		else:
			arena.coop.share_ally_hit(1,point,loss)

func hit_ally(ally: Node2D,amount: float) -> void:
	if ally not in allies:
		if arena.coop!=null and arena.coop.host:
			arena.coop.hit_remote_pet(ally,amount)
		return
	if ally.latched():
		return
	preload("res://scripts/hit_flash.gd").show(ally)
	if ally.kind=="witch" and amount>0:
		ally.remaining = minf(ally.remaining,2.0)
	var before: float = ally.hp
	ally.hp -= amount*damage_factor(ally.position)*(0.6 if ally.role=="Armored" else 1.0)
	if ally.hp<before:
		ally.combat_left = REGEN_DELAY
		report_ally_hit(before-maxf(0,ally.hp),ally.position)
	if ally.kind=="pumpkin" and order!=2:
		ally.slam()
	if ally.hp<=0:
		if mount==ally:
			ride(null)
		allies.erase(ally)
		var stack := Pack.make(Atlas.hybrid(ally.kind))
		stack.pet_ready_at = 0.0
		field.spawn_drop(stack,ally.position)
		field.tell(Pack.CATALOG[Atlas.hybrid(ally.kind)].title+" fell • Pick up to start recovery")
		remove_child(ally)
		ally.queue_free()

func defend(plant: Plant, delta: float) -> void:
	if plant.cooldown>0:
		return
	var charging := plant.warning>0
	if charging and plant.kind=="hazel":
		plant.warning = maxf(0,plant.warning-delta)
		if plant.warning>0:
			return
	if plant.kind=="hazel":
		for actor in arena.enemies:
			if actor.species in Atlas.BOSSES or actor.grass_time>0:
				continue
			if actor.position.distance_to(plant.position)>plant.traits.hex or not visible_target(plant,actor):
				continue
			if not charging:
				begin_cast(plant,plant.position)
				return
			actor.grass_time = 4.2 if plant.boosted else 4.0
			actor.windup = 0
			plant.aim = actor.position
			release(plant)
			plant.cooldown = 20.0-plant.windup()
		return
	var nearest: CollisionObject2D
	# Once airborne, resolve at the locked point even if the target disappears.
	var flying := plant.in_flight()
	var center := plant.aim if flying else plant.position
	var distance: float = 24.0 if flying else plant.traits.range
	for actor in arena.enemies+plants:
		if actor is Plant and not actor.wild:
			continue
		var d := center.distance_to(actor.position)
		if plant.kind=="burr" and not touches_burr(plant,actor.position):
			continue
		if d<=distance and visible_target(plant,actor):
			nearest = actor
			distance = d
	if not nearest and not flying:
		plant.warning = 0
		return
	if not charging:
		begin_cast(plant,nearest.position)
		return
	plant.warning = maxf(0,plant.warning-delta)
	if plant.warning>0:
		return
	if plant.kind!="melon":
		plant.aim = nearest.position
	release(plant)
	plant.cooldown = 1.15-plant.windup()
	if not nearest or nearest.position.distance_to(plant.aim)>24:
		return
	if nearest is Plant or arena.coop==null or arena.coop.host:
		var power := 5.0
		if plant.kind=="bell":
			power = Atlas.BELL_DAMAGE
		elif plant.kind=="burr":
			power = Atlas.BURR_DAMAGE
		hurt_foe(nearest,power*(1.05 if plant.boosted else 1.0),plant.position,plant)

func cursor() -> Vector2:
	return (get_canvas_transform().affine_inverse()*pointer).snapped(Vector2.ONE*GRID)

func hovered() -> Plant:
	var point := get_canvas_transform().affine_inverse()*pointer
	for panel in panels.values():
		if Rect2(panel.footprint()-Vector2(20,20),Vector2(40,40)).has_point(point):
			return panel
	var cell := cursor()
	for plant in plants:
		if plant.position==cell and not plant.wild and not piece(plant.kind):
			return plant
	return floors.get(cell)

func set_fire_position(point: Vector2) -> void:
	if session.fire.position==point:
		return
	if moving_fire:
		cancel()
	session.fire.position = point
	if arena.coop!=null and arena.coop.host:
		arena.coop.fire_origins.clear()
	field.guide.checked.clear()

func begin_fire_move() -> void:
	cancel()
	active = true
	moving_fire = true
	if field.guest():
		arena.coop.request("select_fire")
	arena.held = false
	arena.requested = false
	preview = session.fire.duplicate()
	preview.z_index = 4
	add_child(preview)

func cancel() -> void:
	moving_fire = false
	active = false
	moving = null
	if preview:
		preview.free()
		preview = null
	queue_redraw()

func select(index: int) -> void:
	choice = posmod(index,TYPES.size())
	if preview:
		preview.free()
	preview = Plant.new()
	preview.setup(TYPES[choice],false)
	if piece(TYPES[choice]):
		if moving and moving.kind in Atlas.PANELS:
			vertical = moving.angle!=0
		preview.configure_piece(vertical)
	if moving and moving.kind=="fire_kit":
		preview.fuel = moving.fuel
		preview.post_on = moving.post_on
	preview.collision_layer = 0
	preview.collision_mask = 0
	preview.z_index = 4
	add_child(preview)

func place(p: Vector2) -> bool:
	if not valid(p,"fire_kit" if moving_fire else TYPES[choice]) or p.distance_to(player.position)>200 or (Atlas.flooded(p) and (moving_fire or TYPES[choice] not in Atlas.FLORA)):
		return false
	if moving_fire:
		if not session.fire.visible:
			cancel()
			return false
		if field.guest():
			arena.coop.request("move_fire","",p)
			cancel()
		else:
			set_fire_position(p)
	elif moving:
		if field.guest() and (moving.kind in Atlas.KITS or moving.kind=="post" or breakable(moving)):
			arena.coop.request("shift_hearth",moving.kind,p,float(vertical),{"from":moving.position})
			cancel()
			return true
		if field.guest():
			arena.coop.request("remove",moving.kind,moving.position)
			arena.coop.request("place",moving.kind,p)
		wires.detach(self,moving.position)
		moving.position = p
		if piece(moving.kind):
			moving.configure_piece(vertical,moving.fuel>0)
		moving = null
		changed()
	elif field.bag.slots[field.selected].get("id")==TYPES[choice]:
		var stack: Dictionary = field.bag.take(field.selected,1)
		if not field.guest() or TYPES[choice] not in Atlas.CONTAINERS:
			var placed := spawn(TYPES[choice],p,false)
			if piece(placed.kind):
				placed.configure_piece(vertical)
				if placed.kind in Atlas.PANELS:
					fit_panel(placed)
			elif placed.kind in Atlas.FLORA:
				restore_ally(placed,stack)
			else:
				restore_building(placed,stack)
		if field.guest():
			arena.coop.request("place",TYPES[choice],p,float(vertical),stack)
		if TYPES[choice] in Atlas.FLORA:
			if not field.planted_once:
				field.box_tip = 16.0
			field.planted_once = true
	else:
		return false
	return true

func restore_building(plant: Plant,stack: Dictionary) -> void:
	if stack.has("stored_fuel"):
		plant.fuel = stack.stored_fuel
		plant.post_on = stack.get("post_on",true)
		plant.queue_redraw()

func dismantle(plant: Plant) -> void:
	if plant.kind in Atlas.CONTAINERS:
		destroy_chest(plant)
		return
	wires.detach(self,plant.position)
	var kit := Pack.make(plant.kind)
	if plant.kind in ["post","fire_kit"]:
		kit.stored_fuel = plant.fuel
		if plant.kind=="post":
			kit.post_on = plant.post_on
	field.spawn_drop(kit,plant.position)
	remove(plant)

func destroy_chest(plant: Plant) -> void:
	var point := plant.position
	var key := plant.chest_id
	if field.network()!=null and arena.coop.editors.has(key):
		field.tell("Chest in use")
		return
	wires.detach(self,point)
	field.spill(field.take_storage(key),point)
	field.spawn_drop(Pack.make(plant.kind),point)
	remove(plant)

func manage(plant: Plant, key: int) -> void:
	if not plant or player.position.distance_to(plant.position)>200:
		field.tell("Move closer")
		return
	var cost: String = Atlas.FLORA[plant.kind][1] if plant.kind in Atlas.FLORA else ("stone" if plant.kind=="lab_kit" else "wood")
	if plant.kind in ["stone_floor","stone_wall"]:
		cost = "stone"
	match key:
		KEY_M:
			if field.guest():
				arena.coop.request("select_building",plant.kind,plant.position)
			active = true
			moving = plant
			select(TYPES.find(plant.kind))
		KEY_H:
			if plant.hp<plant.maximum and field.bag.spend(cost,1):
				if field.guest():
					arena.coop.request("repair",plant.kind,plant.position)
				heal_ally(plant,40)
			else:
				field.tell("Full or need "+cost)
		KEY_U:
			if plant.kind=="post" and plant.fuel<=60 and field.bag.spend("glow",1):
				if field.guest():
					arena.coop.request("fuel","",plant.position)
				plant.fuel += 60
				field.tell("Light post • +60 seconds")
			else:
				field.tell("Check fuel / glow")
		KEY_DELETE:
			if plant.kind in Atlas.KITS or plant.kind=="post":
				if field.guest():
					arena.coop.request("remove",plant.kind,plant.position)
				else:
					dismantle(plant)
				return
			if field.guest():
				arena.coop.request("remove",plant.kind,plant.position)
			field.spawn_drop(Pack.make(cost),plant.position)
			remove(plant)

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		pointer = event.position

func equip() -> void:
	var id: String = field.bag.slots[field.selected].get("id","")
	if not is_inside_tree() or field.opened or session.state.health<=0:
		if active:
			cancel()
		return
	if moving or moving_fire:
		return
	if id not in TYPES:
		if active:
			cancel()
		return
	if not active or TYPES[choice]!=id:
		active = true
		arena.held = false
		arena.requested = false
		select(TYPES.find(id))

func building_at(point: Vector2) -> Plant:
	var best: Plant
	var score := INF
	for plant in plants:
		if plant.wild or (plant.kind not in Atlas.KITS and plant.kind!="post"):
			continue
		var gap := point-plant.footprint()
		var height := 50 if plant.kind in ["post","lab_kit"] else 36
		if absf(gap.x)>21 or gap.y>19 or gap.y < -height:
			continue
		var distance := (gap+Vector2.DOWN*10).length_squared()
		if plant.kind in Atlas.FLOORS:
			if gap.y < -20 or active:
				continue
			distance += 5000
		if distance<score:
			score = distance
			best = plant
	return best

func use_fire(point: Vector2) -> void:
	if not session.hearth_at(point):
		return
	var held: String = field.bag.slots[field.selected].get("id","")
	field.interact("Cook meat" if held in Pack.ROAST else "Stoke fire",point)

func interact_building(building_id: int,point: Vector2,move_it: bool) -> void:
	var plant := instance_from_id(building_id) as Plant
	if not plant or plant not in plants or plant.position!=point:
		return
	if move_it:
		manage(plant,KEY_M)
		return
	var held: String = field.bag.slots[field.selected].get("id","")
	if plant.kind in Atlas.PANELS and plant.hp<plant.maximum and held in ["wood","stone"]:
		manage(plant,KEY_H)
	elif plant.kind=="post":
		if held=="glow":
			manage(plant,KEY_U)
		else:
			plant.post_on = not plant.post_on
			if field.guest():
				arena.coop.request("toggle_post","",point)
			field.tell("Light post • On at night" if plant.post_on else "Light post • Off")
	elif plant.kind=="fire_kit":
		use_fire(point)
	elif plant.kind in Atlas.CONTAINERS:
		field.interact("Chest",point,plant.chest_id)
	elif plant.kind=="door_kit":
		toggle_door(point)
	elif plant.kind in ["bench_kit","lab_kit","kitchen_kit"]:
		field.interact(Atlas.KITS[plant.kind],point)

func building_click(event: InputEventMouseButton,point: Vector2) -> bool:
	var controller := player.get_node("Desktop")
	var move_it := event.button_index==MOUSE_BUTTON_MIDDLE
	var held: String = field.bag.slots[field.selected].get("id","")
	if not move_it and held=="light_wire":
		var node := wires.nearest(point)
		if node.is_finite():
			controller.approach(node,200,wires.click.bind(self,point,event.ctrl_pressed))
		else:
			wires.start = Vector2.INF
		queue_redraw()
		return true
	if session.fire.visible and point.distance_to(session.fire.position-Vector2(0,10))<=32:
		if move_it:
			controller.approach(session.fire.position,200,manage_at.bind(session.fire.position,KEY_M))
		else:
			controller.approach(session.fire.position,session.state.tuning.reach,use_fire.bind(session.fire.position))
		return true
	var plant := building_at(point)
	if plant:
		var radius: float = field.station_reach
		if plant.kind in Atlas.CONTAINERS:
			radius = field.reach
		if plant.kind=="fire_kit":
			radius = session.state.tuning.reach
		if move_it or plant.kind=="post" or plant.kind in ["wall_kit","stone_wall"]:
			radius = 200
		controller.approach(plant.position,radius,interact_building.bind(plant.get_instance_id(),plant.position,move_it))
		return true
	if move_it:
		return false
	if not field.core_taken and point.distance_to(field.ruin_position-Vector2(0,26))<38:
		controller.approach(field.ruin_position,field.station_reach,field.recover_core)
		return true
	if field.crafting.gourmet.quest_distance(point)<39:
		controller.approach(field.Gourmet.BOOK,field.station_reach,field.crafting.gourmet.talk.bind(field))
		return true
	var index: int = arena.wild.vault_at(point,32)
	if index>=0:
		var vault: Vector2 = Atlas.VAULTS[index]
		controller.approach(vault,field.reach,field.interact.bind("Treasure",vault))
		return true
	return false

func finish_placement(point: Vector2) -> void:
	if not active:
		return
	if not place(point):
		field.tell("Blocked or too far")
	equip()

func manage_at(point: Vector2,key: int,building_id := 0) -> void:
	if player.position.distance_to(point)>200:
		return
	if building_id!=0:
		var plant := instance_from_id(building_id) as Plant
		if plant and plant in plants and plant.position==point:
			manage(plant,key)
	elif session.fire.visible and session.fire.position==point:
		if key==KEY_M:
			begin_fire_move()
		elif key==KEY_DELETE:
			if field.guest():
				arena.coop.request("dismantle","",point)
			else:
				session.dismantle()

func _unhandled_input(event: InputEvent) -> void:
	if field.opened or get_tree().paused or session.state.health<=0 or $"../Overlay/Guide".page!=0:
		return
	equip()
	if event is InputEventMouseButton and event.pressed and not event.shift_pressed:
		var point: Vector2 = get_canvas_transform().affine_inverse()*event.position
		var can_use := not moving_fire and moving==null and (not active or building_at(point)!=null)
		if can_use and event.button_index in [MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE] and building_click(event,point):
			get_viewport().set_input_as_handled()
			return
		if active and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			var building: bool = moving_fire or TYPES[choice] in Atlas.KITS or TYPES[choice]=="post"
			if event.button_index==(MOUSE_BUTTON_RIGHT if building else MOUSE_BUTTON_LEFT):
				var snapped := point.snapped(Vector2.ONE*GRID)
				player.get_node("Desktop").approach(snapped,200,finish_placement.bind(snapped))
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				if active and not moving_fire and TYPES[choice] in Atlas.FLOORS:
					get_viewport().set_input_as_handled()
					return
				if not active or moving_fire or TYPES[choice] not in Atlas.PANELS:
					return
				vertical = not vertical
				preview.configure_piece(vertical)
				preview.collision_layer = 0
				preview.z_index = 4
			KEY_J:
				order = (order+1)%ORDERS.size()
				for ally in allies:
					ally.guard = player.position
				field.tell("Allies • "+ORDERS[order])
			KEY_ESCAPE:
				if not active:
					return
				if not moving and not moving_fire:
					field.selected = 0 if field.selected!=0 else 1
				cancel()
			KEY_M,KEY_H,KEY_U,KEY_DELETE:
				var controller := player.get_node("Desktop")
				if event.keycode in [KEY_M,KEY_DELETE] and session.fire.visible and cursor().distance_to(session.fire.position)<40:
					controller.approach(session.fire.position,200,manage_at.bind(session.fire.position,event.keycode))
				elif not moving_fire:
					var plant := hovered()
					if not plant:
						return
					controller.approach(plant.position,200,manage_at.bind(plant.position,event.keycode,plant.get_instance_id()))
			_: return
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var id: String = field.bag.slots[field.selected].get("id","")
		if not moving_fire and id.begins_with("ally_"):
			if summon(id.trim_prefix("ally_"),field.bag.slots[field.selected]):
				field.bag.take(field.selected,1)
		else:
			return
	else:
		return
	get_viewport().set_input_as_handled()

func hovered_box() -> Vector2:
	if active or field.opened or plant_boxes.is_empty() or session.state.health<=0 or $"../Overlay/Guide".page!=0:
		return Vector2.INF
	var point := get_canvas_transform().affine_inverse()*pointer
	for box in plant_boxes:
		if Rect2(-16,-22,32,29).has_point(point-box.position):
			return box.position
	return Vector2.INF

func draw_box_range(center: Vector2,tint: Color) -> void:
	draw_circle(center,Atlas.BOX_RADIUS,Color(tint,0.09))
	draw_arc(center,Atlas.BOX_RADIUS,0,TAU,128,Color("263225bb"),4)
	draw_arc(center,Atlas.BOX_RADIUS,0,TAU,128,tint,2)

func _process(_delta: float) -> void:
	equip()
	if wires.start.is_finite():
		if field.opened or active or session.state.health<=0 or not wires.points.has(wires.start) or field.bag.slots[field.selected].get("id","")!="light_wire":
			wires.start = Vector2.INF
		queue_redraw()
	var highlight := hovered_box()
	if highlight!=box_highlight:
		box_highlight = highlight
		queue_redraw()
	if active:
		preview.position = placement_point()
		if not moving_fire and TYPES[choice] in Atlas.PANELS:
			var mask := panel_mask(preview.position,moving)
			if mask==0 and (preview.angle!=0)!=vertical:
				preview.configure_piece(vertical)
			fit_panel(preview,true)
		preview.modulate = Color(1,1,1,0.6) if allowed() else Color(1,0.3,0.3,0.6)
		queue_redraw()

func placement_point() -> Vector2:
	var controller := player.get_node("Desktop")
	if controller.pending.is_valid() and controller.pending.get_method()==&"finish_placement":
		return controller.destination
	return cursor()

func allowed() -> bool:
	var point := placement_point()
	return valid(point,"fire_kit" if moving_fire else TYPES[choice]) and (not Atlas.flooded(point) or (not moving_fire and TYPES[choice] in Atlas.FLORA)) and (moving_fire or moving!=null or field.bag.total(TYPES[choice])>0)

func _draw() -> void:
	wires.draw(self)
	for row in wilting:
		var p: Vector2 = row.point
		var t := clampf(-row.left/0.38,0,1)
		if row.left>0:
			p.x += roundf(sin(row.left*53)*(5-row.left))
			Plant.Art.draw(self,row.kind,p)
		elif row.drop:
			Plant.Art.draw(self,row.kind,p,Vector2.ONE*lerpf(2,0.85,t))
		else:
			for i in 22:
				var mote := Vector2(sin(i*29.3)*(9+17*t),-i%17-t*(12+i))
				draw_rect(Rect2((p+mote).round(),Vector2(4,4)),Color(Color("544941" if i%2 else "ad9e89"),1-t))
	if not active:
		if box_highlight.is_finite():
			draw_box_range(box_highlight,Color("aeff98"))
		return
	var p := placement_point()
	for i in range(-3,4):
		for j in range(-3,4):
			draw_rect(Rect2(p+Vector2(i,j)*GRID-Vector2(20,20),Vector2(40,40)),Color("ffffdd44"),false)
	var tint := Color("aeff98") if allowed() else Color("ff685e")
	draw_rect(Rect2(p-Vector2(20,20),Vector2(40,40)),tint,false,2)
	if moving_fire:
		draw_arc(p,session.state.tuning.light_radius,0,TAU,80,tint,1.5)
		return
	var traits: Dictionary = Atlas.TRAITS.get(TYPES[choice],{})
	var radius: float = traits.get("range",traits.get("aura",traits.get("hex",0)))
	if TYPES[choice]=="plant_box":
		draw_box_range(p,tint)
		return
	elif traits.get("light",false) or TYPES[choice]=="post":
		radius = LIGHT
	elif traits.has("heal"):
		radius = 125
	if radius>0:
		draw_arc(p,radius,0,TAU,80,tint,1.5)
