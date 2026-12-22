extends SceneTree

# Use one playing host and two guests with isolated profiles. The middle
# seed targets guest 1. A side seed should hit guest 2 farther downrange.
const ORIGIN := Vector2(740,480)
const SPOTS := [Vector2(990,480),Vector2(890,480),Vector2(965,552)]

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var scene := preload("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	var net = scene.get_node("Coop")
	if net.host and net.relay:
		var value: String = await net.relay.hosted
		var file := FileAccess.open("user://test_invite.txt",FileAccess.WRITE)
		file.store_string(value)
		file.close()
	for i in 1300:
		await physics_frame
		if net.roster.size()==3 and net.ready_to_play:
			break
	assert(net.roster.size()==3)
	var slot: int = net.roster[net.multiplayer.get_unique_id()].color
	net.hero.position = SPOTS[slot]
	net.hero.get_node("Camera").reset_smoothing()
	var arena = net.c
	var source: Node2D
	var saw := {}
	var warned := false
	var received := false
	for i in (490 if net.host else 440):
		await physics_frame
		if net.host:
			if i==70:
				source = net.garden.spawn("melon",ORIGIN,true)
			if i==125:
				source.cooldown = 20.0
			if i in [190,225,260]:
				arena.barrage.launch({190:"balm",225:"quiller",260:"frost_maw"}[i],ORIGIN,ORIGIN+Vector2.LEFT,9.0)
		for plant in net.garden.plants:
			if plant.position==ORIGIN and plant.warning>0 and not plant.in_flight():
				warned = true
				assert(plant.aim.distance_to(SPOTS[1])<1)
		for fan in arena.barrage.fans:
			if fan.origin!=ORIGIN:
				continue
			if fan.kind=="melon" and fan.distance<110:
				assert(Vector2.RIGHT in fan.rays)
				if fan.distance>62 and not saw.has("melon") and DisplayServer.get_name()!="headless":
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png("user://Seeds.png")
			if fan.distance>62 or fan.kind!="melon":
				saw[fan.kind] = true
		if arena.survival.health<100 and not received:
			assert(saw.has("melon"))
			received = true
		if i==180:
			print("slot ",slot," HP ",arena.survival.health," saw warning ",warned," saw seeds ",saw.has("melon"))
			assert(arena.survival.health==(100 if slot==0 else 91))
	print("visible ",saw)
	assert(warned and saw.size()==4)
	assert(arena.barrage.fans.is_empty())
	print("PASS shared shots, crossfire and cleanup")
	quit()
