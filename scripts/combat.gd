extends Node2D

var night_garden := preload("res://scripts/night_garden.gd").new()
var tactics := preload("res://scripts/raid_tactics.gd").new()
const Hunter = preload("res://scripts/night_hunter.gd")

signal attacked(kind: String)

const Atlas = preload("res://scripts/atlas.gd")
const Plant = preload("res://scripts/plant.gd")
const Vitality = preload("res://scripts/vitality.gd")
const Pack = preload("res://scripts/pack.gd")
const Item = preload("res://scripts/item.gd")
const BossTarget = preload("res://scripts/boss_target.gd")
const Briar = preload("res://scenes/briar.tscn")
const MIN_WALK_RATIO := 0.85
const CELL := 20
const PIKE_HALF_WIDTH := 10.0
@onready var player := $"../Player" as CharacterBody2D
@onready var field := $"../Foraging"
@onready var survival = $"../Session".state
@onready var garden := $"../Garden"
var coop: Node
var enemies: Array[CharacterBody2D] = []
@onready var wild := $"../Wilderness"
var trials := preload("res://scripts/trials.gd").new()
var barrage := preload("res://scripts/barrage.gd").new()
var bursts: Array[Dictionary] = []
var implants := preload("res://scripts/implants.gd").new()

func weapon_hit(foe: CharacterBody2D,amount: float,weapon: Dictionary,share := 1.0) -> void:
	if foe not in enemies:
		return
	var before: float = foe.life.current
	var point := foe.position
	strike(foe,trials.damage(amount,true,share),true,Vector2.INF,true)
	implants.hit(self,weapon,point,before-foe.life.current,foe)

func shot_weapon(uid: int) -> Dictionary:
	if uid!=0:
		for bag in [field.bag]+field.storage.values():
			for w in bag.slots:
				if w.get("serial",0)==uid:
					return w
		for drop in field.drops.values():
			if drop.item.get("serial",0)==uid:
				return drop.item
	return {}

var spores: Array[Dictionary] = []
var charge := 0.0
var charging := {}
var flame_left := 0.0
const CHARGE_TIME := 1.5
var grid := AStarGrid2D.new()
var dirty := true
var panel_lanes := {}
var route_frame := -1
var local_plans := 0

# After a wall changes, a whole wave can lose its routes on the same tick.
# Keep steering along existing paths and stagger the replacement searches.
func plan_available() -> bool:
	var frame := Engine.get_physics_frames()
	if frame!=route_frame:
		route_frame = frame
		local_plans = 0
	if local_plans>=3:
		return false
	local_plans += 1
	return true

var hunt_planner := preload("res://scripts/hunt_planner.gd").new()
var hunt_blocks: Array[Rect2i] = []
var grid_revision := 0
var hunt_task := -1
var hunter: CharacterBody2D
var hunt_goal := Vector2.ZERO

func request_hunt(actor: CharacterBody2D,destination: Vector2) -> void:
	if hunt_task!=-1:
		return
	update_grid()
	hunter = actor
	hunt_goal = destination
	hunt_task = WorkerThreadPool.add_task(hunt_planner.search.bind(grid_revision,grid.region,CELL,hunt_blocks,walls,actor.position,destination))

func poll_hunt() -> void:
	if hunt_task==-1 or not WorkerThreadPool.is_task_completed(hunt_task):
		return
	WorkerThreadPool.wait_for_task_completion(hunt_task)
	hunt_task = -1
	if dirty or grid_revision!=hunt_planner.revision or not is_instance_valid(hunter):
		return
	if hunter.repath>0 or hunter.position.distance_squared_to(hunt_goal)<800*800:
		return
	hunter.route = hunt_planner.points
	hunter.breach = hunt_planner.breach
	hunter.last_hunt_check = hunter.position
	hunter.hunt_revision = grid_revision
	hunter.repath = 1.5

func _exit_tree() -> void:
	if hunt_task!=-1:
		WorkerThreadPool.wait_for_task_completion(hunt_task)
		hunt_task = -1

# Search outwards from the player so a sealed room only explores its interior.
func open_route(start: Vector2,end: Vector2) -> PackedVector2Array:
	if Atlas.in_cave(start) or Atlas.in_cave(end):
		return path(start,end,false)
	update_grid()
	var a := Vector2i((start/CELL).floor())
	var b := Vector2i((end/CELL).floor())
	if not grid.is_in_boundsv(a) or not grid.is_in_boundsv(b):
		return PackedVector2Array()
	var start_blocked := grid.is_point_solid(a)
	grid.set_point_solid(a,false)
	var blocked := grid.is_point_solid(b)
	grid.set_point_solid(b,false)
	var points := local_path(b,a,false)
	grid.set_point_solid(b,blocked)
	grid.set_point_solid(a,start_blocked)
	points.reverse()
	var result := PackedVector2Array()
	for i in range(1,points.size()):
		var p := points[i]
		# Navigation cells are half a build tile. Center bodies in narrow gaps.
		var center := p.snapped(Vector2(40,40))
		if panel_lanes.has(center):
			p = center
		if result.is_empty() or result[-1]!=p:
			result.append(p)
	return result
var held := false
var requested := false
var recovery := 0.0
var attack_time := 0.0
var slash := 0.0
var angle := 0.0
var blade := ""
var spread := 0.0
var reach := 0.0

var halls := preload("res://scripts/boss_halls.gd").new()

func _ready() -> void:
	add_child(halls)
	survival.hurt.connect(func() -> void: preload("res://scripts/hit_flash.gd").show(player.get_node("Avatar")))
	field.site_changed.connect(func(key: String) -> void:
		if not field.sites.has(key) or field.site_radius(field.sites[key])>0:
			site_blocks.erase(key)
			dirty = true)

const FROST_CAST := 2.6/1.5

func boss_hp(species: String) -> float:
	var extra := maxi(0,coop.roster.size()-1) if coop!=null else 0
	return Atlas.FAUNA[species][3]*4.5*(1.0+0.75*extra)

func scale_boss(actor: CharacterBody2D) -> void:
	var cap := boss_hp(actor.species)
	if actor.life.maximum!=cap:
		actor.life.current *= cap/actor.life.maximum
		actor.life.maximum = cap
		actor.stats.health = cap

func _spawn(id: String, point: Vector2, species := "briar") -> CharacterBody2D:
	var creature := Briar.instantiate() as CharacterBody2D
	var info: Array = Atlas.FAUNA[species]
	creature.species = species
	creature.stats = creature.stats.duplicate()
	creature.stats.loot = info[1]
	creature.stats.health = boss_hp(species) if species in Atlas.BOSSES else info[3]
	var floor_speed: float = player.settings.walk_speed*MIN_WALK_RATIO
	creature.stats.speed = maxf(info[4],floor_speed)
	creature.stats.roam_speed = maxf(creature.stats.roam_speed,floor_speed)
	creature.stats.damage = info[5]
	creature.stats.reach = info[6]
	creature.stats.impact_radius = info[7]
	if species in Hunter.TIMES:
		Hunter.setup(creature)
	if species in ["quiller","frost_maw"]:
		creature.stats.windup = FROST_CAST if species=="frost_maw" else 0.88
		creature.stats.recovery = 2.4 if species=="frost_maw" else 5.0
		creature.stats.detection = 295
	if species in Atlas.BOSSES:
		creature.stats.damage *= preload("res://scripts/guardian.gd").DAMAGE_SCALE
		creature.stats.detection = 295*Atlas.arena_scale(species)
		creature.stats.windup = 1.05
		creature.stats.forget = 560
	creature.position = point
	creature.name = id
	add_child(creature)
	if creature.boss:
		creature.position = Atlas.resting_point(id,creature.home)
	enemies.append(creature)
	return creature

func snapshot() -> Dictionary:
	var actors := {}
	for creature in enemies:
		actors[str(creature.name)] = {"trait_mask":creature.trait_mask,"hit_stop":creature.hit_stop,"push":creature.push,"charge":creature.charge,"pursuit_left":creature.pursuit_left,"chase":creature.chase,"calm":creature.calm,"going_home":creature.going_home,"slot":creature.slot_id,"giant":creature.giant,"attached":creature.attached,"angry":creature.angry,"drain":creature.drain,"stunned":creature.stunned,"route":creature.route,"repath":creature.repath,"velocity":creature.velocity,"boss":creature.boss.snapshot() if creature.boss else {},"origin":creature.origin,"grass":creature.grass_time,"den":creature.den_id,"retreat":creature.retreat,
			"reach":creature.stats.reach,"warning":creature.stats.windup,"recovery":creature.stats.recovery,
			"species":creature.species,"position":creature.position,"home":creature.home,
			"hp":creature.life.current,"hp_cap":creature.life.maximum,"alerted":creature.alerted,"windup":creature.windup,
			"barrier":creature.barrier,"target":creature.target,"rest":creature.rest,"idle":creature.idle,
			"waypoint":creature.waypoint,"returning":creature.returning,"random":creature.wander_rng.state}
		if not creature.special.is_empty():
			actors[str(creature.name)].special = creature.special.duplicate(true)
		if creature.windup>0:
			actors[str(creature.name)].attack_facing = creature.attack_facing
		if creature.species=="quiller" and creature.windup>0 and creature.aim_locked():
			actors[str(creature.name)].launch_point = creature.launch_point
	var shots := []
	for shot in spores:
		shots.append({"point":shot.point,"direction":shot.direction,"left":shot.left,"id":shot.item.id,"weapon":shot.get("weapon",0),"power":shot.get("power",shot.item.damage),"share":shot.get("share",1.0),"split":shot.get("split",false)})
	var data := {"wild":$"../Wilderness".snapshot(),"waves":$"../Waves".snapshot(),"actors":actors,"shots":shots,"recovery":recovery}
	if not barrage.fans.is_empty():
		data.fans = barrage.fans.duplicate(true)
	return data

func restore(data: Dictionary) -> void:
	tactics.reset()
	night_garden.reset()
	site_blocks.clear()
	barrage.fans.assign(data.get("fans",[]).duplicate(true))
	for creature in enemies:
		remove_child(creature)
		creature.queue_free()
	enemies.clear()
	for id in data.actors:
		if id=="LabGuard2":
			continue
		var record: Dictionary = data.actors[id]
		var actor := _spawn(id,record.home,record.get("species","briar"))
		actor.grass_time = record.get("grass",0.0)
		if actor.boss:
			actor.boss.restore(record.get("boss",{}),actor)
		actor.stunned = record.get("stunned",0.0)
		actor.route = record.route
		actor.repath = record.repath
		actor.velocity = record.velocity
		actor.origin = record.origin
		if actor.species in Hunter.TIMES and record.has("special"):
			actor.special.merge(record.special,true)
		actor.den_id = record.den
		actor.chase = record.chase
		actor.calm = record.calm
		actor.pursuit_left = record.get("pursuit_left",0.0)
		actor.going_home = record.going_home
		actor.slot_id = record.slot
		actor.attached = record.attached
		actor.drain = record.drain
		actor.angry = record.angry
		if record.giant and actor.origin!="icefall":
			actor.enlarge()
			if actor.origin=="keeper":
				actor.stats.roam_radius = 80
		actor.Traits.apply_mask(actor,record.get("trait_mask",actor.Traits.bit(record.get("trait_id",0))))
		actor.retreat = record.retreat
		actor.stats.reach = record.reach
		actor.stats.windup = FROST_CAST if actor.species=="frost_maw" else record.warning
		actor.stats.recovery = 5.0 if actor.species=="quiller" else record.recovery
		actor.hit_stop = record.get("hit_stop",0.0)
		actor.push = record.get("push",Vector2.ZERO)
		actor.charge = record.get("charge",Vector2.ZERO)
		actor.position = record.position
		if id=="queen" and not Atlas.in_cave(actor.home):
			actor.home = Atlas.CAVE
			actor.position = Atlas.CAVE
			actor.route.clear()
			actor.boss = preload("res://scripts/guardian.gd").new()
		if actor.boss and not actor.boss.room.state.get("awake",false) and id in ["stag","queen"]:
			actor.position = Atlas.resting_point(id,actor.home)
		actor.life.current = record.hp*0.5 if record.giant and actor.origin=="icefall" else record.hp
		# Keep the same injury percentage when importing a pre-balance creature.
		if not actor.boss and actor.species in Atlas.BODY_SIZE and record.has("hp_cap") and record.hp_cap>0 and not (actor.origin=="icefall" and record.giant):
			actor.life.current = clampf(record.hp/record.hp_cap,0,1)*actor.life.maximum
		if actor.boss:
			actor.life.current = clampf(record.hp*actor.life.maximum/float(record.get("hp_cap",Atlas.FAUNA[actor.species][3])),0,actor.life.maximum)
		actor.alerted = record.alerted
		actor.windup = record.windup
		if actor.species=="frost_maw" and record.warning>0:
			actor.windup = record.windup*FROST_CAST/record.warning
		actor.barrier = record.get("barrier",false)
		actor.target = record.target
		actor.attack_facing = record.get("attack_facing",-1.0 if actor.target.x<actor.position.x else 1.0)
		actor.launch_point = record.get("launch_point",actor.position)
		actor.rest = record.rest
		actor.idle = record.idle
		actor.waypoint = record.waypoint
		actor.returning = record.returning
		actor.wander_rng.state = record.random
	$"../Wilderness".restore(data.wild)
	$"../Waves".restore(data.waves)
	player.get_node("Avatar").material = null
	bursts.clear()
	spores.clear()
	charging = {}
	charge = 0
	flame_left = 0
	implants = preload("res://scripts/implants.gd").new()
	for shot in data.shots:
		spores.append({"point":shot.point,"direction":shot.direction,"left":shot.left,"item":Pack.CATALOG[shot.id],"weapon":shot.get("weapon",0),"share":shot.get("share",1.0),"power":shot.get("power",Pack.CATALOG[shot.id].damage),"split":shot.get("split",false)})
	attack_time = 0.0
	recovery = data.recovery
	held = false
	requested = false
	slash = 0.0
	dirty = true
	queue_redraw()

var walls: Array[Vector2i] = []

var terrain_blocks: Array[Rect2i] = []
var site_blocks := {}

func blocks_for_site(site: Dictionary) -> Array[Rect2i]:
	var result: Array[Rect2i] = []
	var radius: float = field.site_radius(site)
	if radius<=0 or site.wait>0 or not site.pos.is_finite():
		return result
	var center := Vector2i((site.pos/CELL).floor())
	for x in range(center.x-2,center.x+3):
		for y in range(center.y-2,center.y+3):
			var cell := Vector2i(x,y)
			if grid.is_in_boundsv(cell) and grid.get_point_position(cell).distance_to(site.pos)<radius+16:
				result.append(Rect2i(cell,Vector2i.ONE))
	return result

func update_grid() -> void:
	if dirty:
		grid_revision += 1
		if terrain_blocks.is_empty():
			grid.region = Rect2i(Vector2i(Atlas.BOUNDS.position/CELL),Vector2i(Atlas.BOUNDS.size/CELL))
			grid.cell_size = Vector2.ONE*CELL
			grid.offset = Vector2.ONE*CELL/2
			grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
			grid.update()
			$"../Waters".mark_grid(grid,terrain_blocks)
			get_parent().highlands.mark_grid(grid,terrain_blocks)
		# Publish a fresh array so background hunts can finish on the old snapshot.
		hunt_blocks = terrain_blocks.duplicate()
		for key in field.sites:
			if not site_blocks.has(key):
				site_blocks[key] = blocks_for_site(field.sites[key])
			hunt_blocks.append_array(site_blocks[key])
		grid.fill_solid_region(grid.region,false)
		for block in hunt_blocks:
			grid.fill_solid_region(block,true)
		walls = []
		panel_lanes.clear()
		for plant in garden.plants:
			if plant.collision_layer==0:
				continue
			if plant.kind in Atlas.PANELS:
				for x in range(-1,2):
					for y in range(-1,2):
						panel_lanes[plant.position+Vector2(x,y)*40] = true
			var corner := Vector2i((plant.footprint() / CELL).round()) - Vector2i.ONE
			if garden.breakable(plant) or plant.kind in Atlas.PANELS:
				for step in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ONE]:
					if not grid.is_point_solid(corner+step):
						walls.append(corner+step)
			var block := Rect2i(corner,Vector2i(2,2))
			grid.fill_solid_region(block,true)
			hunt_blocks.append(block)
		dirty = false

# Raiders may plan through destructible defenses, never through rivers.
func raid_route(start: Vector2,end: Vector2) -> PackedVector2Array:
	if Atlas.in_cave(start) or Atlas.in_cave(end):
		return PackedVector2Array()
	update_grid()
	for cell in walls:
		grid.set_point_solid(cell,false)
	var goal := Vector2i((end/CELL).floor())
	if grid.is_point_solid(goal):
		for step in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
			if grid.is_in_boundsv(goal+step) and not grid.is_point_solid(goal+step):
				goal += step
				break
	var result := path(start,grid.get_point_position(goal),false)
	for cell in walls:
		grid.set_point_solid(cell)
	return result

# A blocked goal with partial paths enabled otherwise visits the entire continent.
# The background giant planner owns a separate grid for long journeys.
func local_path(a: Vector2i,b: Vector2i,partial: bool) -> PackedVector2Array:
	var bounds := Rect2i(a,Vector2i.ONE).expand(b).grow(14).intersection(grid.region)
	var opened: Array[Vector2i] = []
	for x in range(bounds.position.x,bounds.end.x):
		for y in [bounds.position.y,bounds.end.y-1]:
			if y==grid.region.position.y or y==grid.region.end.y-1:
				continue
			close_edge(Vector2i(x,y),opened)
	for y in range(bounds.position.y+1,bounds.end.y-1):
		for x in [bounds.position.x,bounds.end.x-1]:
			if x==grid.region.position.x or x==grid.region.end.x-1:
				continue
			close_edge(Vector2i(x,y),opened)
	var result := grid.get_point_path(a,b,partial)
	for cell in opened:
		grid.set_point_solid(cell,false)
	return result

func close_edge(cell: Vector2i,opened: Array[Vector2i]) -> void:
	if not grid.is_point_solid(cell):
		opened.append(cell)
		grid.set_point_solid(cell)

func path(start: Vector2, end: Vector2,partial := true) -> PackedVector2Array:
	if Atlas.in_cave(start) or Atlas.in_cave(end):
		if not (Atlas.in_cave(start) and Atlas.in_cave(end)):
			return PackedVector2Array()
		if clear_path(start,end):
			return PackedVector2Array([end])
		return PackedVector2Array([Atlas.CAVE+Vector2(0,350),end])
	update_grid()
	var from := Vector2i((start/CELL).floor())
	var to := Vector2i((end/CELL).floor())
	if not grid.is_in_boundsv(from) or not grid.is_in_boundsv(to):
		return PackedVector2Array()
	var was_solid := grid.is_point_solid(from)
	grid.set_point_solid(from,false)
	var route := local_path(from,to,partial)
	grid.set_point_solid(from,was_solid)
	return route.slice(1)

func clear_path(start: Vector2, end: Vector2, ignore: Array[RID] = []) -> bool:
	var query := PhysicsRayQueryParameters2D.create(start,end,1,ignore)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()

func boss_hit(body: CharacterBody2D,amount: float,source: Vector2,attacker: String,effect: String) -> void:
	var previous := player
	player = body
	var health: float = survival.health
	if body.dash_left<=0 and body.shield_time<=0:
		hurt_player(amount,source,attacker)
	if survival.health>=health:
		player = previous
		return
	match effect:
		"tail": body.recoil *= sqrt(5.0)
		"furball": body.stun_time = maxf(body.stun_time,0.42)
		"charge": body.stun_time = maxf(body.stun_time,0.75)

	if attacker==Atlas.FAUNA.queen[0]:
		weather.stack(self)
	player = previous

func hurt_player(amount: float, source := Vector2.INF, attacker := "briars",knockback := true) -> void:
	if coop!=null and coop.host and player!=coop.hero:
		coop.damage(player,amount,source,attacker,knockback)
		return
	var w := implants.held(self)
	if w.get("implant")=="silk" and amount>0 and source.is_finite() and randf()<implants.odds(w,0.20):
		$"../Effects".silk_flash(player.position)
		if coop!=null:
			coop.send_silk_flash(player.position)
		var reflected := amount*implants.scale(w,"Potency")
		for plant in garden.plants:
			if plant.wild and plant.position.is_equal_approx(source):
				garden.damage(plant,reflected)
				return
		var nearest: Node2D
		var best := INF
		for foe in enemies:
			var dist := source.distance_squared_to(foe.position)
			if dist<best:
				best = dist
				nearest = foe
		if nearest:
			strike(nearest,reflected)
		# A projectile can outlive its attacker. The block still succeeds.
		return
	var armored: bool = field.armor>0
	if not survival.damage(amount*pow(0.88,trials.levels.get("Bark",0))*garden.damage_factor(player.position)*(0.65 if armored else 1.0),"Overcome by "+attacker):
		return
	if armored:
		field.armor = maxf(0,field.armor-amount)
		if field.armor<=0:
			field.tell("Pumpkin armor broke")
	player.stun_time = maxf(player.stun_time,0.2)
	field.cancel_use()
	player.recoil = (source.direction_to(player.position) if source.is_finite() and source != player.position else -player.aim)*(320 if knockback else 210)
	attacked.emit("thump")

static func sun_key(target: Node2D) -> String:
	return "plant"+str(target.position) if target is StaticBody2D else str(target.name)

func sun_targets() -> Dictionary:
	var marks := {}
	for sun in implants.suns:
		if sun.left>0 and is_instance_valid(sun.target):
			marks[sun_key(sun.target)] = sun.left
	for pet in garden.allies:
		if pet.kind=="flare" and pet.remaining>0 and pet.focus!="":
			marks[pet.focus] = maxf(marks.get(pet.focus,0.0),pet.remaining)
	return marks

func sun_multiplier(target: Node2D) -> float:
	# Overlapping marks share one vulnerability until the last mark expires.
	for sun in implants.suns:
		if sun.left>0 and is_instance_valid(sun.target) and sun.target==target:
			return 1.5
	var key := sun_key(target)
	for pet in garden.allies:
		if pet.kind=="flare" and pet.remaining>0 and pet.focus==key:
			return 1.5
	if coop!=null and coop.host:
		for id in coop.roster:
			if id!=1 and coop.roster[id].get("sun_until",{}).get(key,0)>Time.get_ticks_msec():
				return 1.5
	return 1.0

func strike(enemy: CharacterBody2D, amount: float, player_hit := true, source := Vector2.INF, scaled := false, bell_hit := false, attacker: Node2D = null) -> void:
	if enemy not in enemies:
		return
	if enemy.boss and enemy.boss.room.state.get("awake",false) and not Atlas.inside(enemy,player.position):
		return
	if player_hit and amount>0 and enemy.life.current>0 and player==$"../Player":
		field.learned["fought_"+str(enemy.species)] = true
	if not scaled:
		amount = trials.damage(amount,player_hit)
	var away := (source if source.is_finite() else player.position).direction_to(enemy.position)
	var contact := enemy.position-Vector2(0,50 if enemy.boss else 16)
	if coop!=null and not coop.host:
		$"../Effects".impacts.burst(contact,away,minf(enemy.life.current,amount*sun_multiplier(enemy)),enemy.get_instance_id())
		var slot: int = garden.allies.find(attacker)
		var origin := {"slot":slot,"kind":attacker.kind} if slot>=0 else {}
		coop.request("bell_hit" if bell_hit else "hit",str(enemy.name),enemy.position,amount,origin)
		enemy.life.current = maxf(0,enemy.life.current-amount*sun_multiplier(enemy))
		enemy.flash = 0.5
		return
	if not enemy.special.is_empty():
		amount *= Hunter.receive(enemy,source if source.is_finite() else player.position,player_hit)
	amount *= sun_multiplier(enemy)
	var before_hit: float = enemy.life.current
	if not enemy.life.hit(Vitality.Team.PLAYER,amount):
		return
	$"../Effects".world_sound("defeat" if enemy.life.current<=0 else "enemy_hit",enemy.position)
	if enemy.boss:
		halls.wake(enemy,self)
		if enemy.boss.damage_roll(enemy,before_hit-enemy.life.current):
			$"../Effects".world_sound("ice_hit",enemy.position)
	# Plant hits cannot pin Rootbreakers in place or erase a player's shove.
	if player_hit or enemy.species!="rootbreaker":
		enemy.hit_stop = 0.0 if enemy.boss else 0.1
		enemy.push = Vector2.ZERO if enemy.boss else (away if not away.is_zero_approx() else player.aim)*160
	var rolling_hit: bool = attacker is CharacterBody2D and attacker.get("kind")=="burr"
	if bell_hit or rolling_hit:
		enemy.stunned = maxf(enemy.stunned,1.6 if rolling_hit and not enemy.boss else 1.0)
		if enemy.boss:
			enemy.boss.room.state.bell_stun = true
			enemy.velocity = Vector2.ZERO
		else:
			enemy.windup = 0
			enemy.charge = Vector2.ZERO
	$"../Effects".impacts.burst(contact,away,before_hit-enemy.life.current,enemy.get_instance_id())
	enemy.flash = 0.5
	enemy.calm = 0
	if not enemy.boss:
		if player_hit:
			enemy.focus_on(player)
		elif is_instance_valid(attacker) and not enemy.valid_attacker(self):
			enemy.focus_on(attacker)
	if enemy.species=="boar":
		enemy.angry = true
	if enemy.boss and not enemy.boss.enraged and enemy.life.current>0 and enemy.life.current<=enemy.life.maximum*0.5:
		enemy.boss.enraged = true
		enemy.boss.burst = 1.0
		attacked.emit("growl")
	# Only a direct hit broadcasts. Receiving an alert never broadcasts again.
	for other in enemies:
		if enemy.species in ["chicken","crab"] and other.species==enemy.species and enemy.position.distance_squared_to(other.position)<=190*190:
			other.flee_from(player)
		if not other.boss and not other.neutral() and enemy.position.distance_squared_to(other.position)<=60*60:
			other.provoke(player,coop.bodies.find_key(player) if coop!=null and player_hit else 0)
	if enemy.life.current <= 0:
		if enemy.has_trait(enemy.Traits.Kind.VOLATILE):
			barrage.launch("volatile",enemy.position,player.position,9.0)
		if enemy.species not in Atlas.GAME and trials.levels.has("Harvest") and survival.health>0:
			survival.heal(trials.levels.Harvest)
		if enemy.boss:
			enemy.boss.room.clear(enemy,self)
			var index := Atlas.BOSSES.find(enemy.species)
			var trophies: Array = $"../Waters".trophies
			if str(enemy.name) in Atlas.BOSSES and not trophies[index]:
				trophies[index] = true
				trials.won(self,index,trophies)
			else:
				trials.celebrate(self,"Congratulations!   •   "+Atlas.FAUNA[enemy.species][0]+" defeated")
		if enemy.origin=="resident_den":
			wild.dens[enemy.den_id].lost |= 1<<enemy.slot_id
		var count: int = enemy.wander_rng.randi_range(2,3) if enemy.species=="boar" else 1
		if enemy.origin in ["wild","resident_den","guard"] and enemy.species not in Atlas.GAME and not enemy.boss:
			var distance := enemy.position.distance_to(Vector2(800,480))
			if enemy.wander_rng.randf()<0.45*smoothstep(2200,7500,distance):
				count += 1
		if enemy.boss:
			# Each unique boss supplies one hybrid recipe.
			count = 3
		if enemy.species=="gardener":
			get_node("../Waves").scouting.erase("hunt")
			field.spawn_drop(Pack.make("night_seed",1),enemy.position,true)
			field.tell("Night Gardener defeated   •   Collect the Night Seed")
		elif enemy.boss or enemy.species in Atlas.GAME or enemy.wander_rng.randf()<0.40:
			field.spawn_drop(Pack.make(enemy.stats.loot,count),enemy.position,enemy.boss!=null)
		enemy.collision_layer = 0
		enemies.erase(enemy)
		if enemy.species=="axolotl":
			bursts.append({"pos":enemy.position,"time":0.36})
			garden.plant_effect.emit("thump",enemy.position,Color("ff8a34"))
			var blast := 44 if enemy.has_trait(enemy.Traits.Kind.CURSED) else 22
			garden.hit_allies(enemy.position,90,blast,enemy)
			if player.position.distance_to(enemy.position)<=90 and clear_path(enemy.position,player.position):
				hurt_player(blast,enemy.position,"Burning Axolotl")
		enemy.name = "Fallen"+str(enemy.get_instance_id())
		enemy.queue_free()

func in_melee(target: Vector2,pad: float,close_fallback := true) -> bool:
	var offset: Vector2 = target-player.position
	var dir := Vector2.RIGHT.rotated(angle)
	if blade=="pike":
		var along := offset.dot(dir)
		var perp := absf(offset.dot(dir.orthogonal()))
		return along>=0.0 and along<=reach+pad and perp<=PIKE_HALF_WIDTH+pad
	return offset.length()<=reach+pad and ((close_fallback and offset.length()<pad) or absf(dir.angle_to(offset))<=spread)

func volcanoes() -> Array:
	var mammoth = get_node_or_null("maw")
	if not mammoth or mammoth.life.current<=0:
		return []
	return mammoth.boss.room.state.get("ancestors",[])

func hit_volcano(point: Vector2,power: float,source: Vector2) -> void:
	var mammoth = get_node_or_null("maw")
	if not mammoth or not Atlas.inside(mammoth,source) or power<=0:
		return
	if coop!=null and not coop.host:
		coop.request("volcano","",point,power)
		return
	for ghost in volcanoes():
		if ghost.base==point and ghost.hp>0:
			ghost.hp = maxf(0,ghost.hp-power)
			if ghost.hp==0:
				ghost.erase("fire")
			$"../Effects".world_sound("stone" if ghost.hp>0 else "thunder",point)
			return

func burn(item: Item,slot: Dictionary) -> void:
	flame_left = 0.51
	blade = item.id
	angle = player.aim.angle()
	spread = deg_to_rad(item.arc_degrees)*0.5
	reach = item.reach
	night_garden.sweep(self)
	for target in enemies.duplicate():
		if in_melee(target.position,18) and clear_path(player.position,target.position):
			weapon_hit(target,item.damage,slot)
	for plant in garden.plants.duplicate():
		if plant.wild and in_melee(plant.position,12) and garden.visible_target(player,plant):
			garden.damage(plant,trials.damage(item.damage))
	for j in wild.dens.size():
		if in_melee(wild.dens[j].pos,24) and clear_path(player.position,wild.dens[j].pos):
			wild.Den.damage(wild,j,trials.damage(item.damage))
	for ghost in volcanoes():
		if ghost.hp>0 and in_melee(ghost.base,34) and clear_path(player.position,ghost.base):
			hit_volcano(ghost.base,trials.damage(item.damage),player.position)

func shatter(shot: Dictionary,at: Vector2,origin = null) -> void:
	if not shot.get("split",false):
		return
	$"../Effects".fracture(at)
	if coop!=null:
		coop.weapon_cue("ice_break",at)
	for i in 10:
		var dir: Vector2 = shot.direction.rotated(i*TAU/10.0)
		spores.append({"point":at+dir*6,"direction":dir,"left":132.0,"item":shot.item,"weapon":shot.weapon,"power":6.0,"share":0.0,"origin":origin})

const SHOT_CUES := {
	"caster":"spore", "seed_shot":"seed_cast", "sling":"sling_cast",
	"thornburst":"burr_cast", "splinter":"splinter_cast", "ice_blaster":"ice_cast", "flare_gun":"flame_cast"
}

func attack(strength := 0.0) -> void:
	if player.immobilized or field.use_left>0 or player.stun_time>0 or player.grass_time>0 or garden.active or recovery > 0 or field.opened or survival.health <= 0:
		return
	var slot: Dictionary = field.bag.slots[field.selected]
	if slot.is_empty():
		return
	var item: Item = Pack.CATALOG[slot.id]
	if item.durability>0 and slot.durability<=0:
		field.bag.slots[field.selected] = {}
		return
	if item.damage <= 0:
		return
	if item.ammo_capacity > 0:
		if slot.ammo <= 0:
			field.tell("Empty   /   Press R to reload")
			return
		slot.ammo -= 1
		if not slot.has("serial"):
			slot.serial = Time.get_ticks_usec()+randi()
		var double: bool = slot.get("implant")=="pulp" and randf()<implants.odds(slot,0.2)
		if item.id=="flare_gun":
			burn(item,slot)
		else:
			var pellets := 9 if item.id=="thornburst" else 7 if item.id=="splinter" else 1
			for i in (2 if double else 1):
				for j in pellets:
					var arc := 0.035*i+(j-(pellets-1)*0.5)*(0.16 if item.id=="thornburst" else 0.115)
					var ice := item.id=="ice_blaster"
					spores.append({"point":player.position,"direction":player.aim.rotated(arc),"left":item.reach,"item":item,"weapon":slot.serial,"power":item.damage+roundf(26*strength) if ice else item.damage,"share":1.0/(pellets*(2 if double else 1)),"split":ice and strength>=1.0})
	else:
		if item.durability>0:
			field.wear_tool()
		angle = player.aim.angle()
		spread = deg_to_rad(item.arc_degrees)/2
		reach = item.reach
		slash = 0.24
		night_garden.sweep(self)
		blade = item.id
		if blade in Pack.SWORDS:
			field.sweep_grass(player.position,player.aim,blade)
		for plant in garden.plants.duplicate():
			if plant.wild and in_melee(plant.position,12.0,false) and garden.visible_target(player,plant):
				var prev: float = plant.hp
				garden.damage(plant,trials.damage(item.damage))
				implants.hit(self,slot,plant.position,prev-maxf(plant.hp,0),plant)
		var targets: Array[CharacterBody2D] = []
		for creature in enemies:
			if creature.life.current<=0:
				continue
			if creature.boss:
				if player.position.distance_to(creature.position)<=reach+260 and BossTarget.new(creature).melee(self) and clear_path(player.position,creature.position):
					targets.append(creature)
				continue
			if creature.attached or in_melee(creature.position,18.0*creature.get_node("Shape").scale.x):
				if creature.attached or clear_path(player.position,creature.position):
					targets.append(creature)
		var cleave := item.id in Pack.SWORDS and targets.size()>1
		for creature in targets:
			weapon_hit(creature,item.damage*(0.6 if cleave else 1.0),slot)
		for ghost in volcanoes():
			if ghost.hp>0 and in_melee(ghost.base,34) and clear_path(player.position,ghost.base):
				hit_volcano(ghost.base,trials.damage(item.damage),player.position)
		for i in wild.dens.size():
			if wild.dens[i].species!="leech" and in_melee(wild.dens[i].pos,30.0) and clear_path(player.position,wild.dens[i].pos):
				wild.Den.damage(wild,i,trials.damage(item.damage))
	recovery = 0.5 if item.id=="flare_gun" else Pack.attack_interval(item,trials.attack_rate())
	attack_time = minf(0.24,recovery)
	attacked.emit(SHOT_CUES.get(item.id,"spore") if item.ammo_capacity>0 else "swing")

func _unhandled_input(event: InputEvent) -> void:
	if survival.health<=0 or $"../Overlay/Guide".page!=0:
		return
	if event is InputEventKey and event.keycode==KEY_G and event.pressed and not event.echo and not field.opened and player.stun_time<=0 and survival.health>0:
		implants.activate(self)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		held = false
		if event.pressed and not field.opened:
			var id: String = field.bag.slots[field.selected].get("id","")
			if id=="light_wire":
				return
			if id in Pack.HEAL or (id!="" and Pack.CATALOG[id].nutrition>0):
				field.eat()
				get_viewport().set_input_as_handled()
				return
			var point: Vector2 = get_canvas_transform().affine_inverse() * event.position
			var enemy_click: bool = wild.den_at(point)>=0
			for creature in enemies:
				if creature.position.distance_to(point) <= 22*creature.get_node("Shape").scale.x:
					enemy_click = true
					break
			if id not in Pack.SWORDS and id!="pike" and not enemy_click and field.clicked_resource(point):
				get_viewport().set_input_as_handled()
				return
			held = true
		requested = requested or held

var weather := preload("res://scripts/biome_weather.gd").new()

func weapon_ray(query: PhysicsRayQueryParameters2D) -> Dictionary:
	var ignore := query.exclude
	var target := {}
	for actor in get_tree().get_nodes_in_group("guardian_bodies"):
		if actor.get_parent()!=self or actor.is_queued_for_deletion() or actor.get_rid() in ignore:
			continue
		ignore.append(actor.get_rid())
		if actor.life.current<=0 or actor.position.distance_to(query.from)>260+query.from.distance_to(query.to):
			continue
		var contact := BossTarget.new(actor).segment(query.from,query.to)
		if contact.is_finite():
			query.to = contact
			target = {"position":contact,"collider":actor}
	query.exclude = ignore
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	return target if hit.is_empty() else hit

func _physics_process(delta: float) -> void:
	poll_hunt()
	halls.sync(self)
	weather.tick(self,delta)
	night_garden.tick(self,delta)
	implants.tick(self,delta)
	trials.tick(self,delta)
	if coop==null or coop.host:
		barrage.tick(self,delta)
		tactics.tick(self,delta)
	recovery = maxf(0,recovery-delta)
	attack_time = maxf(0,attack_time-delta)
	slash = maxf(0,slash-delta)
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or field.opened:
		held = false
	var touch: Control = player.get_node("Desktop").touch
	var firing: bool = held or requested or (touch!=null and touch.firing())
	flame_left = maxf(0,flame_left-delta)
	var current: Dictionary = field.bag.slots[field.selected]
	if not charging.is_empty() and (not is_same(current,charging) or field.opened or field.use_left>0 or player.immobilized or player.stun_time>0 or survival.health<=0 or player.grass_time>0):
		charging = {}
		charge = 0.0
	if current.get("id")=="ice_blaster" and current.ammo>0 and firing and recovery<=0 and not field.opened and field.use_left<=0 and player.stun_time<=0 and not player.immobilized and player.grass_time<=0 and survival.health>0:
		charging = current
		if charge<CHARGE_TIME and charge+delta>=CHARGE_TIME:
			$"../Effects".player_sound("ice_ready")
		charge = minf(CHARGE_TIME,charge+delta)
	elif not charging.is_empty():
		attack(charge/CHARGE_TIME)
		charging = {}
		charge = 0
	elif firing:
		attack()
	requested = false
	for i in range(spores.size()-1,-1,-1):
		var shot := spores[i]
		var power: float = shot.get("power",shot.item.damage)
		var step := minf(shot.left,shot.item.travel_speed*delta)
		var end: Vector2 = shot.point+shot.direction*step
		var query := PhysicsRayQueryParameters2D.create(shot.point,end,5)
		# Let projectiles aimed at a leech nest travel across its shore.
		for den in wild.dens:
			if den.species!="leech" or den.hp<=0 or shot.point.distance_to(den.pos)>210:
				continue
			var projected: Vector2 = Geometry2D.get_closest_point_to_segment(den.pos,shot.point,shot.point+shot.direction*shot.left)
			if projected.distance_to(den.pos)<29:
				query.exclude = [$"../Waters".get_rid()]
				break
		query.hit_from_inside = true
		# Shards travel past the original target.
		var origin = shot.get("origin")
		if origin is RID:
			var excluded := query.exclude
			excluded.append(origin)
			query.exclude = excluded
		var hit := weapon_ray(query)
		if night_garden.shot(self,shot.point,hit.get("position",end)):
			spores.remove_at(i)
			continue
		var struck := false
		for ghost in volcanoes():
			var contact := Geometry2D.get_closest_point_to_segment(ghost.base,shot.point,hit.get("position",end))
			if ghost.hp>0 and contact.distance_to(ghost.base)<=34 and (not origin is Vector2 or origin!=ghost.base):
				origin = ghost.base
				hit_volcano(ghost.base,trials.damage(power,true,shot.get("share",1.0)),player.position)
				struck = true
				break
		if struck:
			shatter(shot,end,origin)
			spores.remove_at(i)
			continue
		for j in wild.dens.size():
			var den: Dictionary = wild.dens[j]
			var closest := Geometry2D.get_closest_point_to_segment(den.pos,shot.point,hit.get("position",end))
			if den.hp>0 and den.species!="axolotl" and closest.distance_to(den.pos)<29 and (not origin is Vector2 or origin!=den.pos):
				origin = den.pos
				wild.Den.damage(wild,j,trials.damage(power,true,shot.get("share",1.0)))
				struck = true
				break
		if struck:
			shatter(shot,end,origin)
			spores.remove_at(i)
			continue
		if not hit.is_empty() and hit.collider is CharacterBody2D and hit.collider in enemies:
			weapon_hit(hit.collider,power,shot_weapon(shot.get("weapon",0)),shot.get("share",1.0))
		if not hit.is_empty() and hit.collider is Plant and hit.collider.wild:
			var prev: float = hit.collider.hp
			garden.damage(hit.collider,trials.damage(power,true,shot.get("share",1.0)))
			implants.hit(self,shot_weapon(shot.get("weapon",0)),hit.collider.position,prev-maxf(0,hit.collider.hp),hit.collider)
		shot.left -= step
		shot.point = end
		if not hit.is_empty() or shot.left <= 0:
			shatter(shot,hit.get("position",end),hit.collider.get_rid() if not hit.is_empty() else null)
			spores.remove_at(i)
	for creature in enemies.duplicate():
		if coop!=null and not coop.host:
			break
		if creature not in enemies:
			continue
		if coop!=null:
			if creature.origin in ["wild","game","guard"] and not creature.boss and not creature.alerted and not creature.returning and creature.stunned<=0 and creature.grass_time<=0 and creature.windup<=0 and not coop.active_at(creature.position):
				continue
			player = coop.nearest(creature.position,creature if creature.boss else null)
			# Resolve a player lock before melee damage, not just the movement destination.
			if creature.valid_attacker(self) and creature.attacker in coop.bodies.values():
				if player.position.distance_to(creature.position)>creature.PLAYER_CLOSE_AGGRO:
					player = creature.attacker
			elif creature.attacker==null and creature.pursuit_left>0 and coop.roster.get(creature.provoker,{}).get("hp",0)>0 and coop.bodies.has(creature.provoker):
				player = coop.bodies[creature.provoker]
			if creature.attached and creature.victim_id!=0:
				var id: int = creature.victim_id
				if coop.roster.has(id) and coop.roster[id].hp>0 and coop.bodies.has(id):
					player = coop.bodies[id]
				else:
					creature.attached = false
					creature.victim_id = 0
		if creature.boss:
			scale_boss(creature)
			if not halls.fighting(creature,self,delta):
				if coop!=null:
					player = coop.hero
				continue
		if creature.boss or creature.stunned>0 or creature.grass_time>0 or creature.origin in ["wave","retreat","founder","pioneer","keeper","resident_den"] or creature.position.distance_squared_to(player.position)<1100000 or creature.alerted:
			creature.advance(delta,self)
		if coop!=null:
			player = coop.hero
	queue_redraw()

	for burst in bursts.duplicate():
		burst.time -= delta
		if burst.time<=0:
			bursts.erase(burst)

static func draw_charge(view: Node2D,point: Vector2,direction: Vector2,energy: float) -> void:
	var muzzle: Vector2 = point+direction*27-Vector2(0,8)
	for i in 7:
		var ray := Vector2.RIGHT.rotated(TAU*i/7+energy*4)
		var spark := muzzle+ray*(6+fposmod(i*0.42-energy*2,1.0)*24*(1-energy))
		view.draw_line(spark,spark+ray*(3+energy*3),Color(0.7,1,1,0.4+0.6*energy),2)

# A transparent outer fringe lets the hot centers of overlapping tongues show.
const FLAME_ROWS := [
	"      1    ",
	"     12    ",
	"  1  122   ",
	"  211232 1 ",
	"  22233212 ",
	" 123343222 ",
	" 123443321 ",
	"  2333321  ",
	"   12221   "
]
static var flame_sprites: Array[Texture2D] = []

static func _static_init() -> void:
	for palette in [["ff7e2833","ffa727aa","ffe564ee","fffac0"],["ff5f2133","ff6822a5","ffac2be5","ffef74"],["f6302333","ff481895","ff7820d0","ffb330"]]:
		var pixels := Image.create(11,9,false,Image.FORMAT_RGBA8)
		for y in FLAME_ROWS.size():
			for x in FLAME_ROWS[y].length():
				var ink := int(FLAME_ROWS[y][x])
				if ink:
					pixels.set_pixel(x,y,Color(palette[ink-1]))
		flame_sprites.append(ImageTexture.create_from_image(pixels))

static func draw_fire(view: Node2D,p: Vector2,dir: Vector2,left: float) -> void:
	var t := Time.get_ticks_msec()*0.003
	var fade := clampf(left*9,0,1)
	for i in 42:
		var u := fposmod(t+i*0.173,1.0)
		var ray := dir.rotated(sin(i*39.7)*0.44)
		var center := p+ray*(20+u*152)-Vector2(0,7+u*u*8)
		var extent := Vector2(11,9)*(2 if i%3==0 or u<0.25 else 3)
		var texture := flame_sprites[0 if u<0.24 else 1 if u<0.67 else 2]
		view.draw_texture_rect(texture,Rect2((center-extent*0.5).round(),extent),false,Color(1,1,1,fade*(1-u*0.48)))
		if i%3==0:
			var ember := center-Vector2(0,u*32)
			view.draw_line(ember,ember-ray*6,Color(1,0.82,0.38,fade),2)

static func draw_shot(view: Node2D,p: Vector2,dir: Vector2,id: String) -> void:
	match id:
		"thornburst":
			var tail := p-dir*12
			view.draw_line(tail,p,Color("623534"),6)
			view.draw_line(tail,p+dir*3,Color("ffdb81"),3)
			for side in [-1,1]:
				view.draw_line(p-dir*4,tail+dir.orthogonal()*side*4,Color("d98246"),2)
		"sling":
			view.draw_circle(p,5,Color("564335"))
			view.draw_circle(p-Vector2.ONE,3,Color("c8b497"))
		"splinter","ice_blaster":
			var ice := id=="ice_blaster"
			if ice:
				view.draw_line(p-dir*32,p,Color("86eaff55"),6)
				view.draw_line(p-dir*14,p-dir*6,Color("5dbee5"),10)
				view.draw_line(p-dir*4,p+dir*6,Color("edffff"),2)
				var sparkle := p-dir*21+dir.orthogonal()*sin(p.dot(dir)*0.07)*6
				view.draw_rect(Rect2(sparkle.round(),Vector2(3,3)),Color("e1ffff"))
			view.draw_line(p-dir*15,p,Color("428cbc") if ice else Color("633c26"),6)
			view.draw_line(p-dir*12,p+dir*3,Color("bdfaff") if ice else Color("ffcd75"),3)
		_:
			view.draw_line(p-dir*12,p,Color("85e395"),4)
			view.draw_circle(p,6,Color("326a58"))
			view.draw_circle(p,4,Color("ecff97"))

func _draw() -> void:
	weather.draw(self)
	preload("res://scripts/night_art.gd").tracks(self,get_node("../Waves").scouting)
	trials.draw_drops(self)
	implants.paint(self)
	if not trials.route.is_empty():
		var seal: Vector2 = Atlas.LAIRS[trials.route[0]]
		var spin := Time.get_ticks_msec()*0.001
		for i in 12:
			var phase := spin+i*TAU/12
			draw_arc(seal,36,phase,phase+0.34,6,Color("ffdb74"),3)
			draw_rect(Rect2(seal+Vector2.RIGHT.rotated(-phase)*(22+sin(spin*4)*4),Vector2(4,4)),Color("dbff9a"))
	if coop==null:
		barrage.paint(self)
	for burst in bursts:
		var t: float = burst.time/0.36
		draw_arc(burst.pos,90*(1-t*t),0,TAU,36,Color(1,0.48,0.12,t),14*t)
	if charge>0:
		draw_charge(self,player.position,player.aim,charge/CHARGE_TIME)
		draw_arc(player.position+Vector2(0,-53),11,-PI/2,-PI/2+TAU*charge/CHARGE_TIME,28,Color("98faff"),3)
	if flame_left>0:
		draw_fire(self,player.position,Vector2.RIGHT.rotated(angle),flame_left)
	for shot in spores:
		draw_shot(self,shot.point,shot.direction,shot.item.id)
	if slash > 0:
		var tint := Color({"sword":"ffe496","thorn":"a5ee66","ice_sabre":"7be9ff","pike":"ffc383","axe":"e3bd9c"}.get(blade,"e9ebe3"))
		var t := 1.0-slash/0.24
		if blade=="pike":
			var dir := Vector2.RIGHT.rotated(angle)
			var ext := sin(minf(1.0,t*1.35)*PI)
			var base := player.position+dir*14.0
			var tip := player.position+dir*lerpf(28.0,reach,ext)
			var side := dir.orthogonal()
			var alpha := 1.0-t*t
			draw_line(base,tip,Color(tint,0.42*alpha),10.0*(1.0-t*0.5))
			draw_line(base,tip,Color(tint,0.85*alpha),4.0)
			draw_line(player.position+dir*lerpf(28.0,reach*0.45,ext),tip,Color(Color.WHITE,0.9*alpha),2.5)
			var head := PackedVector2Array([tip+dir*10.0,tip-dir*14.0+side*7.0,tip-dir*14.0-side*7.0])
			draw_colored_polygon(head,Color(Color.WHITE,0.92*alpha))
			return
		var tip := angle+lerpf(-spread,spread,minf(1,t*1.45))
		var radius := reach*0.67
		var start := maxf(angle-spread,tip-spread*1.22)+maxf(0,t-0.7)*spread*3.5
		for i in 14:
			var a := lerpf(start,tip,i/14.0)
			var b := lerpf(start,tip,(i+1)/14.0)
			draw_arc(player.position,radius-2,a,b,3,Color(tint,0.68*(1-t*t)),1+i*0.32)
			draw_arc(player.position,radius,a,b,3,Color(Color.WHITE,0.7*(1-t*t)),1.5)
			if blade in ["ice_sabre","thorn"] and i%3==0:
				var ray := Vector2.RIGHT.rotated(a)
				draw_line(player.position+ray*(reach-18),player.position+ray*reach,Color(tint,1-t),3)
