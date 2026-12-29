extends SceneTree

var failed := false

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	failed = failed or not ok

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world(true)
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	var combat := world.get_node("Combat")
	var fx := world.get_node("Effects")
	var field := world.get_node("Foraging")
	var p := world.get_node("Player")
	var creature: CharacterBody2D = combat._spawn("TestCritter",Vector2(1100,460))
	var view := creature.get_node("View")
	await physics_frame
	await physics_frame
	var old: float = view.clock
	Input.action_press("move_up")
	for i in 19:
		await physics_frame
	Input.action_release("move_up")
	check(fx.voices.dirt.playing,"dirt footfall")
	check(view.clock > old and creature.velocity.is_zero_approx(),"idle animation clock")
	p.position = Vector2(800,580)
	Input.action_press("move_left")
	for i in 19:
		await physics_frame
	Input.action_release("move_left")
	check(fx.voices.grass.playing,"grass footfall")
	field.selected = 4
	field.bag.slots[4].ammo = 0
	combat.attack()
	check(not fx.voices.spore.playing,"empty caster silent")
	field.bag.slots[4].ammo = 1
	p.aim = Vector2.LEFT
	combat.attack()
	check(fx.voices.spore.playing,"spore audio")
	combat.recovery = 0
	field.selected = 5
	combat.attack()
	check(fx.voices.swing.playing,"swing audio")
	creature.idle = 0.01
	view.call_delay = 0.01
	var moved := false
	var sounded := false
	var bounded := true
	for i in 180:
		await physics_frame
		moved = moved or creature.home.distance_to(creature.position)>3
		sounded = sounded or view.voice.playing
		bounded = bounded and creature.position.distance_to(creature.home)<=creature.stats.roam_radius
	check(moved and bounded,"bounded wandering")
	check(sounded,"critter chitter")
	creature.position = creature.home+Vector2(-85,0)
	creature.alerted = true
	p.position = Vector2(400,460)
	for i in 90:
		await physics_frame
	check(not creature.alerted and creature.position.distance_to(creature.home)<6,"return home")
	var seen := []
	for id in combat.Pack.CATALOG:
		if combat.Pack.CATALOG[id].ammo_capacity<=0:
			continue
		var cue: String = combat.SHOT_CUES[id]
		var stream = fx.voices[cue].stream
		check(stream not in seen and fx.remote_voices[cue].stream==stream,"distinct local and remote "+id)
		seen.append(stream)
		field.bag.slots[4] = combat.Pack.make(id)
		field.selected = 4
		combat.recovery = 0
		combat.attack()
		check(fx.voices[cue].playing,"fire "+id)
	var dummy = combat._spawn("ImpactDummy",p.position+Vector2(70,0))
	combat.strike(dummy,0)
	check(not fx.voices.enemy_hit.playing,"no impact on rejected damage")
	combat.strike(dummy,1)
	check(fx.voices.enemy_hit.playing,"confirmed damage impact")
	var pitch: float = fx.voices.enemy_hit.pitch_scale
	combat.strike(dummy,1)
	check(fx.voices.enemy_hit.pitch_scale==pitch,"simultaneous impacts grouped")
	for step in fx.WADE_STEPS:
		fx.player_sound("wade")
		check(fx.voices.wade.stream==step and fx.voices.wade.playing,"wading variation")
	p.advance(.016,Vector2.RIGHT,Vector2.RIGHT,true)
	check(fx.voices.dash.playing,"dash whoosh")
	p.dash_left = 0
	var garden=world.get_node("Garden")
	garden.ride(garden.add_pet("light_plant",p.position))
	var pool:=Vector2.INF
	for x in range(-3500,-900,40):
		var pos=Vector2(x,-2000)
		if world.Atlas.wading(pos) and world.Atlas.wading(pos+Vector2(10,0)):
			pool=pos
			break
	for origin in [Vector2(780,480),pool]:
		p.position=origin
		var surface=world.surface_at(origin)
		fx.voices[surface].stop()
		fx.walked=47.99
		p.advance(.016,Vector2.RIGHT,Vector2.RIGHT,false)
		fx._physics_process(.016)
		check(p.riding and fx.voices[surface].playing,"mounted step "+surface)
	for cue in ["witch_beam","hound_roll","coal_bite","sun_cast","shell_hit","entangle","seed_pop","thunder","bell_ghost","fire","grass_spell","burr_snap","thump"]:
		var voice = fx.voices[cue]
		voice.stop()
		garden.companion_effect(cue,p.position,Color.WHITE)
		check(voice.playing,"companion audio "+cue)
		voice.stop()
	world.queue_free()
	await create_timer(0.3).timeout
	quit(1 if failed else 0)
