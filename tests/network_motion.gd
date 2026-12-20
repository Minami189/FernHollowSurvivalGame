extends SceneTree

const Motion = preload("res://scripts/remote_motion.gd")
var net: Node
var probe: Node2D
var tick := 0
var start: Vector2

func _initialize() -> void:
	run.call_deferred()

func drive() -> void:
	tick += 1
	var offset := Vector2.RIGHT.rotated(tick*0.038)*60
	net.hero.position = start+offset
	if net.host:
		probe.position = start+Vector2(140,0)+offset

func run() -> void:
	# Sample a moving actor with a missing packet and reordered updates.
	var track := Motion.new()
	var updates := 0
	for i in 126:
		if i%3==0 and i!=51:
			track.push(i,Vector2(i*2,0))
		if i==56:
			track.push(51,Vector2.ZERO)
		var previous := track.point
		var point := track.advance(1.0/60.0)
		if point.x>previous.x:
			updates += 1
		assert(point.x>=previous.x and point.x-previous.x<4)
	assert(updates>=120)
	track.push(126,Vector2(700,100))
	assert(track.point==Vector2(700,100))
	print("PASS interpolation, packet gap, reorder and teleport")
	# Simulated link: 83–133 ms one-way delay with periodic loss.
	for interval in [2,3]:
		var delayed := Motion.new()
		var moved := 0
		var peak := 0.0
		var pending := {}
		for i in 660:
			if i%interval==0 and i%48!=0:
				var delivery: int = i+5+[1,0,3,1,2,0][int(i/interval)%6]
				if not pending.has(delivery):
					pending[delivery] = []
				pending[delivery].append(i)
			for stamp in pending.get(i,[]):
				delayed.push(stamp,Vector2(2*stamp,0))
			var prior := delayed.point
			var next := delayed.advance(1.0/60.0)
			if i>=60:
				if next.x>prior.x:
					moved += 1
				peak = maxf(peak,next.x-prior.x)
		print("Simulated jitter at ",60/interval," Hz: ",moved,"/600 moving frames, largest step ",peak)
		assert(moved>=570 and peak<9)
	if not OS.get_cmdline_user_args().has("--code"):
		quit()
		return
	var scene := preload("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	net = scene.get_node("Coop")
	for i in 900:
		await physics_frame
		if net.bodies.size()>=1 and net.roster.size()==2:
			break
	assert(net.roster.size()==2)
	start = net.hero.position
	net.hero.get_node("Desktop").process_mode = Node.PROCESS_MODE_DISABLED
	if net.host:
		probe = net.c._spawn("MotionProbe",start+Vector2(140,0),"chicken")
		probe.stunned = 30
	physics_frame.connect(drive)
	for i in 45:
		await physics_frame
	if not net.host:
		probe = net.c.get_node("MotionProbe")
	var remote: Node
	for id in net.bodies:
		if id!=net.multiplayer.get_unique_id():
			remote = net.bodies[id].get_node("Avatar")
	assert(remote!=null and probe!=null)
	var last: Vector2 = remote.global_position
	var last_enemy := probe.global_position
	var count := 0
	var steps := 0
	var moves := 0
	var frames := 0
	var begin := Time.get_ticks_usec()
	while Time.get_ticks_usec()-begin<3000000:
		await RenderingServer.frame_post_draw
		if last.distance_to(remote.global_position)>0.01:
			count += 1
		if remote.walking:
			steps += 1
		if last_enemy.distance_to(probe.global_position)>0.01:
			moves += 1
		last = remote.global_position
		last_enemy = probe.global_position
		frames += 1
	var elapsed := (Time.get_ticks_usec()-begin)/1000000.0
	print("Host " if net.host else "Guest ","FPS %.1f • player motion %.1f/s • walking %.1f/s • enemy motion %.1f/s"%[frames/elapsed,count/elapsed,steps/elapsed,moves/elapsed])
	assert(count>frames*0.88 and steps>frames*0.88)
	if not net.host:
		assert(moves>frames*0.88)
	print("PASS continuous movement")
	for i in 45:
		await physics_frame
	quit()
