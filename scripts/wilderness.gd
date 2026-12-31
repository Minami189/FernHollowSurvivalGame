extends Node2D

const Atlas = preload("res://scripts/atlas.gd")
const Den = preload("res://scripts/den_cycle.gd")
var regrowth: Array[Dictionary] = []
var clock := 0.0
var last_day := 0
var last_night := false
var pit_days := {}
var game_day := 0
var giant_day := 0
var giants_spawned := 0
var pending_nests: Array[CharacterBody2D] = []
var leech_banks: Array[Dictionary] = []
const Rules = preload("res://scripts/encounter_rules.gd")
@export var rules: Rules = preload("res://data/encounters.tres")
@onready var arena := $"../Combat"
@onready var garden := $"../Garden"
@onready var session := $"../Session"
var dens: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var delay := 0.0
var serial := 0
var pulse := 0
const Pack = preload("res://scripts/pack.gd")
const WATCH := [
	["briar","skipper","briar","mottle","skipper"],
	["skipper","mottle","briar","skipper","briar","skipper"],
	["mottle","briar","skipper","mottle","briar","mottle","skipper"]
]
const LAB_PATROL := [Vector2(-96,48),Vector2(96,48)]
var lab_awake := false
const PRIZES := [{"ration":3,"cord":4,"sap":2},{"ration":4,"cord":4,"chime":2},{"ration":5,"ember":3,"ray":3}]
var awakened := [false,false,false]
var looted := [false,false,false]

func distance_to_team(point: Vector2) -> float:
	var closest: Node2D = arena.coop.nearest(point) if arena.coop!=null else arena.player
	return closest.position.distance_to(point)

func approach_lab() -> void:
	var center: Vector2 = arena.field.ruin_position
	if lab_awake or arena.field.core_taken or distance_to_team(center)>720:
		return
	lab_awake = true
	for i in LAB_PATROL.size():
		var guard: CharacterBody2D = arena._spawn("LabGuard%d"%i,center+LAB_PATROL[i],"briar")
		guard.origin = "guard"

func approach_vaults() -> void:
	for i in Atlas.VAULTS.size():
		var center: Vector2 = Atlas.VAULTS[i]
		if awakened[i] or distance_to_team(center)>720:
			continue
		awakened[i] = true
		for j in WATCH[i].size():
			var spot := center+Vector2.RIGHT.rotated(j*TAU/WATCH[i].size()+i)*85
			var guard: CharacterBody2D = arena._spawn("Vault%dGuard%d"%[i,j],spot,WATCH[i][j])
			guard.origin = "guard"
			guard.den_id = i

func nearby_vault(limit: float) -> int:
	return vault_at(arena.player.position,limit)

func vault_at(point: Vector2,limit: float) -> int:
	for i in Atlas.VAULTS.size():
		if not looted[i] and point.distance_to(Atlas.VAULTS[i])<=limit:
			return i
	return -1

func check_vault(i: int) -> String:
	approach_vaults()
	if not awakened[i] or looted[i]:
		return "Treasure unavailable"
	var count := 0
	for enemy in arena.enemies:
		if enemy.origin=="guard" and enemy.den_id==i:
			count += 1
	return "Defeat the guards • %d left"%count if count else ""

func open_vault() -> void:
	var field: Node = arena.field
	var i := nearby_vault(field.reach)
	if i<0:
		return
	var message := check_vault(i)
	if message!="":
		field.tell(message)
		return
	var trial := Pack.new(0)
	trial.slots = field.bag.snapshot()
	var rewards := PackedStringArray()
	for id in PRIZES[i]:
		if not trial.insert(Pack.make(id,PRIZES[i][id])):
			field.tell("Make room in your pack")
			return
		rewards.append("%d %s"%[PRIZES[i][id],Pack.CATALOG[id].title])
	looted[i] = true
	for id in PRIZES[i]:
		field.collect(Pack.make(id,PRIZES[i][id]))
	field.tell("  •  ".join(rewards))
	queue_redraw()

func treasure(i: int) -> void:
	draw_set_transform(Atlas.VAULTS[i])
	var ink := Color("482638")
	var gold := Color("ffcc61")
	draw_rect(Rect2(-30,2,60,8),Color("34253866"))
	draw_rect(Rect2(-24,-22,48,30),ink)
	draw_rect(Rect2(-22,-16,44,22),Color("995034"))
	var top := -40 if looted[i] else -30
	draw_rect(Rect2(-24,top,48,18),ink)
	draw_rect(Rect2(-22,top+2,44,12),Color("cc7241"))
	draw_rect(Rect2(-20,top+2,40,2),Color("f4a55d"))
	for x in [-18,12]:
		draw_rect(Rect2(x,top+2,6,12),gold)
		draw_rect(Rect2(x,-12,6,18),gold)
	if looted[i]:
		draw_rect(Rect2(-20,-20,40,8),Color("2b1a27"))
	else:
		draw_rect(Rect2(-22,-16,44,4),gold)
		draw_rect(Rect2(-6,-20,12,12),ink)
		draw_rect(Rect2(-4,-18,8,8),gold)
		draw_rect(Rect2(-2,-16,4,4),ink)
		for x in [-15,9]:
			draw_rect(Rect2(x,-48+x/2.0,2,12),gold)
			draw_rect(Rect2(x-3,-44+x/2.0,8,3),Color("fff6c0"))


func populate() -> void:
	process_physics_priority = 12
	rng.seed = arena.field.layout_seed if arena.field.layout_seed else randi()
	delay = rules.grace_seconds
	for i in Atlas.BOSSES.size():
		arena._spawn(Atlas.BOSSES[i],Atlas.home(i),Atlas.BOSSES[i])
	for i in Atlas.GROVES.size():
		var center: Vector2 = Atlas.GROVES[i]
		var pair: Array = ["light_plant","melon","pumpkin"] if Atlas.region(center)==0 and not in_region(center,0) else Atlas.SPECIAL[Atlas.region(center)]
		for j in rules.grove_plants:
			var sprout: Vector2 = garden.find_space(center,145,rng,true)
			if sprout.is_finite():
				garden.spawn(pair[(i+j)%pair.size()],sprout,true)
	var starter_lights := 0
	for i in rules.scattered_plants:
		var p := trail_plant_site() if i>=7 and i%3==0 else Vector2.INF
		if not p.is_finite():
			p = random_site(220.0,i<7)
		if not p.is_finite():
			continue
		var zone := Atlas.region(p)
		var id := Atlas.plant_roll(zone,rng)
		var starter: bool = zone==0 and p.x>$"../Waters".axis(0,p.y)
		if starter or Atlas.REGIONS.find(Atlas.habitat(id))>zone:
			id = Atlas.common_plant(rng)
		if starter and (starter_lights<3 or rng.randf()<0.4):
			id = "light_plant"
			starter_lights += 1
		garden.spawn(id,p,true)
	for i in rules.den_count:
		var location := random_site(480.0,i==0,true)
		if location.is_finite():
			dens.append(Den.create(location,Atlas.WILD[i%Atlas.WILD.size()],1))
	regional_dens()
	outer_dens(1)
	ensure_rose()
	queue_redraw()

# Hand-picked outlying clearings with a short search around occupied sites.
static var OUTSKIRTS: Array = preload("res://scripts/world_layout.gd").data["OUTSKIRTS"]
func outer_dens(day: int) -> void:
	for i in OUTSKIRTS.size():
		var center: Vector2 = OUTSKIRTS[i].snapped(Vector2.ONE*40)
		for candidate in 441:
			var ring := ceili((sqrt(candidate+1.0)-1)/2)
			var offset := Vector2.ZERO
			if ring>0:
				var n := candidate-(2*ring-1)*(2*ring-1)
				offset = Vector2(n%(2*ring)-ring,-ring).rotated(floori(float(n)/(2*ring))*PI/2).round()
			var spot := center+offset*40
			if Atlas.region(spot)!=0 or in_region(spot,0)!=in_region(center,0) or Atlas.travel_lane(spot):
				continue
			if spot.distance_to(session.fire.position)<1050 or spot.distance_to(arena.field.ruin_position)<800:
				continue
			if not near_den(spot,420) and garden.valid(spot):
				var nest := Den.create(spot,Atlas.WILD[i%Atlas.WILD.size()],day)
				nest.outskirts = true
				dens.append(nest)
				break

func regional_dens() -> void:
	for zone in 2:
		var found := false
		for den in dens:
			if in_region(den.pos,zone):
				den.species = Atlas.REGIONAL[zone]
				found = true
				break
		if not found:
			for attempt in 40:
				var spot := random_site(480,false,true)
				if spot.is_finite() and in_region(spot,zone) and dens.size()>=2:
					var old: Dictionary = dens.back()
					if old.species in Atlas.REGIONAL:
						old = dens[-2]
					old.species = Atlas.REGIONAL[zone]
					old.pos = spot
					old.shore = spot
					break
	place_leeches()

func place_leeches() -> void:
	if leech_banks.is_empty():
		leech_banks = Den.shorelines(self)
	for den in dens:
		if den.species=="leech" and den.hp>0 and not $"../Waters".touches_water(den.pos):
			var site := Den.bank(self,den.pos,180)
			if not site.is_empty():
				den.merge(site,true)
				den.hp = minf(den.hp,150)

func pick(pool: Array) -> String:
	return pool[rng.randi_range(0,pool.size()-1)]

func outside(p: Vector2) -> bool:
	var offset := (p-Atlas.BOUNDS.get_center()).abs()/(Atlas.BOUNDS.size*0.5)
	return maxf(offset.x,offset.y)>0.68

# Keep some encounters in sight of paths without obstructing the walking lane.
func trail_plant_site() -> Vector2:
	for attempt in 32:
		var route: Array = Atlas.TRAILS[rng.randi_range(0,Atlas.TRAILS.size()-1)]
		var i := rng.randi_range(1,route.size()-1)
		var a: Vector2 = route[i-1]
		var b: Vector2 = route[i]
		var offset := a.direction_to(b).orthogonal()*rng.randf_range(110,250)*(-1 if rng.randf()<0.5 else 1)
		var point := (a.lerp(b,rng.randf())+offset).snapped(Vector2.ONE*40)
		if point.distance_to(session.fire.position)<rules.camp_radius or Atlas.travel_lane(point):
			continue
		if garden.clear_of_plants(point,200) and garden.valid(point):
			return point
	return Vector2.INF

func random_site(spacing: float,basin := false,den := false) -> Vector2:
	var edge := rng.randf()<rules.outer_bias and not basin
	for attempt in 160:
		var p := (Atlas.BOUNDS.position+Atlas.BOUNDS.size*Vector2(rng.randf(),rng.randf())).snapped(Vector2.ONE*40)
		var starter := p.x>preload("res://scripts/waters.gd").axis(0,p.y) and Atlas.region(p)==0
		if den and (starter!=basin or p.distance_to(arena.field.ruin_position)<800):
			continue
		if basin and (not starter or p.distance_to(session.fire.position)>1350):
			continue
		if edge and not outside(p):
			continue
		if p.distance_to(session.fire.position)<rules.camp_radius or Atlas.travel_lane(p):
			continue
		if near_den(p,spacing) or not garden.clear_of_plants(p,minf(spacing,200)):
			continue
		if garden.valid(p):
			return p
	return Vector2.INF

func ensure_rose() -> void:
	for plant in garden.plants:
		if plant.wild and plant.kind=="balm" and Atlas.region(plant.position)==0 and plant.position.x>$"../Waters".axis(0,plant.position.y):
			return
	var spot := random_site(220.0,true)
	if spot.is_finite():
		garden.spawn("balm",spot,true)
		return
	# Crowded maps still get a complete pass over the starting basin.
	for y in range(int(Atlas.BOUNDS.position.y),int(Atlas.BOUNDS.end.y),40):
		for x in range(int(Atlas.BOUNDS.position.x),int(Atlas.BOUNDS.end.x),40):
			var p := Vector2(x,y)
			if outside(p) or Atlas.region(p)!=0 or x<=$"../Waters".axis(0,y):
				continue
			if p.distance_to(session.fire.position)>=rules.camp_radius and not Atlas.travel_lane(p) and garden.valid(p):
				garden.spawn("balm",p,true)
				return

func near_den(p: Vector2,radius: float) -> bool:
	for den in dens:
		if den.hp>0 and den.species!="axolotl" and den.pos.distance_to(p)<radius:
			return true
	return false

func spawn_safe(p: Vector2) -> bool:
	if replenishing_game and p.is_finite() and arena.field.scatter.protected(arena.field,p):
		return false
	if not p.is_finite() or $"../Waters".reserved(p,26):
		return false
	if get_viewport_rect().grow(50).has_point(arena.player.get_canvas_transform()*p):
		return false
	for plant in garden.plants:
		if not plant.wild and p.distance_to(plant.position)<190:
			return false
	return garden.valid(p)

func spawn(species: String,point: Vector2,origin: String) -> CharacterBody2D:
	serial += 1
	var actor: CharacterBody2D = arena._spawn("Wild%d"%serial,point,species)
	actor.origin = origin
	return actor

func hide_actor(actor: CharacterBody2D) -> void:
	arena.enemies.erase(actor)
	actor.name = "Hidden"+str(actor.get_instance_id())
	actor.queue_free()

func in_region(p: Vector2,zone: int) -> bool:
	return Atlas.region(p)==zone and (zone!=0 or p.x<$"../Waters".axis(0,p.y))

func pack_at(center: Vector2,origin: String) -> bool:
	var points: Array[Vector2] = []
	for i in 3:
		var spot := Vector2.INF
		for attempt in 16:
			var candidate: Vector2 = garden.find_space(center,135,rng)
			if candidate.is_finite() and not points.has(candidate) and arena.clear_path(center,candidate) and candidate.distance_to(arena.player.position)>65:
				spot = candidate
				break
		if not spot.is_finite():
			return false
		points.append(spot)
	for i in 3:
		var actor := spawn("axolotl",points[i],origin)
		actor.slot_id = i
		actor.alerted = true
	return true

const CHICKENS := 44
const BOARS := 24

var replenishing_game := false

func flock_space(center: Vector2,needed: int) -> Array[Vector2]:
	var points: Array[Vector2] = []
	var first := rng.randi_range(0,7)
	for step in 8:
		var offset := Vector2.RIGHT.rotated((first+step)*PI/4).round()*40
		var p := center+offset
		if distance_to_team(p)>600 and spawn_safe(p) and arena.clear_path(center,p):
			points.append(p)
			if points.size()==needed:
				break
	return points

func populate_game(chickens_only := false,budget := 1000) -> bool:
	replenishing_game = game_day>0
	var birds := 0
	var crabs := 0
	var boars := 0
	var flocks := {}
	for actor in arena.enemies:
		if actor.species=="crab":
			crabs += 1
		elif actor.species=="boar":
			boars += 1
		elif actor.species=="chicken":
			birds += 1
			flocks[actor.home] = flocks.get(actor.home,0)+1
	# Rejoin lone survivors first, then fill pairs if only one bird is missing.
	for size in [1,2]:
		for center in flocks:
			if budget<=0:
				replenishing_game = false
				return false
			if birds>=CHICKENS or (size==2 and birds<CHICKENS-1):
				break
			if flocks[center]!=size or distance_to_team(center)<=660:
				continue
			var open := flock_space(center,1)
			if not open.is_empty():
				spawn("chicken",open[0],"game").home = center
				flocks[center] += 1
				birds += 1
				budget -= 1
	for attempt in 96:
		if budget<=0:
			replenishing_game = false
			return false
		var left := CHICKENS-birds
		if left<2:
			break
		var center := random_site(150,birds==0 and attempt<8)
		if not center.is_finite() or distance_to_team(center)<=660 or not spawn_safe(center):
			continue
		if flocks.keys().any(func(p): return center.distance_to(p)<200):
			continue
		var count := left if left<=3 else 2 if left==4 else rng.randi_range(2,3)
		var spots := flock_space(center,count-1)
		if spots.size()!=count-1:
			continue
		spawn("chicken",center,"game")
		for p in spots:
			spawn("chicken",p,"game").home = center
		flocks[center] = count
		birds += count
		budget -= count
	if chickens_only:
		replenishing_game = false
		return true
	for attempt in 320:
		if budget<=0:
			replenishing_game = false
			return false
		if crabs>=24:
			break
		var spot := Vector2(rng.randi_range(-3700,0),rng.randi_range(-7700,6000)).snapped(Vector2.ONE*garden.GRID)
		if in_region(spot,0) and Atlas.wading(spot) and spot.distance_to(Atlas.LAIRS[0])>650 and distance_to_team(spot)>600 and spawn_safe(spot):
			spawn("crab",spot,"game")
			crabs += 1
			budget -= 1
	for i in range(boars,BOARS):
		if budget<=0:
			replenishing_game = false
			return false
		for attempt in 12:
			var spot := random_site(150,i<2 and attempt<6)
			if spawn_safe(spot) and distance_to_team(spot)>600:
				spawn("boar",spot,"game")
				budget -= 1
				break

	replenishing_game = false
	return true

func check_pits() -> void:
	var p: Vector2 = arena.player.position
	if not in_region(p,2):
		return
	for i in $"../Waters".POOLS.size():
		var pool: Array = $"../Waters".POOLS[i]
		var center := Vector2(pool[0],pool[1])
		if not in_region(center,2):
			continue
		var edge := (p-center)/Vector2(pool[2]+145,pool[3]+145)
		if edge.length()>1.0:
			continue
		if pit_days.has(i):
			var existing: Dictionary = dens[pit_days[i]]
			if existing.shore.distance_to(p)<Den.FAR:
				existing.awake = true
				return
			continue
		var nest := Den.create(p,"axolotl",session.state.day)
		nest.awake = true
		pit_days[i] = dens.size()
		dens.append(nest)
		Den.call_residents(self,dens.size()-1)
		return

func replenish() -> void:
	var state = session.state
	var total := 0
	for creature in arena.enemies:
		if creature.origin=="wild":
			total += 1
	if total>=rules.population(state.day,state.night):
		return
	pulse += 1
	for attempt in 12:
		var p := random_site(285)
		if p.distance_to(arena.field.ruin_position)<420 or not spawn_safe(p) or near_den(p,320):
			continue
		var species := pick(Atlas.WILD)
		for zone in 2:
			if in_region(p,zone) and rng.randf()<0.35:
				species = Atlas.REGIONAL[zone]
		spawn(species,p,"wild")
		return

func den_at(point: Vector2,radius := 35.0) -> int:
	for i in dens.size():
		if dens[i].species!="axolotl" and dens[i].hp>0 and point.distance_to(dens[i].pos)<=radius:
			return i
	return -1

func reseed(plant: Node2D) -> void:
	regrowth.append({"kind":plant.kind,"pos":plant.position,"day":session.state.day+2})

func regrow(budget := 1000) -> void:
	for i in range(regrowth.size()-1,-1,-1):
		var seed := regrowth[i]
		if seed.day>session.state.day:
			continue
		budget -= 1
		if budget<0:
			break
		var zone: int = arena.field.scatter.region(seed.pos)
		for attempt in 100:
			var spot := (Atlas.BOUNDS.position+Atlas.BOUNDS.size*Vector2(rng.randf(),rng.randf())).snapped(Vector2.ONE*40)
			if arena.field.scatter.region(spot)!=zone or Atlas.travel_lane(spot) or arena.field.scatter.protected(arena.field,spot):
				continue
			if garden.valid(spot) and garden.clear_of_plants(spot,92):
				garden.spawn(seed.kind,spot,true)
				regrowth.remove_at(i)
				break

static func daily_giants(day: int) -> int:
	return 0 if day<=5 else 1 if day<8 else 2

func spawn_pioneers() -> void:
	var day: int = session.state.day
	if giant_day!=day:
		giant_day = day
		giants_spawned = 0
	# Count arrivals, not survivors. Retry failed searches on the next ecology tick.
	var missing := daily_giants(day)-giants_spawned
	if missing<=0 or arena.field.guest():
		return
	for attempt in 12:
		var point := random_site(360)
		if not point.is_finite() or arena.field.scatter.protected(arena.field,point) or not spawn_safe(point):
			continue
		if arena.enemies.any(func(a): return a.giant and a.position.distance_to(point)<480):
			continue
		var giant := spawn(pick(Atlas.WILD),point,"pioneer")
		giant.enlarge()
		giant.idle = 0.01
		giants_spawned += 1
		missing -= 1
		if missing==0:
			break

func _physics_process(delta: float) -> void:
	if not session.state.night:
		pending_nests.clear()
	elif not pending_nests.is_empty():
		var builder: CharacterBody2D = pending_nests.pop_front()
		if is_instance_valid(builder) and builder in arena.enemies:
			Den.try_nest(self,builder,session.state.day)
	approach_lab()
	approach_vaults()
	for den in dens:
		if den.flash>0:
			den.flash = maxf(0,den.flash-delta)
			queue_redraw()
	clock -= delta
	if clock<=0 or last_day!=session.state.day or last_night!=session.state.night:
		clock = 0.35
		last_day = session.state.day
		last_night = session.state.night
		regrow(3)
		spawn_pioneers()
		Den.tick(self,true)
		check_pits()
	delay -= delta*session.speed
	var half: int = session.state.day*2+int(session.state.night)
	if half!=game_day and (delay<=0 or session.state.day>1 or pulse>0):
		if populate_game(game_day>0 and game_day/2==session.state.day,4):
			game_day = half
	if delay<=0:
		replenish()
		delay = rules.interval(session.state.day)*(0.75 if session.state.night else 1.0)

func snapshot() -> Dictionary:
	return {"giant_day":giant_day,"giants_spawned":giants_spawned,"regrowth":regrowth.duplicate(true),"rose_seeded":true,"clock":clock,"last_day":last_day,"last_night":last_night,"pit_days":pit_days.duplicate(),"game_day":game_day,"lab_awake":lab_awake,"awakened":awakened.duplicate(),"looted":looted.duplicate(),"delay":delay,"rng":rng.state,"dens":dens.duplicate(true),"serial":serial,"pulse":pulse}

func restore(data: Dictionary) -> void:
	pending_nests.clear()
	regrowth.assign(data.get("regrowth",[]).duplicate(true))
	clock = data.clock
	last_day = data.last_day
	last_night = data.last_night
	game_day = data.game_day
	giant_day = data.get("giant_day",0)
	giants_spawned = data.get("giants_spawned",0)
	pit_days = data.pit_days.duplicate()
	lab_awake = data.get("lab_awake",false)
	awakened = data.awakened.duplicate()
	looted = data.looted.duplicate()
	delay = data.delay
	rng.state = data.rng
	dens.assign(data.dens.duplicate(true))
	for i in dens.size():
		var nest := dens[i]
		if nest.pos.distance_to(arena.field.ruin_position)>=800 or nest.hp<=0:
			continue
		var spot := random_site(420,true,true)
		if spot.is_finite():
			nest.pos = spot
			nest.shore = spot
			for actor in arena.enemies:
				if actor.den_id==i and actor.origin in ["resident_den","keeper"]:
					actor.position = spot
					actor.home = spot
					actor.route.clear()
	if not dens.is_empty() and dens.front().has("legacy"):
		for den in dens:
			den.erase("legacy")
		regional_dens()
	else:
		place_leeches()
	if not dens.any(func(d: Dictionary) -> bool: return d.get("outskirts",false)):
		outer_dens(session.state.day)
	if not data.has("rose_seeded"):
		ensure_rose()
	serial = data.serial
	pulse = data.pulse
	queue_redraw()

func _draw() -> void:
	arena.trials.progress.camps(self)
	for i in Atlas.VAULTS.size():
		treasure(i)
	for den in dens:
		if not get_parent().editing and not arena.field.chunks.covers(den.pos):
			continue
		if den.hp<=0 or den.species=="axolotl":
			continue
		draw_set_transform(den.pos)
		var hue := Color(Atlas.FAUNA[den.species][8])
		draw_rect(Rect2(-32,-14,64,26),Color("574731"))
		draw_rect(Rect2(-24,-22,48,34),Color("41342d"))
		for i in 11:
			var p := Vector2(2*roundf(15*cos(PI*i/10)),2*roundf(-11*sin(PI*i/10)))
			draw_rect(Rect2(p-Vector2(8,8),Vector2(16,14)),Color("554431"))
			draw_rect(Rect2(p-Vector2(6,6),Vector2(12,8)),Color("988458"))
			draw_rect(Rect2(p-Vector2(6,6),Vector2(10,2)),Color("bfaf7a"))
		draw_rect(Rect2(-18,-10,36,18),Color("271e23"))
		for sign_x in [-1,1]:
			draw_rect(Rect2(sign_x*10-2,-4,4,4),hue.lightened(0.4))
			for i in 3:
				draw_rect(Rect2(sign_x*(22+6*i),6-i*4,4,10),hue.darkened(i*0.12))
		draw_string(ThemeDB.fallback_font,Vector2(-90,-36),Atlas.FAUNA[den.species][0]+" den",HORIZONTAL_ALIGNMENT_CENTER,180,13,Color("fff1c1"))


		if den.flash>0:
			draw_rect(Rect2(-28,-19,56,29),Color("ffffffab"))
		if den.hp<Den.maximum(den.species):
			draw_rect(Rect2(-32,-33,64,5),Color("361f23"))
			draw_rect(Rect2(-31,-32,62*den.hp/Den.maximum(den.species),3),Color("ee7756"))
