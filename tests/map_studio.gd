extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var ui := preload("res://tools/studio_ui.gd").new()
	ui.draft_path = "res://.godot/studio_test.map"
	root.add_child(ui)
	ui.action("back")
	ui.action("fit")
	var m := ui.model
	assert(m.problem()=="",m.problem())
	var count: int = m.data.POOLS.size()
	ui.action("POOLS")
	var p := ui.screen(Vector2(3600,1480))
	ui.begin(p)
	ui.motion(ui.screen(Vector2(3740,1560)),Vector2.ONE)
	ui.finish(p)
	assert(m.data.POOLS.size()==count+1 and m.water.touches_water(Vector2(3600,1480)))
	ui.action("undo")
	assert(m.data.POOLS.size()==count and not m.water.touches_water(Vector2(3600,1480)))
	ui.action("redo")
	assert(m.data.POOLS.size()==count+1)
	ui.store_map("res://.godot/test_reload.map")
	ui.action("back")
	ui.load_map("res://.godot/test_reload.map")
	assert(m.data.POOLS.size()==count+1)
	assert(m.problem()=="",m.problem())
	print("PASS pond draw, undo, redo, save and reload")
	for key in ["RIDGES","TRAILS"]:
		ui.action(key)
		var length: int = m.data[key].size()
		ui.begin(ui.screen(Vector2(7140,1280)))
		ui.motion(ui.screen(Vector2(7430,1360)),Vector2.ONE)
		ui.finish(ui.screen(Vector2(7630,1500)))
		assert(m.data[key].size()==length+1)
		ui.action("undo")
		assert(m.data[key].size()==length)
	m.pick("LAIRS",0)
	m.checkpoint()
	m.move_to(Vector2(560,-2500))
	assert(m.data.TRAILS[1][-1]==m.data.LAIRS[0])
	ui.action("undo")
	print("PASS ridge, trail and landmark links")
	ui.action("back")
	ui.action("RIVER")
	ui.begin(ui.screen(Vector2(3400,1460)))
	ui.motion(ui.screen(Vector2(4000,1460)),Vector2.ONE)
	ui.finish(ui.screen(Vector2(4000,1460)))
	assert(m.water.touches_water(Vector2(3700,1460)))
	ui.action("DRY")
	ui.begin(ui.screen(Vector2(3820,1460)))
	ui.finish(ui.screen(Vector2(3820,1460)))
	assert(not m.water.touches_water(Vector2(3820,1460)))
	assert(m.water.touches_water(Vector2(3500,1460)))
	var k := 0
	for key in ["wood","stone","vine","berries","stick","flint","crag"]:
		ui.action(key)
		var pos := ui.screen(Vector2(6880+k*140,1420))
		ui.begin(pos)
		ui.finish(pos)
		assert(m.data.OBJECTS.size()==k+1)
		k += 1
	var scene := ui.live.scene
	assert(scene.obstacles["placed_0"].position==Vector2(6880,1420))
	assert(scene.get_node("Foraging").sites["placed_4"].id=="stick")
	assert(scene.highlands.rocks.has(Vector2(7720,1420)))
	print("PASS river paint, land erase, resource placement and colliders")
	if OS.get_cmdline_user_args().has("--stage"):
		ui.start_job("check")
		assert(ui.worker>0,ui.notice)
		while ui.worker>0:
			await create_timer(0.4).timeout
		assert(ui.notice.begins_with("Done"),ui.notice)
		print("PASS test project generated")
	quit()
