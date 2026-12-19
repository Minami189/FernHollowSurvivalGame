extends RefCounted

const Pack = preload("res://scripts/pack.gd")

# Isolate existing gear-dependent scenarios from the live empty-start run.
static func world(equipped := false) -> Node2D:
	var scene := preload("res://scenes/main.tscn").instantiate()
	scene.play_intro = false
	scene.enable_tools = true
	if equipped:
		var bag: Pack = scene.get_node("Session").state.bag
		for id in ["axe","pick","wood","berries","caster","thorn"]:
			bag.insert(Pack.make(id,{"wood":6,"berries":2}.get(id,1)))
	return scene
