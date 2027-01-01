extends Node2D

const Atlas = preload("res://scripts/atlas.gd")
func _ready() -> void:
	if DisplayServer.get_name()=="headless":
		return
	for y in 4:
		for x in 4:
			var tile := Sprite2D.new()
			tile.texture = load("res://assets/land_%d_%d.png" % [y,x])
			tile.position = Atlas.BOUNDS.position+Vector2(x,y)*3600
			tile.scale = Vector2.ONE*2
			tile.centered = false
			tile.z_index = -1
			tile.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			tile.material = get_parent().still_art
			add_child(tile)

# This layer has a fixed depth, independent of the player's world Y coordinate.
func _draw() -> void:
	for i in $"../Waters".fords.size():
		var ford: Vector2 = $"../Waters".fords[i]
		var sign := ford+Vector2(173,-66)
		for j in 12:
			if not $"../Waters".touches_water(sign,17):
				break
			sign.x += 24
		waymark(sign,i)
	waymark(Vector2(2390,-915),3)
	waymark(Vector2(2490,-315),4)
	landmarks()
	for p in [Vector2(1020,100),Vector2(1430,-90),Vector2(1710,-470),Vector2(2050,-670)]:
		lab_marker(p)
	var forest := get_parent()
	for key in forest.get_node("Foraging").view_sites():
		if not forest.scenery.has(key):
			continue
		var obstacle: CollisionShape2D = forest.obstacles[key]
		var tree: bool = forest.get_node("Foraging").sites[key].id=="wood"
		var p: Vector2 = forest.scenery[key].position
		if tree and hash(key)%3==0:
			draw_set_transform(Vector2.ZERO)
			woodland_flowers(p,hash(key))
		if obstacle.disabled:
			if p==Vector2.ZERO or forest.get_node("Foraging").sites[key].get("cleared",false):
				continue
			draw_set_transform(p,0,Vector2(2,2))
			if tree:
				draw_rect(Rect2(-7,-3,14,8),Color("603d2e"))
				draw_rect(Rect2(-5,-4,10,5),Color("ca8650"))
				draw_rect(Rect2(-4,-4,8,3),Color("f3c483"))
				draw_rect(Rect2(-2,-3,4,1),Color("b47943"))
			else:
				for i in 4:
					draw_rect(Rect2(-8+i*5,(i%2)*4,3,2),Color("85765b"))
		elif Atlas.wading(p):
			draw_set_transform(p)
			Atlas.waterline(self,25)
		else:
			draw_set_transform(p+Vector2(-4,2 if tree else 6),0,Vector2(29,9) if tree else Vector2(28,15))
			draw_circle(Vector2.ZERO,1,Color("47462d60"))


# Baked into the existing chunk draw list. No per-flower physics or updates.
func woodland_flowers(p: Vector2, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var center := p+Vector2(rng.randf_range(26,48)*(-1 if seed_value%2 else 1),rng.randf_range(14,32))
	if Atlas.trail_distance(center)<44 or $"../Waters".touches_water(center,20):
		return
	var region := Atlas.region(center)
	var petals: Color = [Color("fff3c0"),Color("a1f2ff"),Color("ff8141")][region]
	if center.x<Atlas.bank(0,center.y):
		petals = Color("f3a6cd")
	elif region==0 and seed_value%5==0:
		petals = Color("fec468")
	for i in rng.randi_range(2,5):
		var foot := (center+Vector2(rng.randf_range(-15,15),rng.randf_range(-7,7))).snapped(Vector2(2,2))
		var tip := foot-Vector2(0,2*rng.randi_range(3,6))
		draw_rect(Rect2(tip,Vector2(2,foot.y-tip.y)),Color("46522c"))
		draw_rect(Rect2(foot-Vector2(4,4),Vector2(4,2)),Color("6a8239"))
		draw_rect(Rect2(foot+Vector2(2,-6),Vector2(4,2)),Color("96ac46"))
		draw_rect(Rect2(tip-Vector2(2,0),Vector2(6,4)),petals.darkened(0.42))
		draw_rect(Rect2(tip-Vector2(0,2),Vector2(2,6)),petals)
		draw_rect(Rect2(tip-Vector2(2,0),Vector2(6,2)),petals)
		draw_rect(Rect2(tip,Vector2(2,2)),Color("d78528"))


# Regional wildflower rings identify productive groves even after combat.
func landmarks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1627
	for center in Atlas.GROVES:
		if not get_parent().editing and not $"../Foraging".chunks.view.grow(1).has_point($"../Foraging".chunks.cell(center)):
			continue
		rng.seed = hash(center)
		var bloom: Color = [Color("ffcd56"),Color("9ef6ef"),Color("ff8650")][Atlas.region(center)]
		for i in 42:
			var spot: Vector2 = center+Vector2.RIGHT.rotated(i*TAU/42)*rng.randf_range(105,146)
			if $"../Waters".touches_water(spot,15):
				continue
			for j in 3:
				var base := (spot+Vector2(rng.randi_range(-10,10),rng.randi_range(-7,7))).snapped(Vector2.ONE*2)
				draw_rect(Rect2(base,Vector2(2,10)),Color("496337"))
				draw_rect(Rect2(base+Vector2(-2,4),Vector2(6,4)),Color("748936"))
				draw_rect(Rect2(base-Vector2(4,2),Vector2(8,6)),bloom.darkened(0.34))
				draw_rect(Rect2(base-Vector2(2,4),Vector2(6,6)),bloom)
				draw_rect(Rect2(base-Vector2(2,4),Vector2(4,2)),Color("fff6cc"))

# The white flask recurs on both branches of the abandoned survey trail.
func lab_marker(point: Vector2) -> void:
	draw_set_transform(point,0,Vector2(2,2))
	draw_rect(Rect2(-7,0,15,3),Color("503d2d66"))
	draw_rect(Rect2(-2,-17,4,18),Color("593b2e"))
	draw_rect(Rect2(-1,-11,1,10),Color("bb8250"))
	draw_rect(Rect2(-7,-21,14,13),Color("603d29"))
	draw_rect(Rect2(-6,-20,12,11),Color("265853"))
	draw_rect(Rect2(-3,-19,6,1),Color("f3e5b8"))
	draw_rect(Rect2(-2,-18,4,4),Color("f3e5b8"))
	draw_rect(Rect2(-4,-14,8,4),Color("f3e5b8"))
	draw_rect(Rect2(-3,-13,6,2),Color("55c797"))
	draw_set_transform(Vector2.ZERO)


func waymark(at: Vector2,kind: int) -> void:
	draw_set_transform(at,0,Vector2(2,2))
	var ink := Color("50332a")
	draw_rect(Rect2(-2,-19,4,20),ink)
	draw_rect(Rect2(-1,-15,2,14),Color("b47b44"))
	var side := -1 if kind<3 else 1
	var face: Color = [Color("4b7961"),Color("9e4833"),Color("9e4833"),Color("437e99"),Color("b05632")][kind]
	for y in range(-6,7):
		var tip := 6-absi(y)
		draw_rect(Rect2(-9-mini(side,0)*-tip,y-21,19+tip,1),ink)
		if absi(y)<5:
			draw_rect(Rect2(-7+(side*tip if side<0 else 0),y-21,15+tip,1),face)
	var light := Color("ffe8ac")
	if kind==0:
		for x in [-4,0,4]:
			draw_rect(Rect2(x-1,-21-absf(x)*0.5,3,2),light)
	elif kind<3:
		draw_rect(Rect2(-1,-25,2,5),light)
		draw_rect(Rect2(-1,-19,2,2),light)
	elif kind==3:
		for i in 3:
			var ray := Vector2.RIGHT.rotated(i*PI/3)*4
			draw_line(Vector2(0,-21)-ray,Vector2(0,-21)+ray,light,1)
	else:
		for i in 5:
			draw_rect(Rect2(-i,-24+i*1.4,1+2*i,2),light)
	draw_set_transform(Vector2.ZERO)
