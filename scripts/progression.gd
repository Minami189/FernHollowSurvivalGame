extends RefCounted

const Pack = preload("res://scripts/pack.gd")
const Atlas = preload("res://scripts/atlas.gd")
const Art = preload("res://scripts/hud_art.gd")
const CAMPS := [Vector2(280,10),Vector2(-1440,970),Vector2(2730,-720),Vector2(3380,2020)]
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

func search(c: Node) -> bool:
	var i := near(c.player.position)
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

func minimap(h: Control,c: Node) -> void:
	var origin := Vector2(72,h.size.y-211)
	var player: Vector2 = c.player.position
	var cover = c.get_node("../Journal").exploration
	h.draw_circle(origin,55,Art.INK)
	if c.dirty:
		c.update_grid()
	if not c.dirty:
		for x in range(-10,11):
			for y in range(-10,11):
				var offset := Vector2(x,y)
				if offset.length_squared()>98:
					continue
				var p := player+offset*32
				if not Atlas.BOUNDS.has_point(p) or not cover.known(p):
					continue
				var cell := Vector2i((p/c.CELL).floor())
				var blocked: bool = c.grid.is_point_solid(cell)
				h.draw_rect(Rect2(origin+offset*5-Vector2(2,2),Vector2(5,5)),Color("456566") if blocked else Color("888253"))
	for i in sites.size():
		var dp: Vector2 = sites[i]-player
		if dp.length()<300 and cover.known(sites[i]):
			h.draw_circle(origin+dp*5/32,4,Art.SAGE if state.has(20+i) else Color("ffcb70"))
	for d in c.wild.dens:
		if d.hp>0 and player.distance_to(d.pos)<300 and cover.known(d.pos):
			h.draw_circle(origin+(d.pos-player)*5/32,3,Color("fc6550"))
	var home: Vector2 = c.field.session.fire.position
	h.draw_circle(origin+((home-player)*5/32).limit_length(48),4,Color("ffad45"))
	h.draw_circle(origin,3,Color.WHITE)
	h.draw_arc(origin,53,0,TAU,48,Color("d0a361"),2)
	Art.label(h,origin+Vector2(0,68),"V   Map",Art.CREAM,13)
	var i := near(player)
	if i>=0 and not state.has(20+i):
		Art.label(h,Vector2(h.size.x/2,h.size.y-98),"F   Search "+NAMES[i],Color("ffe28e"),16)
