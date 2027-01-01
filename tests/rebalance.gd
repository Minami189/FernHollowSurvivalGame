extends SceneTree

const Pack = preload("res://scripts/pack.gd")
const Atlas = Pack.Atlas

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world()
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var arena = world.get_node("Combat")
	var garden = arena.garden
	var field = arena.field
	var player = arena.player
	var ui = world.get_node("Overlay/PackUI")
	var voices = world.get_node("Effects").voices
	assert(voices.blizzard.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD)
	assert(voices.blizzard.stream.loop_end>10*voices.blizzard.stream.mix_rate)
	assert(voices.frost.stream.get_length()>0.1 and voices.wolf_rage.stream.get_length()>=1.49)
	for species in Atlas.BOSSES:
		assert(arena.get_node(species).life.maximum==Atlas.FAUNA[species][3]*4.5)
	arena.trials.levels = {"Tempo":1,"Frenzy":1}
	for item in Pack.CATALOG.values():
		if item.damage<=0:
			continue
		field.bag.slots[0] = Pack.make(item.id)
		arena.recovery = 0
		arena.attack()
		assert(is_equal_approx(arena.recovery,0.5 if item.id=="flare_gun" else item.interval/1.15),item.id)
	assert(Pack.CATALOG.thorn.damage==10)
	for id in ["wood","vine","flint","stone","stick"]:
		assert(Pack.CATALOG[id].stack_limit==32)
	for i in [0,9]:
		field.opened = i>0
		field.bag.slots[i] = Pack.make("vine",32)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = ui.box(i,false).get_center()
		click.pressed = true
		ui._input(click)
		click.pressed = false
		click.position = Vector2(5,5)
		ui._input(click)
		assert(field.bag.slots[i].is_empty() and field.drops.values().back().item.count==32)
		field.drops.clear()
	field.opened = false
	var book = preload("res://scripts/field_book.gd").new()
	var row := ["ally_balm","Deconstructor",{"leech_sac":3,"nectar":5},false]
	assert(not book.revealed_recipe(row,{"nectar":true}))
	assert(book.revealed_recipe(row,{"nectar":true,"leech_sac":true}))
	for r in field.crafting.RECIPES:
		if r.output=="ally_balm":
			assert(r.costs==row[2])
	for success in [true,false]:
		var plant = garden.spawn("balm",player.position+Vector2(45,0),true)
		garden.damage(plant,1000)
		assert(plant not in garden.plants and garden.wilting.size()==1)
		garden.wilting[0].drop = success
		garden.tick_wilting(2.99)
		assert(field.drops.is_empty() and garden.wilting[0].left>0)
		var journal = world.get_node("Journal")
		assert(journal.check.valid(journal.snapshot()))
		garden.tick_wilting(0.4)
		assert(garden.wilting.is_empty() and field.drops.size()==int(success))
		if success:
			assert(field.pickup(field.drops.keys()[0]) and field.bag.total("balm")==1)
	var life = arena.survival
	var old_time = [life.day,life.night,life.elapsed]
	life.night = true
	life.elapsed = life.duration()-12.0
	for id in Atlas.FLORA:
		var pet = garden.add_pet(id,player.position+Vector2(30,0))
		var point: Vector2 = pet.position
		garden.hit_ally(pet,10000)
		garden.hit_ally(pet,10000)
		assert(pet not in garden.allies and field.drops.size()==1)
		var key = field.drops.keys()[0]
		assert(field.drops[key].pos==point and field.drops[key].item.pet_ready_at==0.0)
		assert(field.pickup(key))
		var index = field.bag.slots.find_custom(func(s): return s.has("pet_ready_at"))
		assert(index>=0 and not garden.summon(id,field.bag.slots[index]))
		var stack = field.bag.take(index,1)
		assert(field.pet_recovery(stack)==600 and world.get_node("Journal").check.item(stack))
		assert(field.chest.insert(stack))
		life.day += 1
		life.night = false
		life.elapsed = 0.0
		stack = field.chest.take(field.chest.slots.find_custom(func(s): return s.has("pet_ready_at")),1)
		assert(field.pet_recovery(stack)==588)
		field.spawn_drop(stack,point)
		assert(field.pickup(field.drops.keys()[0]))
		stack = field.bag.take(index,1)
		assert(field.pet_recovery(stack)==588)
		life.night = true
		life.elapsed = life.duration()-13.0
		assert(not garden.summon(id,stack))
		life.elapsed += 1.0
		assert(garden.summon(id,stack))
		var revived = garden.allies.pop_back()
		assert(revived.hp==revived.maximum)
		revived.free()
	life.day = old_time[0]
	life.night = old_time[1]
	life.elapsed = old_time[2]
	print("PASS guaranteed pet drops, chest, re-pickup and full cycle recovery")
	var fire = garden.spawn("fire_kit",player.position+Vector2(48,0),false)
	fire.fuel = 0.01
	garden._physics_process(0.02)
	assert(fire.fuel==0 and not garden.shines(fire))
	player.position = Atlas.CAVE
	arena.survival.night = true
	field.session._physics_process(6.0)
	assert(arena.survival.exposure==0 and garden.illuminated(player.position))
	assert(world.get_node("Waves").banner()=="")
	field.drops.clear()
	for id in Atlas.FLORA:
		var crop = garden.spawn(id,Vector2(640,480),false)
		garden.produce(crop,119.0)
		assert(field.drops.is_empty())
		garden.produce(crop,1.0)
		var drop = field.drops.values().back()
		assert(drop.item.id==Atlas.FLORA[id][1] and drop.item.count==1)
		assert(drop.pos==crop.position+Vector2.DOWN*28)
		field.drops.clear()
		garden.remove(crop)
	var wild = garden.spawn("balm",Vector2(680,480),true)
	garden.produce(wild,120.0)
	garden.produce(fire,120.0)
	assert(field.drops.is_empty())
	var rose = garden.spawn("balm",Vector2(640,480),false)
	garden.produce(rose,90.0)
	var journal = world.get_node("Journal")
	assert(journal.check.valid(journal.snapshot()))
	var records = garden.snapshot()
	garden.restore(records)
	var restored = garden.plants.back()
	assert(restored.production_left==30.0)
	garden.produce(restored,150.0)
	assert(field.drops.size()==1 and field.drops.values()[0].item.count==2)
	field.player.position = restored.position+Vector2.DOWN*32
	var product: String = Atlas.FLORA.balm[1]
	var before_harvest: int = field.bag.total(product)
	field.harvest_drop("glow",field.player.position+Vector2.RIGHT*14)
	var before_glow: int = field.bag.total("glow")
	field.collect_nearest()
	assert(field.drops.is_empty() and field.bag.total(product)==before_harvest+2 and field.bag.total("glow")==before_glow+1)
	records.back().resize(11) # Before production timers and decay deadlines.
	garden.restore(records)
	assert(garden.plants.back().production_left==120.0)
	print("PASS planted ally production, exclusions, save timers and legacy rows")
	print("PASS weapon rates, audio, field book, stacks, delayed drops, fires and cave")
	quit()
