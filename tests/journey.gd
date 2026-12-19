extends SceneTree

# Two separate Godot processes exercise the actual save-and-quit menu and startup.
func _initialize() -> void:
	run.call_deferred()

func press(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or not args[1].is_valid_identifier():
		quit(1)
		return
	var world := preload("res://scenes/main.tscn").instantiate()
	var journal := world.get_node("Journal")
	journal.store.folder = "user://test-"+args[1]
	root.add_child(world)
	await process_frame
	var life = world.get_node("Session").state
	if args[0]=="write":
		press(KEY_SPACE)
		await physics_frame
		life.elapsed = 83.125
		life.bag.insert(preload("res://scripts/pack.gd").make("vine",3))
		press(KEY_F5)
		await process_frame
		press(KEY_Q)
		return
	press(KEY_1)
	var ok: bool = not paused and life.elapsed==83.125 and life.bag.total("vine")==3
	print("PASS process restart" if ok else "FAIL process restart")
	for file in journal.store.files(1):
		DirAccess.remove_absolute(journal.store.folder.path_join(file))
	DirAccess.remove_absolute(journal.store.folder)
	quit(int(not ok))
