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

func _ready() -> void:
	process_physics_priority = 11
	if $"../Foraging".layout_seed!=0:
		rng.seed = $"../Foraging".layout_seed+91

func begin(day: int) -> void:
	night = day
	launched = 0
	next_time = rules.warning_seconds
	sectors.clear()
	pending.clear()
	spawn_delay = 0

func announce() -> void:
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
	var offset: Vector2 = entry-arena.player.position
	return posmod(roundi(offset.angle()/(PI/4)),8)

func launch() -> void:
	launched_wave.emit()
	for i in rules.strength(night,launched):
		pending.append(rules.wave_species(Atlas.WILD,night,launched,rng))
	var unlocked: Array[String] = []
	for i in Atlas.REGIONAL.size():
		if $"../Waters".opened[i]:
			unlocked.append(Atlas.REGIONAL[i])
	if not unlocked.is_empty():
		pending.append(unlocked[(night-1+launched)%unlocked.size()])
	launched += 1
	next_time = rules.warning_seconds+session.state.duration()*launched/rules.wave_count(night)
	spawn_delay = 0

func approach(sector: int) -> Vector2:
	var hero: Vector2 = arena.player.position
	for turn in [0,-1,1,-2,2,-3,3,4]:
		for attempt in 4:
			var direction := Vector2.RIGHT.rotated((sector+turn)*PI/4+rng.randf_range(-0.25,0.25))
			var p := (hero+direction*rng.randf_range(rules.spawn_radius,rules.spawn_radius+115)).snapped(Vector2.ONE*40)
			if not Atlas.BOUNDS.grow(-48).has_point(p) or not wild.spawn_safe(p):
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
		return
	if state.day!=night:
		begin(state.day)
	if pending.is_empty() and launched<rules.wave_count(night):
		if sectors.is_empty() and state.elapsed>=next_time-rules.warning_seconds:
			announce()
		if state.elapsed>=next_time:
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
	return "Next wave    •    %ds" % ceili(next_time-session.state.elapsed)

func snapshot() -> Dictionary:
	return {"night":night,"launched":launched,"next":next_time,"sectors":sectors.duplicate(),"pending":pending.duplicate(),"delay":spawn_delay,"serial":serial,"last":last_sector,"rng":rng.state}

func restore(data: Dictionary) -> void:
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
