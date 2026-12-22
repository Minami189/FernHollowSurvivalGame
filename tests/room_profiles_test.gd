extends SceneTree

# Run using disposable host and guest profiles. Reuse the writer's user://
# for --read after restarting the host, and another profile for --denied.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var world := preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	var net = world.get_node("Coop")
	if net.host:
		if net.relay:
			var invite: String = await net.relay.hosted
			var file := FileAccess.open("user://test_invite.txt",FileAccess.WRITE)
			file.store_string(invite)
			file.close()
		var joined := false
		for i in 1700:
			await physics_frame
			if net.roster.size()>int(net.playing_host):
				joined = true
				if args.has("--close-host") and net.frame>120:
					print("Requesting final guest save")
					net.leave(false)
					return
			if joined and net.roster.size()==int(net.playing_host):
				assert(net.f.bag.total("stick")==0)
				assert(net.save_world())
				print("PASS hosted save")
				quit()
				return
		quit(1)
		return
	for i in 600:
		await physics_frame
		if net.rejected!="" or net.ready_to_play:
			break
	if args.has("--denied"):
		print(net.rejected)
		assert(net.rejected.begins_with("Name ") and not net.ready_to_play)
		print("PASS duplicate")
		quit()
		return
	assert(net.ready_to_play)
	if args.has("--read"):
		assert(net.f.bag.total("stick")==2 and net.f.chest.total("flint")==1)
		assert(net.f.selected==3 and net.f.armor==17)
		assert(net.c.trials.levels.get("Stride")==1 and net.garden.allies.size()==1)
		assert(net.hero.has_dashed and net.journal.exploration.cover[0]==0)
		print("Restored HP ",net.c.survival.health," discoveries ",net.f.crafting.discovered)
		assert(net.c.survival.health==72 and net.f.crafting.discovered.has("stick"))
		print("PASS restored")
	else:
		assert(net.f.bag.total("stick")==0 and net.garden.allies.is_empty())
		if args.has("--write"):
			net.f.collect(net.Pack.make("stick"))
			net.f.collect(net.Pack.make("stick"))
			assert(net.f.chest.insert(net.Pack.make("flint")))
			net.f.selected = 3
			net.f.armor = 17.0
			net.c.trials.levels["Stride"] = 1
			net.c.survival.health = 72
			assert(net.garden.summon("melon"))
			net.hero.has_dashed = true
			net.journal.exploration.cover[0] = 0
			print("PASS new guest")
			for i in 210:
				await physics_frame
		else:
			print("PASS separate character")
			for i in 190:
				await physics_frame
	net.leave(false)
