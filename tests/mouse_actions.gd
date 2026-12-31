extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func click(g: Node2D,p: Vector2,button: MouseButton) -> void:
	var e := InputEventMouseButton.new()
	e.button_index=button
	e.pressed=true
	e.position=g.get_canvas_transform()*p
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)

func run() -> void:
	var w := preload("res://tests/fixture.gd").world()
	w.get_node("Foraging").layout_seed=407
	root.add_child(w)
	await physics_frame
	await physics_frame
	var p := w.get_node("Player")
	var f := w.get_node("Foraging")
	var g := w.get_node("Garden")
	var point: Vector2 = p.position.snapped(Vector2(40,40))+Vector2(240,0)
	var box: Node2D = g.spawn("plant_box",point,false)
	g.spawn("chest_kit",point-Vector2(40,0),false)
	await physics_frame
	click(g,point,MOUSE_BUTTON_RIGHT)
	for i in 200:
		await physics_frame
		if f.storing: break
	assert(f.storing and f.opened_chest==box.chest_id)
	f._menu("")
	click(g,point,MOUSE_BUTTON_MIDDLE)
	assert(g.moving==box)
	g.cancel()
	var pos: Vector2 = p.position
	f.spawn_drop(f.Pack.make("stick"),pos-Vector2(180,0))
	click(g,pos-Vector2(180,0),MOUSE_BUTTON_LEFT)
	for i in 180:
		await physics_frame
		if f.bag.total("stick")>0: break
	assert(f.bag.total("stick")==1)
	var build := Vector2.INF
	for y in range(-3,4):
		var candidate: Vector2 = p.position.snapped(Vector2(40,40))+Vector2(-280,y*40)
		if g.valid(candidate,"bench_kit"):
			build=candidate
			break
	assert(build.is_finite())
	f.bag.slots[1]=f.Pack.make("bench_kit")
	f.selected=1
	g.equip()
	click(g,build,MOUSE_BUTTON_LEFT)
	assert(not p.get_node("Desktop").destination.is_finite())
	click(g,build,MOUSE_BUTTON_RIGHT)
	for i in 200:
		await physics_frame
		if f.bench_position.is_finite(): break
	assert(f.bench_position==build)
	print("PASS auto pickup placement exact storage middle click")
	quit()
