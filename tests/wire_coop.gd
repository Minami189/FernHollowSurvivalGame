extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func run() -> void:
	var scene := preload("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	var net = scene.get_node("Coop")
	for i in 600:
		await physics_frame
		if net.ready_to_play and net.roster.size()==2:
			break
	assert(net.roster.size()==2)
	var f = net.f
	var g = net.garden
	if net.host:
		var a: Vector2 = net.hero.position+Vector2(80,0)
		var box = g.spawn("plant_box",a,false)
		var post = g.spawn("post",a+Vector2(0,80),false)
		post.fuel = 0.0
		f.storage[box.chest_id].insert(net.Pack.make("glow",2))
		for i in 540:
			if post.wire_from==a and post.fuel>=119:
				break
			await physics_frame
		assert(post.wire_from==a and post.fuel>=119)
		assert(f.storage[box.chest_id].total("glow")==0)
		print("PASS host received wire and refueled post")
		for i in 180:
			if not post.wire_from.is_finite():
				break
			await physics_frame
		assert(not post.wire_from.is_finite())
		await ticks(50)
	else:
		for i in 360:
			if not g.plant_boxes.is_empty() and g.wires.points.size()>=2:
				break
			await physics_frame
		var a: Vector2 = g.plant_boxes[0].position
		var b := a+Vector2(0,80)
		f.bag.insert(net.Pack.make("light_wire",2))
		net.request_wire(a,b)
		for i in 480:
			if g.wires.points[b].wire_from==a and g.wires.points[b].fuel>=119:
				break
			await physics_frame
		assert(g.wires.points[b].wire_from==a and g.wires.points[b].fuel>=119)
		assert(f.bag.total("light_wire")==1)
		print("PASS guest connected post and received fuel")
		net.request("unplug","",b)
		for i in 120:
			if not g.wires.points[b].wire_from.is_finite():
				break
			await physics_frame
		assert(not g.wires.points[b].wire_from.is_finite())
		print("PASS guest disconnected the wire")
	quit()
