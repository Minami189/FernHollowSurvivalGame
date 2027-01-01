extends RefCounted

const Pack = preload("res://scripts/pack.gd")
const Atlas = preload("res://scripts/atlas.gd")
const Book = preload("res://scripts/crafting.gd")
const Art = preload("res://scripts/hud_art.gd")
var recipe_index := -1

func request(output: String) -> void:
	recipe_index = Book.RECIPES.find_custom(func(r: Resource) -> bool: return r.output==output and not r.refill)

var goal := Vector2.INF
var message := ""
var material := ""
const DASH_TIP := "Space  •  Dash while moving"
var wait := 0.0

func point(text: String,destination := Vector2.INF) -> void:
	material = ""
	message = text
	goal = destination

var checked := {}
var checked_revision := -1
func accessible(g: Node,p: Vector2) -> bool:
	if g.field.summoned_once:
		return true
	var camp: Vector2 = g.session.fire.position
	if not p.is_finite() or Atlas.region(p)!=Atlas.region(camp) or p.distance_to(camp)>1300:
		return false
	g.arena.update_grid()
	if checked_revision!=g.arena.grid_revision:
		checked.clear()
		checked_revision = g.arena.grid_revision
	if not checked.has(p):
		var route: PackedVector2Array = g.arena.path(camp,p)
		checked[p] = camp.distance_to(p)<70 or (not route.is_empty() and route[-1].distance_to(p)<78)
	return checked[p]

func fallback(g: Node,id: String,amount := 1) -> Vector2:
	if g.field.summoned_once or id not in ["stick","flint","vine","wood","stone","light_plant","husk"]:
		return Vector2.INF
	var camp: Vector2 = g.session.fire.position
	for i in 6:
		var at: Vector2 = g.find_space(camp,360,g.field.scatter.rng)
		if accessible(g,at):
			g.field.spawn_drop(Pack.make(id,amount),at)
			return at
	return Vector2.INF

func locate(g: Node,id: String) -> Vector2:
	var p: Vector2 = g.player.position
	var candidates: Array[Vector2] = []
	for drop in g.field.drops.values():
		if drop.item.id==id and g.field.available(drop):
			candidates.append(drop.pos)
	var closest := nearest_accessible(g,p,candidates)
	if closest.is_finite():
		return closest
	candidates.clear()
	for key in (g.field.sites.keys() if g.field.summoned_once else g.field.local_sites(g.session.fire.position,1300)):
		var site: Dictionary = g.field.sites[key]
		if site.id!=id or site.wait>0 or (id=="stone" and not site.get("loose",false) and g.field.bag.total("pick")==0):
			continue
		candidates.append(site.pos)
	return nearest_accessible(g,p,candidates)

func nearest_accessible(g: Node,p: Vector2,candidates: Array[Vector2]) -> Vector2:
	candidates.sort_custom(func(a: Vector2,b: Vector2) -> bool: return p.distance_squared_to(a)<p.distance_squared_to(b))
	for candidate in candidates:
		if accessible(g,candidate):
			return candidate
	return Vector2.INF

func plant_spot(g: Node,id: String) -> Vector2:
	var p: Vector2 = g.player.position
	var candidates: Array[Vector2] = []
	for plant in g.plants:
		if plant.wild and (id=="" or plant.kind==id):
			candidates.append(plant.position)
	var best := nearest_accessible(g,p,candidates)
	return best if best.is_finite() else fallback(g,"light_plant")

func gather(g: Node,id: String,dest: Vector2,missing: int,title: String) -> void:
	var f: Node = g.field
	var item: String = "a stick" if id=="stick" else Pack.CATALOG[id].title.to_lower()
	var action := "Find "+item
	if dest.is_finite():
		var pickup := "Press F or left-click to pick up "
		if dest.distance_to(g.player.position)<=f.reach and f.closest_building(true)!="":
			pickup = "Left-click to pick up "
		action = pickup+item
		if id in ["vine","stone","wood"]:
			for key in f.local_sites(dest,1):
				var site: Dictionary = f.sites[key]
				if site.pos!=dest or site.wait>0 or site.id!=id or site.get("loose",false):
					continue
				if id=="vine":
					action = "F or left-click to gather fiber grass"
				elif id=="stone":
					action = "Equip the pick and left-click a rock"
				else:
					action = "Equip the axe and left-click a tree"
				break
	point("%s   •   %s needs %d more"%[action,title,missing],dest)
	material = id

func make(g: Node,id: String) -> void:
	var f: Node = g.field
	var title: String = Pack.CATALOG[id].title
	for r in Book.RECIPES:
		if r.output!=id or r.refill:
			continue
		recipe_index = Book.RECIPES.find(r)
		for cost in r.costs:
			var missing: int = r.costs[cost]-f.bag.total(cost)-(f.chest.total(cost) if f.reserve()!=null else 0)
			if missing<=0:
				continue
			if f.reserve()==null and f.chest.total(cost)>=missing and f.nearest_station("chest_kit").is_finite():
				point("F  •  Take "+Pack.CATALOG[cost].title+" from storage",f.nearest_station("chest_kit",f.chest_position))
				return
			if cost=="cord":
				make(g,"cord")
				return
			var dest := locate(g,cost)
			if not dest.is_finite() and cost=="stone" and f.bag.total("pick")==0:
				make(g,"pick")
				return
			if not dest.is_finite():
				dest = fallback(g,cost,missing)
			gather(g,cost,dest,missing,title)
			return
		point("C  •  Craft "+title+(" at the workbench" if r.station=="Workbench" else ""),f.bench_position if r.station=="Workbench" else g.player.position)
		return

func equip(g: Node,id: String,verb: String) -> void:
	var f: Node = g.field
	var title: String = Pack.CATALOG[id].title
	for i in f.bag.slots.size():
		if f.bag.slots[i].get("id")!=id:
			continue
		if i>=Pack.BAR:
			point("E  •  Move "+title+" to your hotbar")
		elif f.selected!=i:
			point("%d  •  Equip %s"%[i+1,title])
		else:
			point(("Right-click to " if id in Atlas.KITS or id=="post" else "Left-click to ")+verb+" "+title)
		return

func refresh(g: Node) -> void:
	var f: Node = g.field
	var s = g.session.state
	var p: Vector2 = g.player.position
	var fire: Vector2 = g.session.fire_point()
	var bag: Pack = f.bag
	point("")
	recipe_index = -1
	if preload("res://scripts/preferences.gd").skip:
		return
	if not f.summoned_once:
		tutorial(g)
	if not g.arena.trials.route.is_empty():
		point(g.arena.trials.objective(),Atlas.LAIRS[g.arena.trials.route[0]])
	for i in bag.slots.size():
		if bag.slots[i].get("socket_tip",false):
			if i<Pack.BAR:
				point("%d  •  Right-click the leveled weapon and fit a drop into the glowing socket"%(i+1))
			else:
				point("E  •  Right-click your leveled weapon to fit an implant")
			break
	if not Atlas.in_cave(p) and (s.night or s.duration()-s.elapsed<55):
		if not fire.is_finite():
			if bag.total("fire_kit")>0:
				equip(g,"fire_kit","place")
			else:
				make(g,"fire_kit")
		elif p.distance_to(fire)>s.tuning.reach:
			point("Return to the campfire   •   F to stoke",fire)
		elif g.session.fire_fuel()<maxf(120,s.duration()-s.elapsed if s.night else s.tuning.night_seconds(s.day)+s.duration()-s.elapsed):
			if s.wood>0:
				point("F  •  Stoke the campfire with wood",fire)
			elif bag.total("axe")>0:
				point("Use the axe for wood   •   F to stoke",locate(g,"wood"))
			else:
				if f.bench_position.is_finite():
					make(g,"axe")
				elif bag.total("bench_kit")>0:
					equip(g,"bench_kit","place")
				else:
					make(g,"bench_kit")

func tutorial(g: Node) -> void:
	var f: Node = g.field
	var bag: Pack = f.bag
	var p: Vector2 = g.player.position
	for stack in bag.slots:
		if stack.get("id","").begins_with("ally_"):
			equip(g,stack.id,"summon")
			return
	if not f.bench_position.is_finite():
		if bag.total("bench_kit")>0:
			equip(g,"bench_kit","place")
		else:
			make(g,"bench_kit")
		return
	for id in ["axe","sword"]:
		if not f.crafting.discovered.has(id) or (bag.total(id)==0 and f.chest.total(id)==0 and (not f.lab_position.is_finite() or id=="sword")):
			make(g,id)
			return
	if not f.planted_once and not f.core_taken:
		for stack in bag.slots:
			if stack.get("id") in Atlas.FLORA:
				equip(g,stack.id,"plant")
				return
		for drop in f.drops.values():
			if drop.item.id in Atlas.FLORA and accessible(g,drop.pos):
				point("Press F or left-click to pick up the plant and grow an ally",drop.pos)
				return
		point("Left-click to attack a wild plant, then collect its drop",plant_spot(g,""))
		return
	if not f.core_taken:
		point("F  •  Recover the core at the old lab",f.ruin_position)
		return
	if not f.lab_position.is_finite():
		if bag.total("lab_kit")>0:
			equip(g,"lab_kit","place")
		else:
			make(g,"lab_kit")
		return
	var storage: Pack = f.reserve()
	var needs_compass: bool = not f.learned.has("bloom_crafted") and bag.total("compass")==0 and f.chest.total("compass")==0
	var glow_count: int = bag.total("glow")+(storage.total("glow") if storage else 0)
	if needs_compass and glow_count>=1:
		make(g,"compass")
		return
	for r in Book.RECIPES:
		if needs_compass or r.output!=Atlas.hybrid("light_plant"):
			continue
		var ready := true
		for cost in r.costs:
			if bag.total(cost)+(storage.total(cost) if storage else 0)<r.costs[cost]:
				ready = false
				break
		if ready:
			recipe_index = Book.RECIPES.find(r)
			point("F  •  Mix "+Pack.CATALOG[r.output].title+" at the deconstructor",f.lab_position)
			return
	if glow_count<5:
		var goal_name := "Bloom Compass" if needs_compass else "Lantern Imp"
		var extract := locate(g,"glow")
		if extract.is_finite():
			point(goal_name+"  •  Pick up Glow",extract)
			return
		request("glow")
		if bag.total("light_plant")>0 or (storage and storage.total("light_plant")>0):
			point("F  •  Process a Light Plant for "+goal_name,f.lab_position)
		else:
			var drop := locate(g,"light_plant")
			point(goal_name+"  •  Collect a Light Plant",drop if drop.is_finite() else plant_spot(g,"light_plant"))
	else:
		request(Atlas.hybrid("light_plant"))
		var closest := locate(g,"husk")
		if not closest.is_finite():
			for actor in g.arena.enemies:
				if actor.species=="briar" and accessible(g,actor.position) and p.distance_to(actor.position)<p.distance_to(closest):
					closest = actor.position
			if not closest.is_finite():
				for den in g.arena.wild.dens:
					if den.species=="briar" and den.hp>0 and accessible(g,den.pos) and p.distance_to(den.pos)<p.distance_to(closest):
						closest = den.pos
		point("Lantern Imp  •  Collect 3 Briar husks to mix with 5 Light Plant matter",closest if closest.is_finite() else fallback(g,"husk"))

func touch_tip(text: String) -> String:
	if text.contains("leveled weapon"):
		return "Hold your weapon in the pack to fit an implant"
	if text.begins_with("Right-click to place") or text.begins_with("Left-click to plant"):
		return "Tap a spot, then tap Place"
	if text.begins_with("Left-click to attack"):
		return "Hold Attack near a wild plant, then tap its drop"
	if text.begins_with("Left-click to summon"):
		return "Tap Use to summon your ally"
	var tip := text.replace("Press F or left-click","Tap").replace("F or left-click","Tap")
	tip = tip.replace("Left-click","Tap").replace("left-click","tap").replace("F  •","Tap  •").replace("F to stoke","tap Stoke")
	tip = tip.replace("C  •","Hammer  •").replace("E  •","Pack  •")
	return tip.replace(" or press Enter","").replace("Esc to continue","Back to continue")

func paint(hud: Control,g: Node) -> void:
	if preload("res://scripts/preferences.gd").skip:
		return
	if g.field.box_tip>0:
		var center_x: float = hud.size.x*0.5
		Art.panel(hud,Rect2(center_x-251,4,502,51),14,Art.INK)
		hud.draw_set_transform(Vector2(center_x-224,29))
		preload("res://scripts/icons.gd").paint(hud,"plant_box")
		hud.draw_set_transform(Vector2.ZERO)
		Art.prompt(hud,Vector2(center_x+16,19),"Plant Box  •  Workbench  •  4 wood + 2 cord" if g.get_parent().touch_enabled else "C at a workbench  •  Plant Box  •  4 wood + 2 cord",Art.CREAM,14)
		Art.prompt(hud,Vector2(center_x+16,39),"Plants you place produce materials every 2 min. Boxes collect them.",Art.SAGE,13)
		return
	var teach_dash: bool = not g.player.has_dashed and g.allies.is_empty()
	if message.is_empty() and not teach_dash:
		return
	var center := hud.size*0.5
	var touch: bool = g.get_parent().touch_enabled
	var tip := "Tap Dash while moving" if touch else DASH_TIP
	var title := tip if message.is_empty() else (touch_tip(message) if touch else message)
	var extra := teach_dash and not message.is_empty()
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+34
	if not material.is_empty():
		width += 30
	if extra:
		width = maxf(width,font.get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+34)
	var bar := Rect2(roundf(center.x-width/2),4,width,50 if extra else 30)
	Art.panel(hud,bar,15,Color(Art.INK,0.9))
	var label := Vector2(center.x,19)
	if not material.is_empty():
		hud.draw_set_transform(bar.position+Vector2(23,15))
		preload("res://scripts/icons.gd").paint(hud,material)
		hud.draw_set_transform(Vector2.ZERO)
		label.x += 15
	Art.prompt(hud,label,title,Art.CREAM,14)
	if extra:
		Art.prompt(hud,Vector2(center.x,39),tip,Color("ffcc84"),13)
	if message.is_empty():
		return
	var spot := Vector2.INF
	if message.begins_with("C  •") and goal.is_finite() and goal.distance_to(g.player.position)<=g.field.station_reach:
		spot = hud.get_node("../PackUI").shortcut_point("C")
	elif goal.is_finite():
		spot = g.get_global_transform_with_canvas()*goal
	elif message.begins_with("E  •"):
		spot = hud.get_node("../PackUI").shortcut_point("E")
	elif message[0].is_valid_int():
		spot = hud.get_node("../PackUI").box(int(message[0])-1,false).get_center()
	if not spot.is_finite():
		return
	var target := spot-Vector2(0,38)
	if goal.is_finite() and goal.distance_to(g.player.position)<=g.field.station_reach and message.begins_with("F  •"):
		target = spot-Vector2(0,123)
	var pin := target.clamp(Vector2(95,120),hud.size-Vector2(95,92))
	var dir := Vector2.DOWN if pin==target else pin.direction_to(spot)
	var wing := dir.orthogonal()
	pin += dir*sin(Time.get_ticks_msec()*0.006)*3
	var arrow := PackedVector2Array([pin-dir*10-wing*8,pin,pin-dir*10+wing*8])
	hud.draw_polyline(arrow,Art.INK,7)
	hud.draw_polyline(arrow,Color("ffdb74"),3)
