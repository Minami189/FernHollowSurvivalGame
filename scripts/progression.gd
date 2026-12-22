extends RefCounted

const Pack = preload("res://scripts/pack.gd")
const Atlas = preload("res://scripts/atlas.gd")
const Art = preload("res://scripts/hud_art.gd")
const CAMPS := [Vector2(1650,140),Vector2(1430,-1620),Vector2(4480,-2120),Vector2(7230,-1420)]
const NAMES := ["Survey camp","Sunken hideout","Frost shelter","Ash refuge"]
var state := {}
var sites: Array = []
var status := ""

func setup(g: Node) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 417
	for center in CAMPS:
		var spot: Vector2 = g.find_space(center,140,rng,true)
		if not spot.is_finite():
			spot = g.find_space(center,320,rng)
		sites.append(spot if spot.is_finite() else center)

func near(p: Vector2) -> int:
	for i in sites.size():
		if p.distance_to(sites[i])<80:
			return i
	return -1

func search(c: Node,at := Vector2.INF) -> bool:
	var i := near(at if at.is_finite() else c.player.position)
	if i<0 or state.has(20+i):
		return false
	state[20+i] = 1
	c.trials.roll(1)
	c.trials.drop(sites[i]+Vector2.DOWN*26)
	c.field.tell("Uncommon augment   •   F to collect")
	c.attacked.emit("discover")
	c.wild.queue_redraw()
	return true

func camps(v: Node2D) -> void:
	for i in sites.size():
		v.draw_set_transform(sites[i])
		var ink := Color("452e28")
		var cloth := Color(["d29858","9da767","9fbeca","d8794c"][i])
		v.draw_rect(Rect2(-44,1,89,10),Color("41292366"))
		for row in 13:
			var span := 4+row*2
			v.draw_rect(Rect2(-span,-48+row*4,span*2+20,5),ink)
			v.draw_rect(Rect2(3,-47+row*4,span+15,4),cloth.darkened(0.25))
			v.draw_rect(Rect2(-span+2,-47+row*4,span-2,4),cloth)
			if row>5:
				v.draw_rect(Rect2(-row,-47+row*4,row+3,4),ink)
		v.draw_rect(Rect2(-40,-21,6,30),ink)
		v.draw_rect(Rect2(-43,-27,13,11),Color("ffc977"))
		v.draw_rect(Rect2(13,-12,25,18),ink)
		v.draw_rect(Rect2(15,-10,21,14),Color("a3633e"))
		if not state.has(i+20):
			v.draw_rect(Rect2(19,-17,14,17),Color("ffedaa"))
			v.draw_rect(Rect2(22,-14,8,3),ink)
			v.draw_rect(Rect2(22,-9,5,2),ink)
	v.draw_set_transform(Vector2.ZERO)

func markers(ui: Control,exploration: RefCounted) -> void:
	for i in sites.size():
		if not exploration.known(sites[i]):
			continue
		var p: Vector2 = ui.project(sites[i])
		ui.draw_colored_polygon(PackedVector2Array([p+Vector2(-7,4),p+Vector2(0,-7),p+Vector2(7,4)]),Art.SAGE if state.has(20+i) else Color("ffca66"))
