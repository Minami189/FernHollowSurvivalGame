extends SceneTree

const Traits = preload("res://scripts/night_traits.gd")
const Kind = Traits.Kind

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world(false)
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var c := world.get_node("Combat")
	var waves := world.get_node("Waves")
	var life = world.get_node("Session").state
	var start: Vector2 = c.player.position+Vector2.RIGHT*130
	var mark: Vector2 = c.player.position
	var hp_before: float = life.health
	c.barrage.launch("lightning",start,mark,8.0)
	c.barrage.tick(c,0.35)
	assert(life.health==hp_before)
	c.player.position += Vector2.DOWN*30
	c.barrage.tick(c,0.02)
	assert(life.health==hp_before and c.barrage.fans[0].strike==mark)
	c.player.position = mark
	c.barrage.tick(c,0.3)
	assert(c.barrage.fans.is_empty() and life.health==hp_before)
	c.barrage.launch("lightning",start,mark,8.0)
	c.barrage.tick(c,0.37)
	assert(life.health==hp_before-8)
	c.barrage.tick(c,0.3)
	assert(life.health==hp_before-8 and c.barrage.fans.is_empty())
	print("PASS lightning warning, sidestep and one hit")
	assert(Traits.roll(1,1,waves.rng)==Kind.NONE)
	var guide := world.get_node("Overlay/Guide")
	guide.show_page(2)
	life.night = true
	waves.begin(1)
	guide.perform(KEY_G)
	assert(life.day==2 and not life.night and waves.night==0)
	guide.show_page(0)
	for day in [1,3,4,8,9,20]:
		var max_count := 0
		for i in 1000:
			var mask := Traits.roll(day,2,waves.rng)
			assert(Traits.valid(mask))
			var count := 0
			for k in range(1,8):
				if mask & Traits.bit(k):
					count += 1
			max_count = maxi(max_count,count)
		assert(max_count==(1 if day<4 else 2 if day<9 else 3))
	waves.begin(20)
	waves.launched = 3
	for species in waves.Atlas.WILD+waves.Atlas.REGIONAL:
		var candidate = c._spawn("Test"+species,start,species)
		for i in 100:
			waves.empower(candidate)
			if candidate.trait_mask!=0:
				break
		assert(candidate.trait_mask!=0)
	var combo = c._spawn("Triple",start)
	var trio := Traits.bit(Kind.ELECTRIC)|Traits.bit(Kind.EMBER)|Traits.bit(Kind.CURSED)
	Traits.apply_mask(combo,trio)
	Traits.apply_mask(combo,trio)
	Traits.apply_mask(combo,Traits.bit(Kind.SWIFT))
	assert(combo.trait_mask==trio and combo.life.maximum==144)
	combo.resolve_attack(c)
	assert(c.barrage.fans.size()==2)
	waves.begin(0)
	for id in range(1,8):
		var actor = c._spawn("Night%d"%id,start+Vector2.DOWN*40*id)
		var base_speed: float = actor.stats.speed
		var hp: float = actor.life.maximum
		var power: float = actor.stats.damage
		actor.origin = "wave"
		Traits.apply_mask(actor,Traits.bit(id))
		actor.target = c.player.position
		match id:
			Kind.SWIFT:
				assert(is_equal_approx(actor.stats.speed,base_speed*1.3))
				actor.rest = 1.0
				actor.windup = 1.0
				actor.advance(0.1,c)
				assert(is_equal_approx(actor.windup,0.9) and is_equal_approx(actor.rest,0.9))
				Traits.apply_mask(actor,Traits.bit(Kind.FRENZIED))
				actor.advance(0.1,c)
				assert(is_equal_approx(actor.windup,0.7) and is_equal_approx(actor.rest,0.7))
			Kind.REGENERATING:
				actor.life.current = hp/2
				actor.advance(0.01,c)
				assert(actor.life.current>hp/2)
			Kind.FRENZIED:
				actor.rest = 1.0
				actor.advance(0.1,c)
				assert(is_equal_approx(actor.rest,0.8))
			Kind.ELECTRIC, Kind.EMBER:
				actor.resolve_attack(c)
				assert(c.barrage.fans.back().rays.size()==(1 if id==Kind.ELECTRIC else 3))
			Kind.CURSED:
				assert(actor.life.current==hp*3 and actor.stats.damage==power*2)
				assert(actor.get_node("View").scale.x==1.5 and actor.get_node("Shape").scale.x==1.5)
				actor.life.current -= 7
	var saved: Dictionary = c.snapshot()
	c.restore(saved)
	assert(c.snapshot()==saved)
	assert(c.get_node("Triple").life.maximum==144)
	assert(c.get_node("Triple/View").scale.x==1.5)
	assert(not Traits.valid(15) and not Traits.valid(128) and not Traits.valid(-1))
	var legacy: Dictionary = saved.duplicate(true)
	legacy.actors.Night7.erase("trait_mask")
	legacy.actors.Night7.trait_id = Kind.CURSED
	c.restore(legacy)
	assert(c.get_node("Night7").life.maximum==144 and c.get_node("Night7").life.current==137)
	var victim = c.get_node("Night6")
	c.strike(victim,999)
	assert(c.barrage.fans.back().rays.size()==8)
	print("PASS night traits, attacks, restore and death burst")
	quit()