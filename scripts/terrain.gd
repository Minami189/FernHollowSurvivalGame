extends Node2D

const Atlas = preload("res://scripts/atlas.gd")
const LAND = preload("res://assets/woodlands.png")

# This layer has a fixed depth, independent of the player's world Y coordinate.
func _draw() -> void:
	draw_texture_rect(LAND,Atlas.BOUNDS,false)
	landmarks()
	for p in [Vector2(847,46),Vector2(753,-128),Vector2(461,-343),Vector2(1390,-385),Vector2(1094,-934)]:
		lab_marker(p)
	var forest := get_parent()
	for key in forest.obstacles:
		var obstacle: CollisionShape2D = forest.obstacles[key]
		var tree: bool = forest.get_node("Foraging").sites[key].id=="wood"
		var p: Vector2 = forest.scenery[key].position
		if obstacle.disabled:
			if p==Vector2.ZERO:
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
		else:
			draw_set_transform(p+Vector2(-6,6),0,Vector2(42 if tree else 28,15))
			draw_circle(Vector2.ZERO,1,Color("47462d60"))


# Regional wildflower rings identify productive groves even after combat.
func landmarks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1627
	for center in Atlas.GROVES:
		var bloom: Color = [Color("ffcd56"),Color("9ef6ef"),Color("ff8650")][Atlas.region(center)]
		for i in 42:
			var spot: Vector2 = center+Vector2.RIGHT.rotated(i*TAU/42)*rng.randf_range(105,146)
			if $"../Waters".touches_water(spot,15):
				continue
			for j in 3:
				var base := (spot+Vector2(rng.randi_range(-10,10),rng.randi_range(-7,7))).round()
				draw_rect(Rect2(base,Vector2(2,9)),Color("496337"))
				draw_rect(Rect2(base+Vector2(-3,4),Vector2(6,3)),Color("748936"))
				draw_rect(Rect2(base-Vector2(3,2),Vector2(8,5)),bloom.darkened(0.34))
				draw_rect(Rect2(base-Vector2(2,4),Vector2(6,5)),bloom)
				draw_rect(Rect2(base-Vector2(1,4),Vector2(3,2)),Color("fff6cc"))
	# Worn stones lead away from the main trail to the southern ferry landing.
	for y in range(510,1390,17):
		var x := 3480+roundf(sin(y/52.0)*22)
		for side in [-1,1]:
			var point := Vector2(x+side*rng.randi_range(4,17),y+rng.randi_range(-5,5))
			if $"../Waters".touches_water(point,16):
				continue
			var width := rng.randi_range(6,14)
			draw_rect(Rect2(point,Vector2(width,6)),Color("826844"))
			draw_rect(Rect2(point-Vector2(0,2),Vector2(width,5)),Color("d4b484"))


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
