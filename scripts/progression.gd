extends RefCounted

const Pack = preload("res://scripts/pack.gd")
const Atlas = preload("res://scripts/atlas.gd")
const Art = preload("res://scripts/hud_art.gd")
const CAMPS := [Vector2(1650,140),Vector2(1430,-1620),Vector2(4480,-2120),Vector2(7230,-1420),Atlas.ISLAND]
const NAMES := ["Survey camp","Sunken hideout","Frost shelter","Ash refuge","Lantern island"]
const LANDINGS := [Vector2(-1180,-3060),Atlas.ISLAND+Vector2(118,0)]
var state := {}

func landing(p: Vector2) -> int:
	for i in LANDINGS.size():
		if p.distance_to(LANDINGS[i])<62:
			return i
	return -1

func ferry(hero: CharacterBody2D) -> bool:
	var i := landing(hero.position)
	if i<0 or not state.has(24):
		return false
	var destination: Vector2 = LANDINGS[1-i]
	for point in [destination,destination+Vector2(0,32),destination-Vector2(0,32)]:
		if not hero.test_move(Transform2D(0,point),Vector2.RIGHT,null,0.08,true):
			hero.position = point
			hero.dash_left = 0
			hero.recoil = Vector2.ZERO
			hero.reset_physics_interpolation()
			hero.get_node("Camera").reset_smoothing()
			return true
	return false

var sites: Array = []
var status := ""

func setup(g: Node) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 417
	for center in CAMPS:
		if center==Atlas.ISLAND:
			sites.append(center)
			continue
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
	if i==4:
		c.field.spawn_drop(Pack.make("patch",2),sites[i]+Vector2.LEFT*42)
	if at==Vector2.INF:
		c.field.tell("Ferry unlocked   •   F to collect" if i==4 else "Uncommon augment   •   F to collect")
	c.attacked.emit("discover")
	c.wild.queue_redraw()
	return true

func camps(v: Node2D) -> void:
	for point in LANDINGS:
		v.draw_set_transform(point)
		for j in 5:
			v.draw_rect(Rect2(-22,-14+j*6,44,5),Color("99653e"))
		for side in [-1,1]:
			v.draw_rect(Rect2(side*20-3,-26,6,35),Color("563725"))
			v.draw_rect(Rect2(side*20-4,-29,8,9),Color("ffee81" if state.has(24) else "b48b53"))
	for i in sites.size():
		v.draw_set_transform(sites[i])
		var ink := Color("452e28")
		var cloth := Color(["d29858","9da767","9fbeca","d8794c","e8b956"][i])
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
	for point in LANDINGS:
		if exploration.known(point):
			var dock: Vector2 = ui.project(point)
			ui.draw_rect(Rect2(dock-Vector2(5,3),Vector2(10,6)),Art.INK)
			ui.draw_rect(Rect2(dock-Vector2(4,2),Vector2(8,4)),Art.SAGE if state.has(24) else Color("ffca66"))
	for i in sites.size():
		if not exploration.known(sites[i]):
			continue
		var p: Vector2 = ui.project(sites[i])
		ui.draw_colored_polygon(PackedVector2Array([p+Vector2(-7,4),p+Vector2(0,-7),p+Vector2(7,4)]),Art.SAGE if state.has(20+i) else Color("ffca66"))
