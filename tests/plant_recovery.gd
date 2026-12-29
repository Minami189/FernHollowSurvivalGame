extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world = preload("res://tests/fixture.gd").world()
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	var garden = world.get_node("Garden")
	var journal = world.get_node("Journal")
	var life = garden.session.state
	var point = garden.player.position+Vector2.RIGHT*60
	var plant = garden.spawn("loom",point,false)
	var pet = garden.add_pet("melon",point)
	garden.damage(plant,12)
	garden.hit_ally(pet,12)
	var hp = plant.hp
	var pet_hp = pet.hp
	garden._physics_process(4.0)
	assert(plant.hp==hp and pet.hp==pet_hp)
	var saved = journal.snapshot()
	assert(journal.check.valid(saved))
	journal.restore(saved)
	plant = garden.plants.back()
	pet = garden.allies[0]
	garden._physics_process(1.0)
	assert(plant.hp==hp and pet.hp==pet_hp)
	garden._physics_process(0.5)
	assert(plant.hp==hp+0.5 and pet.hp==pet_hp+0.5)
	life.night = true
	life.fuel = 0
	garden._physics_process(6.0)
	assert(plant.hp==hp+0.5 and pet.hp==pet_hp+0.5)
	life.night = false
	garden.release(plant)
	garden._physics_process(1.0)
	assert(plant.hp==hp+0.5 and pet.hp==pet_hp+1.5)
	print("PASS five-second recovery, save/load, darkness and independent combat timers")
	quit()
