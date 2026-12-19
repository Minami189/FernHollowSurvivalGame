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
	Input.action_press("move_right")
	for i in 19:
		await physics_frame
	Input.action_release("move_right")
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
		for enemy in combat.enemies:
			bounded = bounded and enemy.position.distance_to(enemy.home)<=enemy.stats.roam_radius
	check(moved and bounded,"bounded wandering")
	check(sounded,"critter chitter")
	creature.position = creature.home+Vector2(-85,0)
	creature.alerted = true
	p.position = Vector2(400,460)
	for i in 90:
		await physics_frame
	check(not creature.alerted and creature.position.distance_to(creature.home)<6,"return home")
	world.queue_free()
	await create_timer(0.3).timeout
	quit(1 if failed else 0)
