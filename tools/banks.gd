extends SceneTree

func _initialize() -> void:
	var scene := preload("res://scripts/waters.gd").new()
	scene.preview = true
	scene.hide()
	scene.name = "Waters"
	scene.set_process(false)
	root.add_child(scene)
	export_banks.call_deferred()

func export_banks() -> void:
	var divides := []
	for line in preload("res://scripts/atlas.gd").DIVIDES:
		var pairs := []
		for p in line:
			pairs.append([p.x,p.y])
		divides.append(pairs)
	var borders := FileAccess.open("res://.godot/divides.json",FileAccess.WRITE)
	borders.store_string(JSON.stringify(divides))
	borders.close()
	var strips := []
	var atlas = preload("res://scripts/atlas.gd")
	for row in atlas.flood:
		for span in atlas.flood[row]:
			strips.append([span.x,row*8,span.y-span.x,8,7])
	var offset := strips.size()
	var water := root.get_node("Waters")
	for box in root.get_node("Waters").banks:
		strips.append([box.position.x,box.position.y,box.size.x,box.size.y,water.tones[strips.size()-offset] if water.slots[strips.size()-offset]<0 else 4+water.slots[strips.size()-offset]])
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
		var outline := []
		for i in 720:
			outline.append(preload("res://scripts/atlas.gd").rim(preload("res://scripts/atlas.gd").BOSSES[rooms.size()],TAU*i/720))
		rooms.append([p.x,p.y,outline])
	var floors := FileAccess.open("res://.godot/rooms.json",FileAccess.WRITE)
	floors.store_string(JSON.stringify(rooms))
	floors.close()
	quit()
