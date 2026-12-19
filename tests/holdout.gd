extends SceneTree

func _initialize() -> void:
	run.call_deferred()

# Equipment and defenses are a prepared fixture. Movement, damage and time run in physics.
func run() -> void:
	var world := preload("res://tests/fixture.gd").world(true)
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	var c := world.get_node("Combat")
	var p := world.get_node("Player")
	var g := world.get_node("Garden")
	var s := world.get_node("Session")
	var waves := world.get_node("Waves")
	var f := world.get_node("Foraging")
	if "--legacy" not in OS.get_cmdline_user_args():
		f.bag.slots[4] = f.Pack.make("seed_shot")
		f.bag.slots[6] = f.Pack.make("pumpkin_armor")
		f.bag.slots[7] = f.Pack.make("patch",4)
		f.selected = 6
		f.eat()
	f.selected = 5
	s.state.night = true
	s.speed = 5.0
	for point in [Vector2(760,560),Vector2(840,400)]:
		print("turret placement ",point," valid ",g.valid(point))
		if g.valid(point):
			g.spawn("melon",point,false)
	if "--party" in OS.get_cmdline_user_args():
		g.add_pet("melon",Vector2(744,480))
		g.add_pet("light_plant",Vector2(848,480))
	var defeated := 0
	var previous := 0
	var lowest := 100.0
	for frame in 7400:
		await physics_frame
		var count: int = waves.active_count()
		defeated += maxi(0,previous-count) if s.state.night else 0
		previous = count
		lowest = minf(lowest,s.state.health)
		if not s.state.night or s.state.health<=0:
			break
		if s.state.health<=65 and f.bag.total("patch")>0:
			f.selected = 7
			f.eat()
			f.selected = 5
		var distance: float = f.Pack.CATALOG.thorn.reach if "--legacy" in OS.get_cmdline_user_args() else 260.0
		var target: CharacterBody2D
		for actor in c.enemies:
			var d: float = actor.position.distance_to(p.position)
			if d<distance and (d<=f.Pack.CATALOG.thorn.reach or actor.stats.reach>100) and c.clear_path(p.position,actor.position):
				distance = d
				target = actor
		if target:
			f.selected = 4 if distance>f.Pack.CATALOG.thorn.reach and f.bag.slots[4].ammo>0 else 5
			p.aim = p.position.direction_to(target.position)
			c.attack()
	print("Party survivors ",g.allies.size())
	print("Wave count ",waves.launched," defeats ",defeated," lowest HP ",lowest," cause ",s.state.cause," position ",p.position)
	var ok: bool = s.state.day==2 and s.state.health>0 and waves.launched==5 and defeated>0
	print("PASS defended to dawn" if ok else "FAIL holdout")
	paused = false
	world.queue_free()
	await create_timer(0.25).timeout
	quit(0 if ok else 1)
