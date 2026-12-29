extends SceneTree

# Run once with --host and once with --join 127.0.0.1 using separate profiles.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world = preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	var net = world.get_node("Coop")
	for frame in 900:
		await physics_frame
		if net.ready_to_play and net.roster.size()==2:
			break
	if net.roster.size()!=2:
		quit(1)
		return
	var f = net.f
	var start := Vector2(800,480)
	net.hero.position = start
	if net.host:
		for i in 3:
			var key := "vine"+str(i)
			f.sites[key].pos = start+Vector2(75,(i-1)*40)
			f.sites[key].wait = 0.0
			f.site_changed.emit(key)
	else:
		f.bag.slots[0] = f.Pack.make("sword")
		f.selected = 0
	for frame in 55:
		await physics_frame
	if not net.host:
		net.hero.aim = Vector2.RIGHT
		net.c.attack()
	for frame in 65:
		await physics_frame
	var synced: bool = f.sites.vine0.wait>0 and f.sites.vine1.wait>0 and f.sites.vine2.wait>0
	var ok: bool = synced and f.bag.total("vine")==(0 if net.host else 3)
	print("PASS " if ok else "FAIL ","sword sweep host=",net.host," synced=",synced," fiber=",f.bag.total("vine"))
	if net.host:
		for frame in 30:
			await physics_frame
	quit(0 if ok else 1)
