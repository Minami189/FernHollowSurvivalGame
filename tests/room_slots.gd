extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var scene := preload("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	var j := scene.get_node("Journal")
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args.has("--rooms"):
		assert(j.startup and j.room_page and j.panel.visible)
		assert(j.room_codes.get(2)=="testroom")
		assert(j.room_labels[0]=="New world" and j.room_labels[2]=="New world")
		assert(j.store.files(2).is_empty())
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://Worlds.png")
		print("PASS multiplayer menu and slot isolation")
	else:
		var net := scene.get_node("Coop")
		assert(net.playing_host and net.ready_to_play and net.room_slot==2)
		if args.has("--resume-test"):
			assert(net.f.bag.total("stick")==5)
			assert(net.c.survival.elapsed>90)
			assert(net.checkpoint.life.elapsed<1)
			assert(net.roster.has(1))
			print("PASS host restored with separate dawn checkpoint")
		else:
			net.f.collect(net.Pack.make("stick",5))
			net.c.survival.elapsed = 91
			net.menu.toggle()
			net.menu.select("save")
			assert(net.menu.notice=="World saved")
			net.menu.received(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),"203.0.113.9".to_ascii_buffer())
			assert(net.menu.public_ip=="203.0.113.9")
			net.menu.received(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),"bad".to_ascii_buffer())
			assert(net.menu.notice.begins_with("Lookup failed"))
			print("PASS manual host save")
			net.menu.select("quit")
			return
	quit()
