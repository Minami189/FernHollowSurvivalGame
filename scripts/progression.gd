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
		# Raised ridge, a recessed open fly and a pitched side panel.
		var shade := cloth.darkened(0.29)
		var sun := cloth.lightened(0.36)
		v.draw_set_transform(sites[i],0,Vector2(2,2))
		v.draw_rect(Rect2(-24,0,49,5),Color("462e2855"))
		v.draw_rect(Rect2(-17,-1,37,4),ink)
		for row in 26:
			var y := row-24
			var half := 1+floori(row*0.46)
			var right := 12+floori(row*0.42)
			var ridge := -7+half
			v.draw_rect(Rect2(-7-half,y,right+8+half,1),ink)
			if row==0:
				continue
			v.draw_rect(Rect2(ridge,y,right-ridge,1),shade)
			v.draw_rect(Rect2(right,y,1,1),ink)
			v.draw_rect(Rect2(ridge,y,1,1),sun)
			for seam in [6,14]:
				v.draw_rect(Rect2(ridge+seam,y,1,1),cloth)
			if row%7!=0:
				v.draw_rect(Rect2(right-2,y,1,1),shade.darkened(0.22))
			v.draw_rect(Rect2(-7-half+1,y,half*2-1,1),cloth)
			v.draw_rect(Rect2(-7-half+1,y,1,1),sun)
			if row>5:
				var gap := floori((row-5)*0.34)
				v.draw_rect(Rect2(-7-gap,y,1+gap*2,1),ink)
				v.draw_rect(Rect2(-8-gap,y,1,1),sun)
				v.draw_rect(Rect2(-6+gap,y,1,1),shade)
				if row>=19:
					v.draw_rect(Rect2(-6-gap,y,2*gap-1,1),Color("784130" if row<23 else "a35938"))
		v.draw_rect(Rect2(-8,-25,22,1),ink)
		v.draw_rect(Rect2(-7,-24,20,1),sun)
		for post in [-7,12]:
			v.draw_rect(Rect2(post,-26,2,3),ink)
			v.draw_rect(Rect2(post,-26,1,2),Color("c58b54"))
		for j in 20:
			v.draw_rect(Rect2(-11-floori(j*0.72),-17+j,1,1),Color("f1d49a"))
		v.draw_rect(Rect2(-25,0,2,5),ink)
		v.draw_rect(Rect2(6,-4,13,9),ink)
		v.draw_rect(Rect2(7,-3,11,7),Color("99512e"))
		for y in [-3,0,3]:
			v.draw_rect(Rect2(7,y,11,1),Color("d99048"))
		for x in [8,16]:
			v.draw_rect(Rect2(x,-3,1,7),ink)
		if not state.has(i+20):
			v.draw_rect(Rect2(10,-9,6,9),ink)
			v.draw_rect(Rect2(11,-8,4,7),Color("ffec96"))
			v.draw_rect(Rect2(12,-6,2,4),Color("fff9d6"))
			v.draw_rect(Rect2(12,-10,2,1),ink)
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
