extends RefCounted

const Art = preload("res://scripts/botanical_art.gd")
const Atlas = preload("res://scripts/atlas.gd")
const Guardian = preload("res://scripts/guardian.gd")

var mask: BitMap
var origin: Vector2
var pixel: Vector2
var circle := 0.0

func _init(actor: CharacterBody2D) -> void:
	var b: Guardian = actor.boss
	origin = actor.position
	if b.rolling():
		circle = b.radius()*36/42
		return
	if b.move=="breach" and b.elapsed>=0 and Guardian.diving(b.elapsed):
		circle = 33*Guardian.BODY_SCALE
		return
	Art.sprite(actor.species)
	mask = Art.silhouettes[actor.species]
	var size := Vector2(mask.get_size())
	var clock: float = actor.get_node("View").clock
	var pose := b.body_pose(actor,clock,b.elapsed)
	var foot := 7.0
	var height := size.y
	if actor.species=="stag" and Atlas.wading(actor.position):
		foot = roundf(2*sin(clock*3))
		height -= 7
	pixel = Vector2(-2*b.facing,roundf(height*pose.z)/height)*Guardian.BODY_SCALE
	origin -= Vector2(pose.x,pose.y)
	origin += Vector2(-size.x*pixel.x/2,foot*Guardian.BODY_SCALE-height*pixel.y)

func segment(start: Vector2,end: Vector2) -> Vector2:
	var steps := maxi(1,ceili(start.distance_to(end)))
	for i in steps+1:
		var point := start.lerp(end,float(i)/steps)
		if circle>0:
			if point.distance_squared_to(origin)<=circle*circle:
				return point
			continue
		var cell := Vector2i(((point-origin)/pixel).floor())
		if Rect2i(Vector2i.ZERO,mask.get_size()).has_point(cell) and mask.get_bitv(cell):
			return point
	return Vector2.INF

func melee(arena: Node2D) -> bool:
	if circle>0:
		var nearest := Geometry2D.get_closest_point_to_segment(origin,arena.player.position,arena.player.position+Vector2.RIGHT.rotated(arena.angle)*arena.reach)
		if nearest.distance_to(origin)<=circle:
			return true
		for i in 32:
			if arena.in_melee(origin+Vector2.RIGHT.rotated(i*TAU/32)*circle,1,false):
				return true
		return false
	for y in mask.get_size().y:
		for x in mask.get_size().x:
			if mask.get_bit(x,y) and arena.in_melee(origin+(Vector2(x,y)+Vector2.ONE*0.5)*pixel,1.5,false):
				return true
	return false
