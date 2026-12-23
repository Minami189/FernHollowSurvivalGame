extends SceneTree

# Start a disposable test near the center of the editing viewport.
func _initialize() -> void:
	start.call_deferred()

func start() -> void:
	var forest := preload("res://scenes/main.tscn").instantiate()
	forest.play_intro = false
	forest.enable_tools = true
	forest.get_node("Foraging").layout_seed = 407
	root.add_child(forest)
	await physics_frame
	var args := OS.get_cmdline_user_args()
	if args.size()<2:
		return
	var desired := Vector2(float(args[0]),float(args[1]))
	var hero := forest.get_node("Player") as CharacterBody2D
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = hero.get_node("Body").shape
	query.collision_mask = 1
	for i in 800:
		var p := desired+Vector2.RIGHT.rotated(i*2.39996)*sqrt(i)*19
		if not preload("res://scripts/atlas.gd").BOUNDS.grow(-40).has_point(p):
			continue
		query.transform = Transform2D(0,p)
		if hero.get_world_2d().direct_space_state.intersect_shape(query,1).is_empty():
			hero.position = p
			hero.get_node("Camera").reset_smoothing()
			hero.get_node("Camera").force_update_scroll()
			print("Playtest position ",p)
			return
