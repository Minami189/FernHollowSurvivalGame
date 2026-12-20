extends RefCounted

const Pack = preload("res://scripts/pack.gd")
const Atlas = preload("res://scripts/atlas.gd")
const Art = preload("res://scripts/hud_art.gd")
const CAMPS := [Vector2(280,10),Vector2(-1440,970),Vector2(2730,-720),Vector2(3380,2020)]
const NAMES := ["Survey camp","Sunken hideout","Frost shelter","Ash refuge"]
# Title, station, costs per rank, blueprint index, effect per rank, limit
const PLANS := [
	["Temper held weapon","Workbench",{"flint":2,"stone":1},-1,2,3],
	["Reinforce worn armor","Workbench",{"shell":1,"vine":2},-1,5,3],
	["Molt • armor mutation","Deconstructor",{"silk":2},-1,50,1],
	["Rush • armor mutation","Deconstructor",{"sap":2},-1,12,1],
	["Mobile vitality","Deconstructor",{"nectar":1,"husk":1},-1,15,3],
	["Root vitality","Deconstructor",{"shell":1,"wood":2},-1,20,3],
	["Bank the hearth","Fire",{"stone":3,"wood":2},-1,20,3],
	["Trail charm","Workbench",{"wing":1,"vine":2},0,8,1],
	["Marsh charm","Workbench",{"leech_sac":1,"glow":1},1,25,1],
	["Rime charm","Workbench",{"frost_eye":1,"cord":1},2,15,1],
	["Cinder charm","Workbench",{"fire_gill":1,"flint":2},3,4,1]
]
const LABELS := ["damage","% guard","% less wear","speed","ally HP","plant HP","% fuel life","speed","% stamina refill","% attack speed","damage"]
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
	c.field.spawn_drop(Pack.make(["vine","glow","cord","flint"][i],2),sites[i]+Vector2.DOWN*25)
	c.field.tell("Blueprint found   •   "+PLANS[i+7][0]+"   •   P to inspect")
	c.attacked.emit("discover")
	c.wild.queue_redraw()
	return true

func rank(i: int,w: Dictionary = {}) -> int:
	if i==0:
		return w.get("temper",0)
	if i in [2,3]:
		return int(state.get("mutation",-1)==i)
	return state.get(i,0)

func bonus(i: int,w: Dictionary = {}) -> int:
	if i>=7 and state.get("charm",-1)!=i:
		return 0
	return rank(i,w)*PLANS[i][4]

func cost(i: int,w: Dictionary) -> Dictionary:
	var result: Dictionary = PLANS[i][2].duplicate()
	for id in result:
		result[id] *= rank(i,w)+1
	return result

func craft(c: Node,i: int) -> String:
	var w: Dictionary = c.field.bag.slots[c.field.selected]
	var plan: Array = PLANS[i]
	if i==0 and (w.is_empty() or Pack.CATALOG[w.id].damage<=0):
		return "Hold a weapon first"
	if i in [1,2,3] and c.field.armor<=0:
		return "Equip pumpkin armor first"
	if i>=7 and not state.has(20+i-7):
		return "Search "+NAMES[i-7]+" for this blueprint"
	if i>=7 and rank(i)>0:
		state["charm"] = -1 if state.get("charm")==i else i
	elif rank(i,w)>=plan[5]:
		return "Already at maximum"
	else:
		if (c.field.session.distance()>c.survival.tuning.reach if i==6 else not c.field.stations().has(plan[1])):
			return "Move closer to the "+plan[1]
		var payment := cost(i,w)
		for id in payment:
			if c.field.bag.total(id)<payment[id]:
				return "Missing "+Pack.CATALOG[id].title
		for id in payment:
			c.field.bag.spend(id,payment[id])
		if i==0:
			w.temper = rank(i,w)+1
		elif i in [2,3]:
			state["mutation"] = i
		else:
			state[i] = rank(i)+1
			if i>=7:
				state["charm"] = i
			if i in [4,5]:
				var units: Array = c.garden.allies if i==4 else c.garden.plants
				for unit in units:
					if i==5 and not c.garden.breakable(unit):
						continue
					unit.maximum += plan[4]
					unit.hp += plan[4]
	c.trials.apply_stats(c)
	c.attacked.emit("discover")
	return plan[0]+"   •   Updated"

func armor_out(w: Dictionary) -> void:
	w.guard_rank = rank(1)
	w.mutation = state.get("mutation",-1)
	armor_in({})

func armor_in(w: Dictionary) -> void:
	state[1] = w.get("guard_rank",0)
	state["mutation"] = w.get("mutation",-1)

func panel(ui: Control) -> void:
	var c = ui.arena
	var w: Dictionary = c.field.bag.slots[c.field.selected]
	ui.draw_set_transform(ui.size*0.5)
	Art.panel(ui,Rect2(-409,-242,818,484),17)
	Art.label(ui,Vector2(0,-214),"Workshop   •   Equipment and living upgrades",Color("ffda87"),21)
	Art.label(ui,Vector2(0,-185),"Click a recipe near its station. One armor mutation and one charm can be active.   •   P to close",Art.CREAM,14)
	for i in PLANS.size():
		var plan: Array = PLANS[i]
		var rect := Rect2(-389,-163+i*32,778,30)
		var locked := i>=7 and not state.has(20+i-7)
		var price := ""
		for id in cost(i,w):
			price += "%d %s  "%[cost(i,w)[id],Pack.CATALOG[id].title]
		if rank(i,w)>=plan[5]:
			price = ("Equipped" if state.get("charm")==i else "Click to equip") if i>=7 else "Complete"
		if locked:
			price = "Find "+NAMES[i-7]
		if rect.has_point(ui.get_local_mouse_position()-ui.size*0.5) or i%2==0:
			ui.draw_rect(rect,Color("654630") if rect.has_point(ui.get_local_mouse_position()-ui.size*0.5) else Color("523928"))
		var parts := [plan[0]+("  %d/3"%rank(i,w) if plan[5]==3 else ""),"+%d %s"%[plan[4],LABELS[i]],plan[1],price]
		for j in 4:
			ui.draw_string(ThemeDB.fallback_font,rect.position+Vector2([8,232,393,535][j],20),parts[j],HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("b59b82") if locked else Art.CREAM if j!=1 else Art.SAGE)
	Art.label(ui,Vector2(0,212),status if status!="" else "Discover the four abandoned camps to unlock charm recipes.",Color("ffda87"),15)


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
	Art.label(h,origin+Vector2(0,68),"P   Upgrades",Art.CREAM,13)
	var i := near(player)
	if i>=0 and not state.has(20+i):
		Art.label(h,Vector2(h.size.x/2,h.size.y-98),"F   Search "+NAMES[i],Color("ffe28e"),16)
