extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world = preload("res://tests/fixture.gd").world()
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	var w = world.get_node("Wilderness")
	var journal = world.get_node("Journal")
	var field = w.arena.field
	var life = w.session.state
	for kind in ["chest_kit","melon","fire_kit","bench_kit"]:
		var pos = w.random_site(400)
		w.garden.spawn(kind,pos,false)
		assert(field.scatter.protected(field,pos+Vector2(640,640)))
	assert(w.daily_giants(100)==2)
	var previous := 0
	for day in range(5,12):
		life.day = day
		life.night = false
		for i in 3:
			w.spawn_pioneers()
		var arrivals := 0 if day==5 else 1 if day<8 else 2
		var actors = w.arena.enemies.filter(func(a): return a.origin=="pioneer")
		assert(actors.size()==previous+arrivals)
		previous = actors.size()
		for a in actors:
			assert(a.giant and a.species in w.Atlas.WILD and not field.scatter.protected(field,a.position))
		print("PASS day ",day," additions ",arrivals)
		if day!=6:
			continue
		var actor = actors[0]
		var name = str(actor.name)
		life.night = true
		for i in 10:
			w.Den.tick(w)
		var id: int = actor.den_id
		assert(id>=0 and w.dens[id].born==day and w.dens[id].species==actor.species)
		assert(not field.scatter.protected(field,w.dens[id].pos))
		var save = journal.snapshot()
		assert(journal.check.valid(save))
		journal.restore(save)
		actor = w.arena.get_node(name)
		var count = w.dens.size()
		w.spawn_pioneers()
		w.Den.tick(w)
		assert(w.dens.size()==count and actor.den_id==id and w.giants_spawned==1)
		life.day += 1
		actor.position = w.random_site(500)
		for i in 12:
			w.Den.expand(w,actor,life.day)
		assert(w.dens.size()==count+1 and w.dens.back().species==actor.species)
		print("PASS repeat settlement and same-night reload")
	var site: Dictionary = w.Den.bank(w,Vector2(-2000,-4000),320)
	assert(not site.is_empty())
	var wall = w.garden.spawn("stone_wall",site.shore,false)
	var alternate: Dictionary = w.Den.bank(w,site.pos,320)
	assert(not alternate.is_empty() and alternate.shore!=site.shore)
	w.garden.remove(wall)
	assert(w.Den.bank(w,site.pos,320)==site)
	print("PASS leech founders respect live construction on cached shores")
	print("PASS daily giants")
	quit()
