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
		assert(is_equal_approx(arena.recovery,item.interval/1.3),item.id)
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
	var fire = garden.spawn("fire_kit",player.position+Vector2(48,0),false)
	fire.fuel = 0.01
	garden._physics_process(0.02)
	assert(fire.fuel==0 and not garden.shines(fire))
	player.position = Atlas.CAVE
	arena.survival.night = true
	field.session._physics_process(6.0)
	assert(arena.survival.exposure==0 and garden.illuminated(player.position))
	assert(world.get_node("Waves").banner()=="")
	print("PASS weapon rates, audio, field book, stacks, delayed drops, fires and cave")
	quit()
