extends Control

const Art = preload("res://scripts/hud_art.gd")

const Atlas = preload("res://scripts/atlas.gd")
const Pack = preload("res://scripts/pack.gd")
const Icons = preload("res://scripts/icons.gd")
const MINT := Art.SAGE
const GOLD := Color("ffda87")
const DIM := Color("d8c5ae")
const PAPER := Art.PANEL
const MAP := Rect2(30,65,720,346)
@onready var garden := $"../../Garden"
@onready var arena := $"../../Combat"
@onready var field := $"../../Foraging"
const GEAR := ["pumpkin_armor","sword","seed_shot","patch","pike","tonic","ice_sabre","flare_gun"]
var entries := Atlas.FLORA.keys()+Atlas.FAUNA.keys()+Atlas.KITS.keys()+["post"]+GEAR
var index := 0
var first := 0
var page := 0
var sockets := preload("res://scripts/socket_panel.gd").new()
var inspected: Node2D
const RECALL := Rect2(-180,51,360,36)
var status := ""
var rng := RandomNumberGenerator.new()

func origin() -> Vector2:
	return (size*0.5-Vector2(390,241)).floor()

func open_settings() -> void:
	book.dragging = -1
	page = 8
	queue_redraw()

func show_page(value: int) -> void:
	if page==8 and value==0:
		if book.dragging>=0:
			book.Pref.save()
		page = 0
		queue_redraw()
		if not get_node("../..").online:
			$"../../Journal".panel.show()
		return
	if value==2 and not get_node("../..").testing_enabled():
		return
	if page==0 and (get_tree().paused or (field.opened and value!=6)):
		return
	if page==6 and value==0:
		sockets.weapon.erase("socket_tip")
	if value!=3:
		inspected = null
	page = value
	status = ""
	get_tree().paused = page!=0 and not get_node("../..").online
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if page!=0 or field.opened or get_tree().paused or not event is InputEventMouseButton:
		return
	if not event.pressed or event.button_index!=MOUSE_BUTTON_RIGHT:
		return
	var point: Vector2 = garden.get_global_transform_with_canvas().affine_inverse()*event.position
	var closest := INF
	for unit in garden.allies+garden.plants:
		if unit is StaticBody2D and (unit.wild or unit.kind not in Atlas.FLORA):
			continue
		var gap: Vector2 = point-unit.position+Vector2(0,12)
		if absf(gap.x)<=21 and absf(gap.y)<=25 and gap.length_squared()<closest:
			closest = gap.length_squared()
			inspected = unit
	if inspected:
		arena.held = false
		arena.requested = false
		show_page(3)
		get_viewport().set_input_as_handled()

var offset_cards := 0
var book := preload("res://scripts/field_book.gd").new()

func _input(event: InputEvent) -> void:
	if page in [7,8]:
		book.input(self,event)
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if page==0 and not field.opened and not get_tree().paused and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if book.shortcut(size).has_point(event.position):
			arena.held = false
			arena.requested = false
			book.start(field)
			show_page(7)
			get_viewport().set_input_as_handled()
			return
	if page==6:
		sockets.input(self,event)
		get_viewport().set_input_as_handled()
		return
	if page==5:
		if event is InputEventKey and event.pressed:
			if event.keycode in [KEY_ESCAPE,KEY_L]:
				show_page(0)
			offset_cards += int(event.keycode==KEY_DOWN)-int(event.keycode==KEY_UP)
		elif event is InputEventMouseButton and event.pressed:
			offset_cards += int(event.button_index==MOUSE_BUTTON_WHEEL_DOWN)-int(event.button_index==MOUSE_BUTTON_WHEEL_UP)
		offset_cards = clampi(offset_cards,0,maxi(0,arena.trials.levels.size()-8))
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if page==4:
		if event is InputEventMouseMotion:
			queue_redraw()
		var selection := -1
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode in [KEY_ESCAPE,KEY_Y]:
				show_page(0)
			elif event.keycode in [KEY_1,KEY_2,KEY_3]:
				selection = event.keycode-KEY_1
		elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			for i in 3:
				if blessing_box(i).has_point(event.position):
					selection = i
		if selection>=0:
			arena.trials.choose(selection)
			arena.trials.apply_stats(arena)
			show_page(0)
			arena.attacked.emit("discover")
		get_viewport().set_input_as_handled()
		return
	if page==3:
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and RECALL.has_point(event.position-size*0.5):
			if garden.recall(inspected):
				show_page(0)
			else:
				status = "Make room in your pack first"
				queue_redraw()
		elif event.is_pressed() and (event is InputEventMouseButton or (event is InputEventKey and event.keycode==KEY_ESCAPE)):
			show_page(0)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.keycode
		if field.opened and page==0 and key==KEY_V:
			return
		if key==KEY_L and page==0 and not field.opened:
			show_page(5)
			if not arena.trials.levels.is_empty():
				arena.trials.reviewed = true
		elif key==KEY_Y and page==0 and not field.opened and not arena.trials.offers.is_empty():
			show_page(4)
		elif key==KEY_V:
			show_page(0 if page==1 else 1)
		elif key==KEY_F6 and get_node("../..").testing_enabled():
			show_page(0 if page==2 else 2)
		elif page==0:
			return
		elif key==KEY_ESCAPE:
			show_page(0)
		elif page==2:
			match key:
				KEY_UP,KEY_LEFT: index = posmod(index-1,entries.size())
				KEY_DOWN,KEY_RIGHT: index = (index+1)%entries.size()
				KEY_ENTER,KEY_I,KEY_R,KEY_A,KEY_L: perform(key)
				KEY_X:
					garden.restore_party({})
					status = "Test party cleared"
			if key in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
				status = ""
	elif page!=0 and event is InputEventMouseButton and event.pressed:
		var pos: Vector2 = event.position-origin()
		if page==2:
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				index = posmod(index+(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1),entries.size())
			elif Rect2(20,59,262,374).has_point(pos):
				index = mini(entries.size()-1,first+floori((pos.y-59)/17))
			elif Rect2(302,364,448,38).has_point(pos):
				perform([KEY_ENTER,KEY_I,KEY_R,KEY_A,KEY_L][floori((pos.x-302)/90)])
		if page==1 and get_node("../..").testing_enabled() and event.shift_pressed and MAP.has_point(pos):
			var p: Vector2 = Atlas.BOUNDS.position+(pos-MAP.position)/MAP.size*Atlas.BOUNDS.size
			var dest: Vector2 = garden.find_space(p,100,rng)
			if dest.is_finite():
				garden.player.position = dest
				show_page(0)
	elif page==0:
		return
	get_viewport().set_input_as_handled()
	queue_redraw()

func grant(id: String,count := 1) -> void:
	if not get_node("../..").testing_enabled():
		return
	if field.bag.insert(Pack.make(id,count)):
		field.discover()
		status = "Added to pack"
	else:
		field.spawn_drop(Pack.make(id,count),garden.player.position)
		status = "Pack full • dropped at feet"

func perform(key: int) -> void:
	if not get_node("../..").testing_enabled():
		return
	var id: String = entries[index]
	var flora := id in Atlas.FLORA
	var foe := id in Atlas.FAUNA
	if key==KEY_L:
		var w: Dictionary = field.bag.slots[field.selected]
		if w.is_empty() or (Pack.CATALOG[w.id].damage<=0 and w.id!="pick"):
			status = "Hold a weapon first"
			return
		var lv: int = arena.implants.level(w)
		if lv>=4:
			status = "Already mastered"
			return
		Pack.set_xp(w,arena.implants.XP[lv+1])
		if w.id!="pick":
			w.socket_tip = true
		status = "Held item   •   Level %d"%(lv+1)
		return
	if key==KEY_ENTER:
		if id in GEAR:
			grant(id)
			return
		var p: Vector2 = garden.find_space(garden.player.position+garden.player.aim*145,72,rng)
		if not p.is_finite():
			status = "Move to open ground"
			return
		if foe:
			if id=="axolotl":
				$"../../Wilderness".pack_at(p,"pit")
			else:
				arena._spawn("Trial"+str(Time.get_ticks_usec()),p,id)
		else:
			garden.spawn(id,p,flora)
		show_page(0)
	elif key==KEY_I:
		grant(Atlas.FAUNA[id][1] if foe else id)
	elif key==KEY_R:
		if foe:
			grant(Atlas.FAUNA[id][1])
			return
		var output: String = Atlas.hybrid(id) if flora else id
		for recipe in field.Crafting.RECIPES:
			if recipe.output==output:
				for cost in recipe.costs:
					grant(cost,recipe.costs[cost])
				break
	elif key==KEY_A:
		if foe:
			for seed in Atlas.FLORA:
				if Atlas.FLORA[seed][3]==id or Atlas.ALTERNATES.get(id)==seed:
					id = seed
					break
		if id in Atlas.FLORA:
			grant(Atlas.hybrid(id))
		else:
			status = "Equip the kit to build"

func text_at(x: int,y: int,value: String,color := DIM,px := 14) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func project(p: Vector2) -> Vector2:
	return MAP.position+(p-Atlas.BOUNDS.position)/Atlas.BOUNDS.size*MAP.size

func water_axis(y: float) -> float:
	return preload("res://scripts/waters.gd").axis(0,y)

func draw_map() -> void:
	var exploration: RefCounted = $"../../Journal".exploration
	exploration.visit(garden.player.position)
	text_at(30,40,"FOREST ATLAS",MINT,22)
	text_at(225,38,"%.1f%% explored" % (100.0*exploration.explored/exploration.COUNT),GOLD,14)
	text_at(470,38,"V   Close     •     F6   Test guide" if get_node("../..").testing_enabled() else "V   Close")
	for i in 120:
		for j in 58:
			var p := MAP.position+Vector2(i,j)*6
			var world_point := Atlas.BOUNDS.position+Vector2(i,j)*6/MAP.size*Atlas.BOUNDS.size
			var zone := Atlas.region(world_point)
			var west := world_point.x<water_axis(world_point.y)
			draw_rect(Rect2(p,Vector2(6,6)),Color("485224") if west else [Color("536034"),Color("92abc7"),Color("8c5040")][zone])
	for trail in Atlas.TRAILS:
		var points := PackedVector2Array()
		for p in trail:
			points.append(project(p))
		draw_polyline(points,Color("deb378"),2,true)
	draw_circle(project(Atlas.LAIRS[0]),31,Color("52896a"))
	for stone in field.get_parent().highlands.rocks:
		draw_circle(project(stone),4,Color("463734"))
		draw_circle(project(stone)-Vector2(0,1),2,Color("ac9164"))
	var water := $"../../Waters"
	for box in water.banks:
		draw_rect(Rect2(project(box.position),box.size*MAP.size/Atlas.BOUNDS.size+Vector2.ONE).intersection(MAP),Color("9baa44") if box.get_center().x<water_axis(box.get_center().y)+135 else [Color("418ca2"),Color("cff8ff"),Color("281623")][water.terrain(box.get_center())])
	draw_texture_rect(exploration.fog(),Rect2(MAP.position-Vector2.ONE,MAP.size+Vector2(2,4)),false)
	draw_rect(MAP.grow(2),Color("76583b"),false,4)
	for i in water.bridges.size():
		if not exploration.known(water.bridges[i]):
			continue
		var dock := project(water.bridges[i])
		draw_rect(Rect2(dock-Vector2(6,6),Vector2(12,12)),PAPER)
		draw_rect(Rect2(dock-Vector2(4,4),Vector2(8,8)),MINT if water.opened[i] else (Color("acb7bd") if i%2 else GOLD))
		if i%2==0:
			var name_at: Vector2 = dock+Vector2(-60,-12 if i==2 else 22)
			draw_string_outline(ThemeDB.fallback_font,name_at,water.NAMES[i>>1],HORIZONTAL_ALIGNMENT_CENTER,120,13,4,PAPER)
			draw_string(ThemeDB.fallback_font,name_at,water.NAMES[i>>1],HORIZONTAL_ALIGNMENT_CENTER,120,13,Color.WHITE)
	for plant in garden.plants:
		if not exploration.known(plant.position):
			continue
		draw_circle(project(plant.position),2.5,Color("e9e69e") if plant.wild else MINT)
	for den in $"../../Wilderness".dens:
		if den.hp<=0 or den.species=="axolotl" or not exploration.known(den.pos):
			continue
		var center := project(den.pos)
		draw_circle(center,5,PAPER)
		draw_circle(center,3,Color(Atlas.FAUNA[den.species][8]))
	for actor in arena.enemies:
		if actor.species in Atlas.BOSSES and exploration.known(actor.position):
			var point := project(actor.position)
			draw_circle(point,9,Color("852640"))
			draw_string(ThemeDB.fallback_font,point+Vector2(-5,5),"☠",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE)
	for i in 3:
		var p: Vector2 = [Vector2(85,155),Vector2(299,107),Vector2(588,270)][i]
		if not exploration.known(Atlas.BOUNDS.position+(p-MAP.position)/MAP.size*Atlas.BOUNDS.size):
			continue
		draw_string_outline(ThemeDB.fallback_font,p,Atlas.REGIONS[i],HORIZONTAL_ALIGNMENT_LEFT,-1,16,4,PAPER)
		text_at(int(p.x),int(p.y),Atlas.REGIONS[i],Color.WHITE,16)
	arena.trials.progress.markers(self,exploration)
	for grove in Atlas.GROVES:
		if not exploration.known(grove):
			continue
		var v := project(grove)
		draw_colored_polygon(PackedVector2Array([v+Vector2(0,-6),v+Vector2(5,0),v+Vector2(0,6),v+Vector2(-5,0)]),GOLD)
	var wild := $"../../Wilderness"
	for i in Atlas.VAULTS.size():
		if exploration.known(Atlas.VAULTS[i]) and wild.awakened[i] and not wild.looted[i]:
			var marker := project(Atlas.VAULTS[i])
			draw_rect(Rect2(marker-Vector2(7,5),Vector2(14,11)),PAPER)
			draw_rect(Rect2(marker-Vector2(5,3),Vector2(10,7)),GOLD)
			draw_rect(Rect2(marker-Vector2(1,2),Vector2(2,4)),PAPER)
	if not field.core_taken and exploration.known(field.ruin_position):
		var lab := project(field.ruin_position)
		draw_circle(lab,7,PAPER)
		draw_circle(lab,4,MINT)
		draw_string(ThemeDB.fallback_font,lab+Vector2(-44,25),"Old lab",HORIZONTAL_ALIGNMENT_RIGHT,72,14,Color.WHITE)
	if exploration.known(garden.session.fire.position):
		draw_circle(project(garden.session.fire.position),7,GOLD)
	var net = arena.coop
	if net!=null:
		for id in net.roster:
			if id==multiplayer.get_unique_id():
				continue
			var peer: Dictionary = net.roster[id]
			var marker := project(peer.pos)
			draw_circle(marker,7,Art.INK)
			draw_circle(marker,5,Color(net.COLORS[peer.color]))
			Art.label(self,marker-Vector2(0,14),peer.username,Art.CREAM,12)
	draw_circle(project(garden.player.position),6,Color.WHITE)
	text_at(30,439,"Gold  Repair    Grey  Shortcut    Diamond  Grove    Ring  Den    Red  Boss    White  Player",GOLD)
	var trials = arena.trials
	if not trials.route.is_empty():
		var marker := project(Atlas.LAIRS[trials.route[0]])
		draw_arc(marker,14,0,TAU,24,GOLD,3)
	text_at(30,464,water.objective() if trials.route.is_empty() else trials.objective(),MINT)
	if get_node("../..").testing_enabled():
		text_at(548,464,"Debug • Shift-click travel",DIM,13)

func draw_guide() -> void:
	text_at(24,38,"FIELD LAB",MINT,22)
	text_at(306,36,"↑ ↓   Select     •     V   Map     •     F6 / Esc   Close")
	first = clampi(first,maxi(0,index-21),index)
	for i in range(first,mini(entries.size(),first+22)):
		var id: String = entries[i]
		var y := 72+(i-first)*17
		if i==index:
			draw_rect(Rect2(20,y-13,262,17),Color("645035"))
		var tag := "Plant" if id in Atlas.FLORA else ("Boss" if id in Atlas.BOSSES else ("Foe" if id in Atlas.FAUNA else "Kit"))
		if id in GEAR or id in Atlas.GAME:
			tag = "Gear" if id in GEAR else "Game"
		text_at(28,y,Atlas.FAUNA[id][0] if id in Atlas.FAUNA else Pack.CATALOG[id].title,Color.WHITE if i==index else DIM,13)
		text_at(228,y,tag,GOLD,12)
	var id: String = entries[index]
	var foe := id in Atlas.FAUNA
	var item: String = Atlas.FAUNA[id][1] if foe else id
	draw_set_transform(origin()+Vector2(325,88),0,Vector2.ONE*1.5)
	Icons.paint(self,item)
	draw_set_transform(origin())
	text_at(355,96,Atlas.FAUNA[id][0] if foe else Pack.CATALOG[id].title,MINT,23)
	text_at(307,136,Atlas.habitat(id) if foe or id in Atlas.FLORA else ("Equipment" if id in GEAR else "Construction"),GOLD,16)
	if foe:
		var f: Array = Atlas.FAUNA[id]
		if id in Atlas.BOSSES:
			var moves: Array = preload("res://scripts/guardian.gd").WEIGHTS[id].keys()
			var names := PackedStringArray()
			for move in moves:
				if move.capitalize() not in names:
					names.append(move.capitalize())
			text_at(307,169,"%d HP   •   "%f[3]+" / ".join(names),GOLD,14)
		else:
			text_at(307,169,"%d HP    •    %d damage    •    %d reach"%[f[3],f[5],f[6]])
		if id in Atlas.GAME:
			text_at(307,201,"F at a lit fire cooks the meat. X eats it.")
			text_at(307,230,"Drops 1 chicken meat" if id=="chicken" else "Fights back • drops 2–3 boar meat",MINT)
		else:
			text_at(307,201,"Mix "+Pack.CATALOG[item].title+" directly with plant matter")
		var notes := {
			"leech":"Latches on • 5 HP per second • Sac makes tonic",
			"frost_maw":"Ice field • 25 damage and slow • Eye makes a sabre",
			"axolotl":"Hunts in threes • explodes • Fire gill fuels flare guns",
			"quiller":"Ranged quills • Spines make a pike"}
		if notes.has(id):
			text_at(307,236,notes[id],MINT)
		var y := 260
		for p in Atlas.FLORA.values():
			if p[3]==id or Atlas.FLORA.get(Atlas.ALTERNATES.get(id,""))==p:
				text_at(307,y,"1 "+Pack.CATALOG[f[1]].title+" + 2 "+Pack.CATALOG[p[1]].title+" → "+p[4],MINT)
				y += 23
	elif id in Atlas.FLORA:
		var p: Array = Atlas.FLORA[id]
		var f: Array = Atlas.FAUNA[p[3]]
		text_at(307,168,"Placed • "+p[2])
		text_at(307,201,"Deconstruct → 3 "+Pack.CATALOG[p[1]].title)
		text_at(307,234,"Partner • "+f[0]+"  /  "+Pack.CATALOG[f[1]].title)
		text_at(307,267,"2 "+Pack.CATALOG[p[1]].title+" + 1 "+Pack.CATALOG[f[1]].title+" → "+p[4],MINT)
		text_at(307,298,Atlas.SKILLS[id],MINT)
		text_at(307,326,"Craft at the lab, equip and click to summon.")
		draw_set_transform(origin()+Vector2(722,263))
		Icons.paint(self,Atlas.hybrid(id))
		draw_set_transform(origin())
	else:
		for recipe in field.Crafting.RECIPES:
			if recipe.output==id and not recipe.refill:
				text_at(307,176,recipe.station,GOLD)
				var y := 212
				for cost in recipe.costs:
					text_at(307,y,"%d × %s"%[recipe.costs[cost],Pack.CATALOG[cost].title])
					y += 23
		var tips := {"pumpkin_armor":"X equips • 35% less combat damage",
			"patch":"X restores 25 HP","tonic":"X restores 45 HP",
			"seed_shot":"50 shots • R with Pulp reloads 25",
			"flare_gun":"18 shots • R with Fire Gill reloads 9"}
		text_at(307,310,tips.get(id,"Click to attack" if id in GEAR else "Equip and click to place. U fuels a post."))
	for i in 5:
		draw_rect(Rect2(302+i*90,364,86,38),Color("645035"))
		text_at(307+i*90,388,["Enter Spawn","I  Get item","R  Materials","A  Get ally","L  +1 level"][i],MINT,13)
	text_at(307,432,status,GOLD)
	text_at(24,463,"Debug only   •   I grants the drop or kit.   R grants ingredients.   X clears active allies.",DIM,13)

func blessing_box(i: int) -> Rect2:
	return Rect2(size*0.5+Vector2((i-1)*226-106,-96),Vector2(212,196))

func draw_blessings() -> void:
	var trials = arena.trials
	var mid := size*0.5
	Art.label(self,mid-Vector2(0,152),"Choose an augment",GOLD,26)
	Art.label(self,mid-Vector2(0,119),"Choose one for this journey. Repeated cards stack. Press L to review.",Art.CREAM,14)
	for i in 3:
		var key: String = trials.offers[0][i]
		var info: Array = trials.GIFTS[key]
		var box := blessing_box(i)
		var center := box.get_center()
		if trials.levels.is_empty() and not preload("res://scripts/preferences.gd").skip:
			var tip := center-Vector2(0,box.size.y/2+3)
			draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(-8,-10),tip+Vector2(8,-10)]),GOLD)
		Art.panel(self,box,15,Color("694831") if box.has_point(get_local_mouse_position()) else PAPER)
		draw_set_transform(center-Vector2(0,52),0,Vector2.ONE*2)
		Icons.paint(self,info[0])
		draw_set_transform(Vector2.ZERO)
		Art.label(self,center-Vector2(0,8),"%d   %s"%[i+1,key],GOLD,17)
		Art.paragraph(self,center+Vector2(0,22),info[1],186,14)
		Art.label(self,center+Vector2(0,76),"%s   •   Lv %d"%[trials.TIERS[trials.tier(key)],trials.levels.get(key,0)+1],Color(trials.COLORS[trials.tier(key)]),13)
	Art.label(self,mid+Vector2(0,136),"Click a card or press 1–3    •    Esc to choose later",Art.CREAM,14)

func draw_ally() -> void:
	var planted := inspected is StaticBody2D
	var id: String = inspected.kind
	var item := id if planted else Atlas.hybrid(id)
	var maximum: float = inspected.maximum
	var heading: String = "Planted ally" if planted else "Mobile ally   •   "+Atlas.ROLES[id]
	var center := (size*0.5).round()
	draw_set_transform(center)
	Art.panel(self,Rect2(-210,-138,420,276),18)
	draw_circle(Vector2(-158,-78),36,Art.INK)
	draw_set_transform(center+Vector2(-158,-78),0,Vector2.ONE*2.3)
	Icons.paint(self,item)
	draw_set_transform(center)
	text_at(-103,-97,heading,GOLD,13)
	text_at(-103,-72,Pack.CATALOG[item].title,Art.CREAM,20)
	text_at(-103,-51,"%d / %d HP"%[ceili(inspected.hp),maximum],MINT,14)
	draw_line(Vector2(-182,-31),Vector2(182,-31),Art.BRASS)
	Art.paragraph(self,Vector2(0,-12),Atlas.PLANTED[id] if planted else Atlas.SKILLS[id],362,15)
	Art.panel(self,RECALL,11,Color("634633"))
	Art.label(self,RECALL.get_center(),"Pick up plant" if planted else "Return companion to pack",MINT,15)
	Art.label(self,Vector2(0,111),status if status!="" else "Keeps current HP   •   Esc to close",GOLD,13)

func _draw() -> void:
	if page==0:
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("231813ce"))
	if page in [7,8]:
		book.paint(self)
		return
	if page==6:
		sockets.paint(self)
		return
	if page==5:
		var t = arena.trials
		var keys: Array = t.levels.keys()
		draw_set_transform(size*0.5)
		Art.panel(self,Rect2(-350,-210,700,420))
		Art.label(self,Vector2(0,-174),"Current augments",GOLD,24)
		if keys.is_empty():
			Art.label(self,Vector2.ZERO,"Destroy a den or defeat a boss to earn your first card.",Art.CREAM,16)
		for i in mini(8,keys.size()-offset_cards):
			var key: String = keys[i+offset_cards]
			var y := -128+i*37
			var rank: int = t.tier(key)
			Art.label(self,Vector2(-264,y),t.TIERS[rank],Color(t.COLORS[rank]),14)
			Art.label(self,Vector2(-130,y),"%s ×%d"%[key,t.count(key)],GOLD,15)
			Art.label(self,Vector2(136,y),t.GIFTS[key][1],Art.CREAM,14)
		Art.label(self,Vector2(0,177),"Effects per card   •   Scroll or ↑ ↓   •   L to close",MINT,14)
		return
	if page==4:
		draw_blessings()
		return
	if page==3:
		draw_ally()
		return
	draw_set_transform(origin())
	Art.panel(self,Rect2(0,0,780,482))
	if page==1:
		draw_map()
	else:
		draw_guide()
