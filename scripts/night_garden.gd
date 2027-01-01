extends RefCounted

# Only the host decides whether buds survive. Replicas recreate temporary
# collision locally from the same world points as the warning.
var walls := {}
var budding := false

func reset() -> void:
	for wall in walls.values():
		if is_instance_valid(wall):
			wall.collision_layer = 0
			wall.queue_free()
	walls.clear()

func tick(arena: Node2D,delta: float) -> void:
	var authority: bool = arena.coop==null or arena.coop.host
	var live := {}
	arena.player.pollen = false
	budding = false
	for actor in arena.enemies:
		if actor.special.is_empty() or actor.origin=="retreat":
			continue
		var d: Dictionary = actor.special
		if not d.has("left") or d.left<=0:
			continue
		var before: float = d.left
		if authority:
			d.left = maxf(0,before-delta)
		if actor.species=="lantern_moth":
			if d.left>0 and arena.player.position.distance_to(d.patch)<=65:
				arena.player.pollen = true
			continue
		if d.left<=0:
			d.buds.clear()
			continue
		if d.left>4:
			budding = true
			continue
		var axis := Vector2.DOWN if d.vertical else Vector2.RIGHT
		for point in d.buds.duplicate():
			if before>4 and authority:
				var blocked: bool = not arena.clear_path(point-axis*59,point+axis*59)
				var players: Array = arena.coop.live_players() if arena.coop!=null else [arena.player]
				for player in players:
					var nearest := Geometry2D.get_closest_point_to_segment(player.position,point-axis*59,point+axis*59)
					if nearest.distance_to(player.position)<28:
						blocked = true
				if blocked:
					d.buds.erase(point)
					continue
			live[point] = true
			if not walls.has(point):
				var wall := StaticBody2D.new()
				var shape := CollisionShape2D.new()
				var rect := RectangleShape2D.new()
				rect.size = Vector2(12,118) if d.vertical else Vector2(118,12)
				shape.shape = rect
				wall.position = point
				wall.add_child(shape)
				arena.add_child(wall)
				walls[point] = wall
	for point in walls.keys():
		if not live.has(point):
			walls[point].collision_layer = 0
			walls[point].queue_free()
			walls.erase(point)

func cut(arena: Node2D,point: Vector2) -> void:
	if arena.coop!=null and not arena.coop.host:
		arena.coop.request("bud","",point,1)
		return
	for foe in arena.enemies:
		if foe.species=="gardener" and foe.special.left>4 and point in foe.special.buds:
			foe.special.buds.erase(point)
			arena.get_node("../Effects").world_sound("burr_snap",point)

func sweep(arena: Node2D) -> void:
	for foe in arena.enemies:
		if foe.species=="gardener" and foe.special.left>4:
			for point in foe.special.buds.duplicate():
				if arena.in_melee(point,14) and arena.clear_path(arena.player.position,point):
					cut(arena,point)

func shot(arena: Node2D,a: Vector2,b: Vector2) -> bool:
	if not budding:
		return false
	for foe in arena.enemies:
		if foe.species=="gardener" and foe.special.left>4:
			for point in foe.special.buds:
				if Geometry2D.get_closest_point_to_segment(point,a,b).distance_to(point)<15:
					cut(arena,point)
					return true
	return false
