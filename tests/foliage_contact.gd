extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world()
	var f := world.get_node("Foraging")
	f.layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var hero := world.get_node("Player")
	var variants := {}
	for key in f.sites:
		var site: Dictionary = f.sites[key]
		if not world.obstacles.has(key) or site.id=="wood" or not site.pos.is_finite():
			continue
		var zone: int = f.scatter.region(site.pos)
		var row: Array = f.HABITATS[zone]
		if site.id=="stone":
			assert(world.scenery[key].texture in row.slice(2))
		else:
			assert(f.site_art[key]==row[0 if site.id=="berries" else 1])
		variants[str(zone)+site.id] = true
	assert(variants.size()==12)
	print("PASS all four habitats use local berry, grass and stone sprites")
	for key in ["vine0","berries0"]:
		var site: Dictionary = f.sites[key]
		var collider: CollisionShape2D = world.obstacles[key]
		assert(collider.position==site.pos and not collider.disabled)
		var approach := Transform2D(0,site.pos+Vector2.LEFT*35)
		assert(hero.test_move(approach,Vector2.RIGHT*35))
		if key=="vine0":
			hero.position = approach.origin
			f.brush_grass(hero)
			hero.position.x += 10
			f.brush_grass(hero)
			assert(f.grass_sway.has(key))
			f.update_grass(0.5)
			assert(not f.grass_sway.has(key))
			f.sweep_grass(hero.position,Vector2.RIGHT,"sword")
			assert(site.wait>0 and f.bag.total("vine")>=1)
		else:
			site.wait = 0.1
			f.site_changed.emit(key)
		assert(collider.disabled and not hero.test_move(approach,Vector2.RIGHT*35))
		var old: Vector2 = site.pos
		site.wait = 0.1
		f.tick(0.1)
		assert(not collider.disabled and collider.position==site.pos and site.pos!=old)
	print("PASS foliage collision, sway, harvesting and relocation")
	quit()
