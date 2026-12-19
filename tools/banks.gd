extends SceneTree

func _initialize() -> void:
	var scene := preload("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	export_banks.call_deferred()

func export_banks() -> void:
	var strips := []
	for box in root.get_node("Forest/Waters").banks:
		strips.append([box.position.x,box.position.y,box.size.x,box.size.y])
	var file := FileAccess.open("res://.godot/banks.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(strips))
	file.close()
	var trails := []
	for route in preload("res://scripts/atlas.gd").TRAILS:
		var line := []
		for p in route:
			line.append([p.x,p.y])
		trails.append(line)
	var paths := FileAccess.open("res://.godot/trails.json",FileAccess.WRITE)
	paths.store_string(JSON.stringify(trails))
	paths.close()
	var rooms := []
	for p in preload("res://scripts/atlas.gd").LAIRS:
		rooms.append([p.x,p.y])
	var floors := FileAccess.open("res://.godot/rooms.json",FileAccess.WRITE)
	floors.store_string(JSON.stringify(rooms))
	floors.close()
	quit()
