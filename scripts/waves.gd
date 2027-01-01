extends Node

signal launched_wave

const Atlas = preload("res://scripts/atlas.gd")
const Rules = preload("res://scripts/encounter_rules.gd")
const DIRECTIONS := ["E","SE","S","SW","W","NW","N","NE"]
@export var rules: Rules = preload("res://data/encounters.tres")
@onready var arena := $"../Combat"
@onready var wild := $"../Wilderness"
@onready var session := $"../Session"
var rng := RandomNumberGenerator.new()
var night := 0
var launched := 0
var sectors: Array[int] = []
var pending: Array[String] = []
var next_time := 0.0
var spawn_delay := 0.0
var serial := 0
var last_sector := -1
var scouting := {}
var check_left := 0.0
var quiet := 0.0
var anchor_peer := 0
var threat_left := 0.0
var retry_left := 0.0
var missed := false
var scout_preview_until := 0

func can_lure(point: Vector2) -> bool:
	return session.state.night and eligible(point) and not scouting.has("lure")

func lure(point: Vector2) -> void:
	scouting.lure = point
	scouting.until = session.state.elapsed+10.0
	$"../Effects".world_sound("bud_charge",point)

func eligible(point: Vector2) -> bool:
	if Atlas.in_cave(point):
		return false
	for id in Atlas.BOSSES:
		var actor := arena.get_node_or_null(NodePath(id))
		if actor and actor.boss.room.state.get("awake",false) and Atlas.inside(actor,point):
			return false
	return true

func anchor() -> Vector2:
	if arena.coop==null:
		return arena.player.position if eligible(arena.player.position) else Vector2.INF
	var peers := []
	for id in arena.coop.roster:
		var row: Dictionary = arena.coop.roster[id]
		if row.hp>0 and eligible(row.pos):
			peers.append(id)
	if peers.is_empty():
		return Vector2.INF
	if anchor_peer not in peers:
		anchor_peer = peers[(night+launched-1)%peers.size()]
	return arena.coop.roster[anchor_peer].pos

func scout(day: int) -> void:
	if day<3:
		return
	if scouting.get("day",0)!=day:
		var known = $"../Journal".exploration
		var options := []
		for site in arena.trials.progress.sites:
			if known.known(site):
				options.append(site)
		for den in wild.dens:
			if den.hp>0 and den.species in Atlas.WILD and known.known(den.pos):
				options.append(den.pos)
		if options.is_empty():
			options = [arena.trials.progress.sites[0]]
		scouting.merge({"day":day,"point":options[day%options.size()],"done":false},true)
	if scouting.done:
		return
	var heroes: Array = arena.coop.live_players() if arena.coop!=null else [arena.player]
	for hero in heroes:
		if hero.position.distance_to(scouting.point)<100:
			scouting.done = true
			scout_preview_until = Time.get_ticks_msec()+5500
			$"../Effects".world_sound("discover",hero.position)
			break

func portraits() -> Array:
	var kinds := []
	if night==0:
		for i in rules.wave_count(session.state.day):
			for kind in lineup(session.state.day,i):
				if kind not in kinds:
					kinds.append(kind)
	elif not sectors.is_empty() and pending.is_empty():
		return featured()
	else:
		for kind in pending:
			if kind in Hunter.COST and kind not in kinds:
				kinds.append(kind)
		for actor in arena.enemies:
			if actor.origin=="wave" and actor.species in Hunter.COST and actor.species not in kinds:
				kinds.append(actor.species)
	return kinds

func start_hunt(actor: CharacterBody2D) -> void:
	var known = $"../Journal".exploration
	var best := INF
	var retreat: Vector2 = actor.position
	for point in arena.trials.progress.sites+Atlas.GROVES:
		var distance := actor.position.distance_to(point)
		if distance>=best or not known.known(point):
			continue
		var site: Vector2 = arena.garden.find_space(point+Vector2.DOWN*90,96,rng)
		if site.is_finite() and wild.spawn_safe(site) and not arena.raid_route(actor.position,site).is_empty():
			best = distance
			retreat = site
	# With no discovered landmark, keep the survivor reachable near the battle.
	if best==INF:
		for k in 8:
			var site: Vector2 = actor.position+Vector2.RIGHT.rotated(TAU*k/8)*430
			if Atlas.BOUNDS.grow(-50).has_point(site) and arena.garden.valid(site) and arena.clear_path(actor.position,site):
				retreat = site
				break
	actor.position = retreat
	actor.home = retreat
	actor.waypoint = retreat
	actor.idle = 0.7
	actor.origin = "hunt"
	actor.alerted = false
	actor.returning = false
	actor.pursuit_left = 0
	actor.attacker = null
	actor.calm = 1.0
	actor.windup = 0
	actor.route.clear()
	actor.special.buds.clear()
	actor.special.left = 0.0
	actor.reset_physics_interpolation()
	arena.field.tell("The Night Gardener survived   •   Follow its marker on the map")


func _ready() -> void:
	process_physics_priority = 11
	if $"../Foraging".layout_seed!=0:
		rng.seed = $"../Foraging".layout_seed+91

func begin(day: int) -> void:
	night = day
	quiet = 0
	missed = false
	retry_left = 0
	threat_left = 0
	anchor_peer = 0
	launched = 0
	next_time = rules.warning_seconds
	sectors.clear()
	pending.clear()
	spawn_delay = 0

func announce() -> void:
	anchor_peer = 0
	var center := anchor()
	if not center.is_finite():
		retry_left = 0.75
		missed = true
		return
	if quiet>0 or missed:
		next_time = maxf(next_time,session.state.elapsed+rules.warning_seconds)
		missed = false
	for kind in featured():
		$"../Effects".world_sound(Hunter.CALL[kind],center)
	var first := (last_sector+rng.randi_range(2,6))%8
	sectors.assign([available_sector(first)])
	if launched>=1 or night>=3:
		var flank := available_sector((sectors[0]+rng.randi_range(3,5))%8)
		if not sectors.has(flank):
			sectors.append(flank)
	last_sector = sectors[0]

func available_sector(requested: int) -> int:
	var entry := approach(requested)
	if not entry.is_finite():
		return requested
	var offset: Vector2 = entry-anchor()
	return posmod(roundi(offset.angle()/(PI/4)),8)

const Hunter = preload("res://scripts/night_hunter.gd")

func lineup(day: int,index: int) -> Array:
	if day<3:
		return []
	if day<6:
		if day==5 and index==0:
			return ["lantern_moth"]
		return ["rootbreaker"] if index==1 else []
	if day==6:
		return [["rootbreaker"],["lantern_moth"],["rootbreaker","lantern_moth"]][index]
	if day<=8:
		return [["piper"],["rootbreaker"],["lantern_moth","piper"]][index]
	if day%3==0 and index==2:
		return ["gardener"] if not scouting.has("hunt") else ["piper","rootbreaker"]
	var cycle := ["rootbreaker","lantern_moth","piper"]
	var first: int = (index+day)%3
	return [cycle[first]] if index==0 or day==9 else [cycle[first],cycle[(first+1)%3]]

func featured() -> Array:
	return lineup(night,launched)

func launch() -> void:
	launched_wave.emit()
	var budget := rules.strength(night,launched)
	if launched==0 and scouting.get("day",0)==night and scouting.get("done",false):
		budget -= 1
	for kind in featured():
		if budget>=Hunter.COST[kind] and not arena.enemies.any(func(a): return a.species==kind and a.origin=="wave"):
			pending.append(kind)
			budget -= Hunter.COST[kind]
	var unlocked: Array[String] = []
	for i in Atlas.REGIONAL.size():
		if $"../Waters".opened[i]:
			unlocked.append(Atlas.REGIONAL[i])
	if not unlocked.is_empty():
		var regional: String = unlocked[(night-1+launched)%unlocked.size()]
		var cost := 3 if regional=="axolotl" else 1
		if budget>=cost:
			pending.append(regional)
			budget -= cost
	for i in budget:
		pending.append(rules.wave_species(Atlas.WILD,night,launched,rng))
	launched += 1
	next_time = rules.warning_seconds+session.state.duration()*launched/rules.wave_count(night)
	spawn_delay = 0

func approach(sector: int) -> Vector2:
	var hero := anchor()
	if not hero.is_finite():
		return Vector2.INF
	for turn in [0,-1,1,-2,2,-3,3,4]:
		for attempt in 4:
			var direction := Vector2.RIGHT.rotated((sector+turn)*PI/4+rng.randf_range(-0.25,0.25))
			var p := (hero+direction*rng.randf_range(rules.spawn_radius,rules.spawn_radius+115)).snapped(Vector2.ONE*40)
			if not Atlas.BOUNDS.grow(-48).has_point(p) or not wild.spawn_safe(p):
				continue
			if arena.coop!=null and arena.coop.live_players().any(func(h): return h.position.distance_to(p)<530):
				continue
			if arena.raid_route(p,hero).size()>0:
				return p
	return Vector2.INF

func active_count() -> int:
	var count := 0
	for actor in arena.enemies:
		if actor.origin=="wave":
			count += 1
	return count

func empower(actor: CharacterBody2D) -> void:
	const Traits = preload("res://scripts/night_traits.gd")
	Traits.apply_mask(actor,Traits.roll(night,launched,rng))

func dispatch() -> void:
	if active_count()+(3 if pending.front()=="axolotl" else 1)>rules.active_cap:
		spawn_delay = 1.0
		return
	var location := approach(sectors[pending.size()%sectors.size()])
	if not location.is_finite():
		spawn_delay = 1.0
		return
	if pending.front()=="axolotl":
		if wild.pack_at(location,"wave"):
			for i in 3:
				empower(arena.enemies[-1-i])
			pending.pop_front()
			if pending.is_empty():
				sectors.clear()
		spawn_delay = 1.0
		return
	serial += 1
	var species: String = pending.pop_front()
	var actor: CharacterBody2D = arena._spawn("Raid%d"%serial,location,species)
	actor.origin = "wave"
	if species not in Hunter.COST:
		empower(actor)
	actor.alerted = true
	if rules.ranged_variants.has(species) and (launched>=3 or night>=2):
		actor.stats.reach = rules.ranged_variants[species]
		actor.stats.windup = 1.0
		actor.stats.recovery = 1.65
	spawn_delay = maxf(0.55,1.5-0.08*(night+launched))
	if pending.is_empty():
		sectors.clear()

func dawn() -> void:
	scouting.erase("lure")
	scouting.erase("until")
	if night in range(1,6) and launched==rules.wave_count(night) and pending.is_empty() and active_count()==0:
		var point: Vector2 = session.fire_point()
		var has_fire := point.is_finite()
		if not has_fire:
			point = session.player.position
		var cache: Array = [["wood",2],["pulp",2],["nectar",2],["glow",2],["fire_gill",2]][night-1]
		arena.field.spawn_drop(preload("res://scripts/pack.gd").make(cache[0],cache[1]),point+Vector2.DOWN*48)
		arena.field.tell("Night %d cleared   •   Supplies %s"%[night,"by the fire" if has_fire else "nearby"])
		arena.attacked.emit("discover")
		if night==5:
			arena.trials.roll(2)
			arena.trials.drop(point+Vector2.RIGHT*52)
	for actor in arena.enemies:
		if actor.origin=="wave":
			if actor.species=="gardener":
				start_hunt(actor)
				scouting.hunt = actor.home
				continue
			if actor.attached:
				actor.origin = "orphan"
				continue
			actor.origin = "retreat"
			actor.charge = Vector2.ZERO
			actor.calm = 0
			actor.stunned = 0
			actor.grass_time = 0
			actor.alerted = false
			actor.windup = 0
			actor.barrier = false
			actor.route.clear()
			actor.retreat = rules.retreat_seconds
	night = 0
	pending.clear()
	sectors.clear()

func tick(delta: float) -> void:
	var state = session.state
	if not state.night:
		if night!=0:
			dawn()
		check_left -= delta
		if check_left<=0:
			scout(state.day)
			check_left = 0.3
		return
	if scouting.has("lure") and state.elapsed>=scouting.until:
		scouting.erase("lure")
		scouting.erase("until")
	if state.day!=night:
		begin(state.day)
	if launched>0 and pending.is_empty() and sectors.is_empty():
		threat_left -= delta
		if threat_left<=0:
			threat_left = 0.4
			for foe in arena.enemies:
				if foe.origin=="wave" and (foe.windup>0 or foe.swing>0 or foe.charge!=Vector2.ZERO):
					quiet = minf(state.elapsed+12.0,session.state.duration()-25.0)
					break
		if state.elapsed<quiet:
			return
	if pending.is_empty() and launched<rules.wave_count(night):
		retry_left -= delta
		if sectors.is_empty() and retry_left<=0 and state.elapsed>=next_time-rules.warning_seconds:
			announce()
		if not sectors.is_empty() and state.elapsed>=next_time:
			launch()
	if not pending.is_empty():
		spawn_delay -= delta
		if spawn_delay<=0:
			dispatch()

func _physics_process(delta: float) -> void:
	tick(delta*session.speed)

func banner() -> String:
	if Atlas.in_cave(session.player.position):
		return ""
	if night==0:
		var life = session.state
		if not life.night and life.day>=3:
			var scouted: bool = scouting.get("day",0)==life.day and scouting.get("done",false)
			if scouted and Time.get_ticks_msec()<scout_preview_until:
				return "Tonight   •   One fewer escort"
			if life.duration()-life.elapsed<=60 and (scouted or arena.field.bag.total("watch_bell")>0):
				return "Tonight   •   One fewer escort" if scouted else "Tonight"
		if not life.night and life.day<=5 and life.duration()-life.elapsed<=45:
			if not session.fire_point().is_finite():
				return "Night approaches   •   Build a campfire or find light"
			var need := maxi(0,ceili((life.duration()-life.elapsed+life.tuning.night_seconds(life.day)-session.fire_fuel())/life.tuning.wood_seconds))
			return "Night %d in %ds   •   %s"%[life.day,ceili(life.duration()-life.elapsed),"%d wood needed"%need if need else "Fire ready   •   R reloads"]
		return ""
	var wave := rules.wave_count(night)
	var count := active_count()
	if not sectors.is_empty() and pending.is_empty():
		var bearings := PackedStringArray()
		for i in sectors:
			bearings.append(DIRECTIONS[i])
		return "Wave %d / %d    •    %s    •    %ds" % [launched+1,wave," + ".join(bearings),ceili(next_time-session.state.elapsed)]
	if count>0 or not pending.is_empty():
		return "Wave %d / %d    •    %d attackers" % [launched,wave,count+pending.size()+2*pending.count("axolotl")]
	if launched>=wave:
		return "Waves cleared    •    Hold until dawn"
	return "Next wave    •    %ds" % maxi(0,ceili(maxf(next_time,quiet+rules.warning_seconds)-session.state.elapsed))

func snapshot() -> Dictionary:
	return {"scout":scouting.duplicate(),"quiet":quiet,"peer":anchor_peer,"night":night,"launched":launched,"next":next_time,"sectors":sectors.duplicate(),"pending":pending.duplicate(),"delay":spawn_delay,"serial":serial,"last":last_sector,"rng":rng.state}

func restore(data: Dictionary) -> void:
	var reported: bool = data.get("scout",{}).get("done",false) and not scouting.get("done",false)
	scouting = data.get("scout",{}).duplicate()
	if reported and arena.coop!=null and not arena.coop.host and not session.state.night:
		scout_preview_until = Time.get_ticks_msec()+5500
	quiet = data.get("quiet",0.0)
	anchor_peer = data.get("peer",0)
	night = data.night
	launched = data.launched
	next_time = data.next
	sectors.assign(data.sectors)
	pending.assign(data.pending)
	spawn_delay = data.delay
	serial = data.serial
	last_sector = data.last
	rng.state = data.rng

func _unhandled_key_input(event: InputEvent) -> void:
	if not get_parent().testing_enabled() or not event.pressed or event.echo or arena.field.opened:
		return
	if event.keycode==KEY_F7:
		var state = session.state
		if not state.night:
			state.night = true
			state.elapsed = 0
			begin(state.day)
		if pending.is_empty() and launched<rules.wave_count(state.day):
			state.elapsed = maxf(state.elapsed,next_time-rules.warning_seconds)
			tick(0)
