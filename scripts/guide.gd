extends Control

const Art = preload("res://scripts/hud_art.gd")

const Atlas = preload("res://scripts/atlas.gd")
const Pack = preload("res://scripts/pack.gd")
const Icons = preload("res://scripts/icons.gd")
const MINT := Art.SAGE
const GOLD := Color("ffda87")
const DIM := Color("d8c5ae")
const PAPER := Art.PANEL
const MAP := Rect2(217,65,346,346)
@onready var garden := $"../../Garden"
@onready var arena := $"../../Combat"
@onready var field := $"../../Foraging"
var entries := Atlas.FLORA.keys()+Atlas.FAUNA.keys()+Atlas.KITS.keys()+["post"]
var local_pings: Array[Dictionary] = []
var index := 0
var first := 0
var page := 0
var sockets := preload("res://scripts/socket_panel.gd").new()
var inspected: Node2D
const Traits = preload("res://scripts/night_traits.gd")
const MODIFIERS := {
	Traits.Kind.SWIFT:["Swift","+30% speed"],
	Traits.Kind.FRENZIED:["Frenzied","2× attack rate"],
	Traits.Kind.REGENERATING:["Regenerating","4% HP/s"],
	Traits.Kind.ELECTRIC:["Electric","8 dmg strike"],
	Traits.Kind.EMBER:["Ember","3 × 6 dmg"],
	Traits.Kind.VOLATILE:["Volatile","Death burst"],
	Traits.Kind.CURSED:["Cursed","3× HP, 2× dmg"]
}
const DETAIL_TOGGLE := Rect2(619,69,132,30)
const CLEAR_TRAITS := Rect2(530,318,220,34)
var spawn_mask := 0
var show_recipes := false
const NEXT_DAY := Rect2(595,442,156,32)
const RECALL := Rect2(-180,51,360,36)
const RIDE := Rect2(-180,51,164,36)
var status := ""
var rng := RandomNumberGenerator.new()

func category(id: String) -> String:
	if id in Atlas.FLORA: return "Plant"
	if id in Atlas.BOSSES: return "Boss"
	if id in Atlas.GAME: return "Game"
	if id in Atlas.FAUNA: return "Foe"
	if id in Atlas.KITS or id=="post": return "Kit"
	if id.begins_with("ally_"): return "Ally"
	var item = Pack.CATALOG[id]
	if item.damage>0 or item.durability>0 or id in ["wrap","compass"]: return "Gear"
	if item.nutrition>0 or id in Pack.HEAL: return "Food"
	return "Parts"

func _ready() -> void:
	set_process(false)
	var groups := {"Gear":[],"Food":[],"Ally":[],"Parts":[]}
	for id in Pack.CATALOG:
		if id not in entries and book.source(id)!=book.LEGACY:
			groups[category(id)].append(id)
	for group in groups.values():
		group.sort_custom(func(a,b): return Pack.CATALOG[a].title<Pack.CATALOG[b].title)
		entries.append_array(group)

func ping(point: Vector2) -> void:
	if arena.coop!=null:
		arena.coop.ping(point)
	elif Atlas.playable(point):
		add_local_ping(point,"You")

func add_local_ping(point: Vector2,sender: String) -> void:
	if local_pings.size()>=32:
		local_pings.pop_front()
	local_pings.append({"point":point,"left":Atlas.PING_SECONDS,"tint":MINT,"sender":sender})
	set_process(true)
	queue_redraw()

func clear_local_pings() -> void:
	local_pings.clear()
	set_process(false)
	queue_redraw()

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	for i in range(local_pings.size()-1,-1,-1):
		local_pings[i].left -= delta
		if local_pings[i].left<=0:
			local_pings.remove_at(i)
	if local_pings.is_empty():
		set_process(false)
	queue_redraw()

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
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and RIDE.has_point(event.position-size*0.5) and inspected in garden.allies and inspected.kind=="light_plant":
			garden.ride(inspected)
			show_page(0)
		elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and RECALL.has_point(event.position-size*0.5):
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
				KEY_TAB:
					var current := category(entries[index])
					while category(entries[index])==current:
						index = (index+1)%entries.size()
					first = index
				KEY_P:
					var point: Vector2 = garden.player.position+garden.player.aim*600
					add_local_ping(point,"Test ping")
					show_page(0)
				KEY_UP,KEY_LEFT: index = posmod(index-1,entries.size())
				KEY_DOWN,KEY_RIGHT: index = (index+1)%entries.size()
				KEY_ENTER,KEY_I,KEY_R,KEY_A,KEY_L,KEY_G: perform(key)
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
			elif event.button_index==MOUSE_BUTTON_LEFT and modifier_click(pos):
				queue_redraw()
			elif event.button_index==MOUSE_BUTTON_LEFT and NEXT_DAY.has_point(pos):
				perform(KEY_G)
			elif Rect2(302,364,448,38).has_point(pos):
				perform([KEY_ENTER,KEY_I,KEY_R,KEY_A,KEY_L][floori((pos.x-302)/90)])
		if page==1 and event.shift_pressed and event.button_index==MOUSE_BUTTON_LEFT and MAP.has_point(pos):
			var p: Vector2 = Atlas.BOUNDS.position+(pos-MAP.position)/MAP.size*Atlas.BOUNDS.size
			if arena.coop!=null or not event.ctrl_pressed or not get_node("../..").testing_enabled():
				ping(p)
				get_viewport().set_input_as_handled()
				return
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
	if key==KEY_G:
		if get_node("../..").online:
			status = "Skip days in solo test worlds only"
			return
		var life = $"../../Session".state
		life.day += 1
		life.night = false
		life.elapsed = 0.0
		life.exposure = 0.0
		$"../../Waves".tick(0.0)
		status = "Day %d   •   Close menu, then N for night"%life.day
		return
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
		if not foe and not flora and id not in Atlas.KITS and id!="post":
			grant(id)
			return
		var p: Vector2 = garden.find_space(garden.player.position+garden.player.aim*145,72,rng)
		if not p.is_finite():
			status = "Move to open ground"
			return
		if foe:
			var before: int = arena.enemies.size()
			if id=="axolotl":
				if not $"../../Wilderness".pack_at(p,"pit"):
					status = "Find open ground for three axolotls"
					return
			else:
				arena._spawn("Trial"+str(Time.get_ticks_usec()),p,id)
			if category(id)=="Foe":
				for i in range(before,arena.enemies.size()):
					Traits.apply_mask(arena.enemies[i],spawn_mask)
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
		status = "No crafting recipe for this item"
		for recipe in field.Crafting.RECIPES:
			if recipe.output==output and not recipe.refill:
				for cost in recipe.costs:
					grant(cost,recipe.costs[cost])
				break
	elif key==KEY_A:
		if foe:
			for seed in Atlas.FLORA:
				if Atlas.FLORA[seed][3]==id or Atlas.ALTERNATES.get(id)==seed:
					id = seed
					break
			for variant in Atlas.HYBRIDS:
				if Atlas.HYBRIDS[variant].foe==id:
					grant(Atlas.hybrid(variant))
					return
		if id.begins_with("ally_"):
			grant(id)
		elif id in Atlas.FLORA:
			grant(Atlas.hybrid(id))
		else:
			status = "Select a plant, ally or compatible enemy"

func text_at(x: int,y: int,value: String,color := DIM,px := 14) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func project(p: Vector2) -> Vector2:
	return MAP.position+(Atlas.surface(p)-Atlas.BOUNDS.position)/Atlas.BOUNDS.size*MAP.size

var atlas_texture: ImageTexture

func landscape() -> void:
	if atlas_texture==null:
		var image: Image = preload("res://assets/woodlands.png").get_image()
		if image.is_compressed():
			image.decompress()
		image.resize(int(MAP.size.x),int(MAP.size.y),Image.INTERPOLATE_TRILINEAR)
		atlas_texture = ImageTexture.create_from_image(image)
	draw_texture_rect(atlas_texture,MAP,false,Color("e7dbcd"))
	for trail in Atlas.TRAILS:
		var path := PackedVector2Array()
		for point in trail:
			path.append(project(point))
		var curved := PackedVector2Array([path[0]])
		for j in range(1,path.size()-1):
			var a := path[j].move_toward(path[j-1],minf(6,path[j].distance_to(path[j-1])*0.4))
			var b := path[j].move_toward(path[j+1],minf(6,path[j].distance_to(path[j+1])*0.4))
			for k in 5:
				var t := k/4.0
				curved.append(a.lerp(path[j],t).lerp(path[j].lerp(b,t),t))
		curved.append(path[-1])
		draw_polyline(curved,Color("624338bf"),3,true)
		draw_polyline(curved,Color("ffe2a1"),1.5,true)
	var occupied := {}
	for stone in field.get_parent().highlands.rocks:
		var p := project(stone)
		if not MAP.grow(-5).has_point(p):
			continue
		var key := Vector2i((p/16).floor())
		if occupied.has(key):
			continue
		occupied[key] = true
		var peak := p+Vector2(0,-5)
		var a := p+Vector2(-5,3)
		var b := p+Vector2(5,3)
		draw_colored_polygon(PackedVector2Array([a,peak,b]),Color("4b4040"))
		draw_colored_polygon(PackedVector2Array([a+Vector2(2,-1),peak+Vector2(0,2),p+Vector2(1,2)]),Color("fff9e1") if Atlas.region(stone)==1 else Color("d3ab7b"))

const Avatar = preload("res://scripts/avatar.gd")

func map_head(center: Vector2,accent := Color.WHITE) -> void:
	# Reuse the hat, face and scarf rows of the in-world avatar.
	var top := center.round()-Vector2(13,9)
	for outline in [true,false]:
		for y in 9:
			for x in Avatar.COAT[y].length():
				var pixel: String = Avatar.COAT[y][x]
				if pixel==".":
					continue
				var box := Rect2(top+Vector2(x,y)*2,Vector2(2,2))
				if outline:
					draw_rect(box.grow(1),accent)
				else:
					draw_rect(box,accent if pixel=="p" and accent!=Color.WHITE else Avatar.PALETTE[pixel])

func map_party(net: Node) -> void:
	var you := project(garden.player.position)
	var taken := [Rect2(you-Vector2(14,12),Vector2(28,24))]
	if net!=null:
		for id in net.roster:
			if id==multiplayer.get_unique_id():
				continue
			var peer: Dictionary = net.roster[id]
			var tint := Color(net.COLORS[peer.color])
			var point := project(peer.pos)
			var marker := point
			var width := maxf(30,ThemeDB.fallback_font.get_string_size(peer.username,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+8)
			# Keep nearby teammates readable while pointing back to their true positions.
			for offset in [Vector2.ZERO,Vector2(0,-30),Vector2(0,42),Vector2(-55,0),Vector2(55,0),Vector2(0,-70),Vector2(0,82),Vector2(-55,42),Vector2(55,42)]:
				var candidate: Vector2 = point+offset
				var bounds := Rect2(candidate-Vector2(width/2,28),Vector2(width,40))
				if bounds.position.y<MAP.position.y-10 or bounds.end.y>MAP.end.y+10:
					continue
				if not taken.any(func(other): return other.intersects(bounds)):
					marker = candidate
					taken.append(bounds)
					break
			if marker!=point:
				draw_line(point,marker,Art.INK,3)
				draw_line(point,marker,tint,1)
			map_head(marker,tint)
			Art.label(self,marker-Vector2(0,19),peer.username,tint,12)
	map_head(you)

func draw_map() -> void:
	var exploration: RefCounted = $"../../Journal".exploration
	exploration.visit(garden.player.position)
	text_at(30,40,"FOREST ATLAS",MINT,22)
	text_at(225,38,"%.1f%% explored" % (100.0*exploration.explored/exploration.COUNT),GOLD,14)
	text_at(470,38,"V   Close     •     F6   Test guide" if get_node("../..").testing_enabled() else "V   Close")
	var water := $"../../Waters"
	landscape()
	draw_texture_rect(exploration.fog(),Rect2(MAP.position-Vector2.ONE,MAP.size+Vector2(2,4)),false)
	for i in range(1,6):
		var x := MAP.position.x+i*MAP.size.x/6
		draw_line(Vector2(x,MAP.position.y),Vector2(x,MAP.end.y),Color("fff1bd0e"))
	for i in range(1,6):
		var y := MAP.position.y+i*MAP.size.y/6
		draw_line(Vector2(MAP.position.x,y),Vector2(MAP.end.x,y),Color("fff1bd0e"))
	text_at(55,116,"RIVER FORDS",GOLD,14)
	text_at(594,116,"REGIONS",GOLD,14)
	for i in 3:
		text_at(594,162+i*55,Atlas.REGIONS[i] if water.opened[i] else "Unknown",MINT if water.opened[i] else DIM,14)
		if water.opened[i]:
			text_at(594,180+i*55,"Guardian defeated" if water.trophies[i] else "Guardian active",DIM,12)
	var compass := Vector2(724,32)
	draw_circle(compass,19,Color("322322ca"))
	draw_arc(compass,16,0,TAU,36,Art.BRASS,1.5)
	for i in 4:
		var d := Vector2.UP.rotated(i*PI/2)
		var tip := compass+d*(19 if i==0 else 14)
		draw_colored_polygon(PackedVector2Array([compass+d.orthogonal()*4,tip,compass-d.orthogonal()*4]),GOLD if i==0 else DIM)
		draw_colored_polygon(PackedVector2Array([compass+d.orthogonal()*4,tip,compass]),Art.BRASS)
	draw_circle(compass,3,PAPER)
	draw_rect(MAP.grow(2),Color("896644"),false,4)
	draw_rect(MAP.grow(1),GOLD,false,1)
	for corner in [MAP.position,MAP.end,Vector2(MAP.end.x,MAP.position.y),Vector2(MAP.position.x,MAP.end.y)]:
		draw_circle(corner,5,PAPER)
		draw_circle(corner,3,GOLD)
	for i in water.fords.size():
		if not exploration.known(water.fords[i]):
			continue
		var dock := project(water.fords[i])
		draw_rect(Rect2(dock-Vector2(6,6),Vector2(12,12)),PAPER)
		draw_rect(Rect2(dock-Vector2(4,4),Vector2(8,8)),MINT if i==0 else GOLD)
		var name_at := Vector2(47,162+[1,0][i]*55)
		draw_line(name_at+Vector2(128,-4),dock,Color("e7dbcd80"),1)
		text_at(57,int(name_at.y)+18,["Wide shallows","Guarded vault"][i],DIM,12)
		draw_string(ThemeDB.fallback_font,name_at,water.NAMES[i],HORIZONTAL_ALIGNMENT_CENTER,120,14,MINT if i==0 else GOLD)
	for plant in garden.plants:
		if not exploration.known(plant.position):
			continue
		draw_circle(project(plant.position),2.2,Color("424529"))
		draw_circle(project(plant.position),1.45,Color("fff4aa") if plant.wild else MINT)
	for den in $"../../Wilderness".dens:
		if den.hp<=0 or den.species=="axolotl" or not exploration.known(den.pos):
			continue
		var center := project(den.pos)
		draw_circle(center,5,PAPER)
		draw_circle(center,3,MINT)
	for actor in arena.enemies:
		if actor.species in Atlas.BOSSES and exploration.known(actor.position):
			var point := project(actor.position)
			draw_circle(point,9,Color("852640"))
			draw_string(ThemeDB.fallback_font,point+Vector2(-5,5),"☠",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE)
	for i in 3:
		var p: Vector2 = [Vector2(242,131),Vector2(417,112),Vector2(462,332)][i]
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
	var fires := [garden.session.fire.position] if garden.session.fire.visible else []
	for plant in garden.plants:
		if plant.kind=="fire_kit":
			fires.append(plant.position)
	for hearth in fires:
		if not exploration.known(hearth):
			continue
		var fire := project(hearth)
		draw_circle(fire,7,PAPER)
		draw_colored_polygon(PackedVector2Array([fire+Vector2(-4,4),fire+Vector2(1,-6),fire+Vector2(4,4)]),GOLD)
	var net = arena.coop
	map_party(net)
	for mark in net.pings if net!=null else local_pings:
		ping_arrow(project(mark.point),Vector2.DOWN,mark,0.74)
	for i in 7:
		var point := Vector2(42+100*i,434)
		var ink: Color = [GOLD,MINT,GOLD,MINT,Color("d65255"),GOLD,Color.WHITE][i]
		if i<2:
			draw_rect(Rect2(point-Vector2(4,4),Vector2(8,8)),ink)
		elif i in [2,5]:
			var shape := PackedVector2Array([point+Vector2(0,-6),point+Vector2(5,4),point+Vector2(-5,4)])
			if i==2:
				shape = PackedVector2Array([point+Vector2(0,-6),point+Vector2(5,0),point+Vector2(0,6),point+Vector2(-5,0)])
			draw_colored_polygon(shape,ink)
		elif i==6:
			map_head(point)
		else:
			draw_circle(point,5,ink)
		text_at(int(point.x)+(17 if i==6 else 11),439,["Risky ford","Safe ford","Grove","Den","Boss","Camp","You"][i],DIM,13)
	var trials = arena.trials
	if not trials.route.is_empty():
		var marker := project(Atlas.LAIRS[trials.route[0]])
		draw_arc(marker,14,0,TAU,24,GOLD,3)
	text_at(30,464,water.objective() if trials.route.is_empty() else trials.objective(),MINT)
	if net!=null:
		text_at(548,464,"Shift-click  •  Ping team",MINT,13)
	elif get_node("../..").testing_enabled():
		text_at(510,464,"Shift-click ping  •  Ctrl+Shift-click travel",DIM,12)
	else:
		text_at(548,464,"Shift-click  •  Ping",MINT,13)

func ping_arrow(tip: Vector2,dir: Vector2,mark: Dictionary,k: float) -> void:
	var center := tip-dir*15*k
	var side := dir.orthogonal()
	draw_circle(center,13*k,Art.INK)
	draw_arc(center,12*k,-PI/2,-PI/2+TAU*mark.left/Atlas.PING_SECONDS,36,mark.tint,2)
	draw_colored_polygon(PackedVector2Array([center+dir*9*k,center+(-dir*6+side*7)*k,center-dir*3*k,center+(-dir*6-side*7)*k]),mark.tint)
	Art.label(self,center-Vector2(0,22*k),mark.sender,mark.tint,12)

func draw_team_pings() -> void:
	var player: Node2D = garden.player
	var canvas := player.get_canvas_transform()
	var origin := canvas*player.position
	var margin := Vector2(88,94)
	var bounds := Rect2(margin,size-margin*2)
	for mark in arena.coop.pings if arena.coop!=null else local_pings:
		var goal: Vector2 = mark.point
		if Atlas.in_cave(player.position)!=Atlas.in_cave(goal):
			goal = Atlas.RETURN_LADDER if Atlas.in_cave(player.position) else Atlas.surface(goal)
		var point: Vector2 = canvas*goal
		if bounds.has_point(point):
			draw_arc(point,6,0,TAU,20,Art.INK,4)
			draw_arc(point,6,0,TAU,20,mark.tint,2)
			ping_arrow(point-Vector2(0,7),Vector2.DOWN,mark,1)
		else:
			# Intersect the player's sight line with the inset screen edge.
			var start := origin.clamp(bounds.position+Vector2.ONE,bounds.end-Vector2.ONE)
			var dir := start.direction_to(point)
			var edge := INF
			for axis in 2:
				if dir[axis]!=0:
					var limit := bounds.end[axis] if dir[axis]>0 else bounds.position[axis]
					edge = minf(edge,(limit-start[axis])/dir[axis])
			ping_arrow(start+dir*edge,dir,mark,1)

func modifier_box(i: int) -> Rect2:
	return Rect2(302+228*(i%2),204+38*floori(i/2.0),220,34)

func modifier_click(pos: Vector2) -> bool:
	if not get_node("../..").testing_enabled() or category(entries[index])!="Foe":
		return false
	if DETAIL_TOGGLE.has_point(pos):
		show_recipes = not show_recipes
		status = ""
		return true
	if show_recipes:
		return false
	if CLEAR_TRAITS.has_point(pos):
		spawn_mask = 0
		status = ""
		return true
	var i := 0
	for kind in MODIFIERS:
		if modifier_box(i).has_point(pos):
			var next := spawn_mask ^ Traits.bit(kind)
			if Traits.valid(next):
				spawn_mask = next
				status = ""
			else:
				status = "Uncheck a modifier before adding another."
			return true
		i += 1
	return false

func modifier_count() -> int:
	var count := 0
	for kind in MODIFIERS:
		count += int((spawn_mask & Traits.bit(kind))!=0)
	return count

func draw_modifiers() -> void:
	var i := 0
	for kind in MODIFIERS:
		var box := modifier_box(i)
		var selected := (spawn_mask & Traits.bit(kind))!=0
		var available := Traits.valid(spawn_mask ^ Traits.bit(kind))
		var ink := MINT if selected else DIM if available else Color("938577")
		draw_rect(box,Color("3f4930") if selected else Color("422f26"))
		var p := box.position+Vector2(9,9)
		draw_rect(Rect2(p,Vector2(16,16)),ink,false,2)
		if selected:
			draw_polyline(PackedVector2Array([p+Vector2(3,8),p+Vector2(7,12),p+Vector2(14,3)]),ink,2)
		text_at(int(p.x)+24,int(p.y)+13,MODIFIERS[kind][0],ink,13)
		draw_string(ThemeDB.fallback_font,p+Vector2(111,13),MODIFIERS[kind][1],HORIZONTAL_ALIGNMENT_RIGHT,92,12,ink)
		i += 1
	text_at(306,196,"MODIFIERS    %d / %d"%[modifier_count(),Traits.MAX_TRAITS],GOLD,13)
	draw_rect(CLEAR_TRAITS,Color("59402e"))
	text_at(602,340,"Clear all",GOLD,14)

func draw_guide() -> void:
	text_at(24,38,"FIELD LAB",MINT,22)
	text_at(164,36,"Tab   Next group     •     P   Test ping     •     V   Map     •     F6 / Esc   Close")
	first = clampi(first,maxi(0,index-21),index)
	for i in range(first,mini(entries.size(),first+22)):
		var id: String = entries[i]
		var y := 72+(i-first)*17
		if i==index:
			draw_rect(Rect2(20,y-13,262,17),Color("645035"))
		var tag := category(id)
		text_at(28,y,Atlas.FAUNA[id][0] if id in Atlas.FAUNA else Pack.CATALOG[id].title,Color.WHITE if i==index else DIM,13)
		text_at(228,y,tag,GOLD,12)
	var id: String = entries[index]
	var foe := id in Atlas.FAUNA
	var item: String = Atlas.FAUNA[id][1] if foe else id
	draw_set_transform(origin()+Vector2(325,88),0,Vector2.ONE*1.5)
	Icons.paint(self,item)
	draw_set_transform(origin())
	text_at(355,96,Atlas.FAUNA[id][0] if foe else Pack.CATALOG[id].title,MINT,23)
	text_at(307,136,Atlas.habitat(id) if foe or id in Atlas.FLORA else category(id),GOLD,16)
	if foe:
		var f: Array = Atlas.FAUNA[id]
		if id in Atlas.BOSSES:
			var moves: Array = preload("res://scripts/guardian.gd").WEIGHTS[id].keys()
			var names := PackedStringArray()
			for move in moves:
				if move.capitalize() not in names:
					names.append(move.capitalize())
			text_at(307,169,"%d HP   •   "%arena.boss_hp(id)+" / ".join(names),GOLD,14)
		else:
			var cursed := category(id)=="Foe" and (spawn_mask & Traits.bit(Traits.Kind.CURSED))!=0
			text_at(307,169,"%d HP    •    %d damage    •    %d reach"%[f[3]*(3 if cursed else 1),f[5]*(2 if cursed else 1),f[6]],GOLD if cursed else DIM)
		if category(id)=="Foe":
			draw_rect(DETAIL_TOGGLE,Color("59402e"))
			text_at(636,89,"Modifiers (%d)"%modifier_count() if show_recipes else "Drops & uses",GOLD,14)
			if not show_recipes:
				draw_modifiers()
		if id in Atlas.GAME:
			text_at(307,201,"F at a lit fire cooks the meat. X eats it.")
			text_at(307,230,"Drops 1 crab" if id=="crab" else "Drops 1 chicken meat" if id=="chicken" else "Fights back • drops 2–3 boar meat",MINT)
		elif id in Atlas.BOSSES or show_recipes:
			text_at(307,201,"Mix "+Pack.CATALOG[item].title+" directly with plant matter")
			var notes := {
				"leech":"Latches on • 5 HP per second • Sac makes tonic",
				"frost_maw":"Ice field • 25 damage and slow • Eye makes a sabre",
				"axolotl":"Hunts in threes • explodes • Fire gill fuels flare guns",
				"quiller":"Ranged quills • Spines make a pike"}
			if notes.has(id):
				text_at(307,236,notes[id],MINT)
			var y := 260
			for pair in Atlas.HYBRIDS.values():
				if pair.foe==id:
					text_at(307,y,"3 "+Pack.CATALOG[f[1]].title+" + 5 "+Pack.CATALOG[Atlas.FLORA[pair.plant][1]].title+" → "+pair.title,MINT)
					y += 23
			for p in Atlas.FLORA.values():
				if p[3]==id or Atlas.FLORA.get(Atlas.ALTERNATES.get(id,""))==p:
					text_at(307,y,"3 "+Pack.CATALOG[f[1]].title+" + 5 "+Pack.CATALOG[p[1]].title+" → "+p[4],MINT)
					y += 23
	elif id in Atlas.FLORA:
		var p: Array = Atlas.FLORA[id]
		var f: Array = Atlas.FAUNA[p[3]]
		text_at(307,168,"Placed • "+p[2])
		text_at(307,201,"Deconstruct → 3 "+Pack.CATALOG[p[1]].title)
		text_at(307,234,"Partner • "+f[0]+"  /  "+Pack.CATALOG[f[1]].title)
		text_at(307,267,"5 "+Pack.CATALOG[p[1]].title+" + 3 "+Pack.CATALOG[f[1]].title+" → "+p[4],MINT)
		Art.paragraph(self,Vector2(520,291),Atlas.SKILLS[id],425,13)
		var tip := "Craft at the lab, equip and click to summon."
		for pair in Atlas.HYBRIDS.values():
			if pair.plant==id:
				tip = "Also mix 5 "+Pack.CATALOG[p[1]].title+" + 3 "+Pack.CATALOG[Atlas.FAUNA[pair.foe][1]].title+" → "+pair.title
		text_at(307,336,tip,DIM,13)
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
				break
		var tips := {"pumpkin_armor":"X equips • 35% less combat damage",
			"patch":"X restores 25 HP","tonic":"X restores 45 HP",
			"seed_shot":"50 shots • R with Pulp reloads 25",
			"sling":"R loads up to 8 stones","splinter":"R with Wood • 7 pellets per shot","ice_blaster":"Hold to charge • R with Frost Cell","frost_cell":"Reloads the Ice Blaster","flare_gun":"50 fuel • R with Fire Gill reloads 25"}
		Art.paragraph(self,Vector2(530,305),tips.get(id,Pack.purpose(id)),430,13)
	for i in 5:
		draw_rect(Rect2(302+i*90,364,86,38),Color("645035"))
		var action := "Enter Spawn" if foe or id in Atlas.FLORA or category(id)=="Kit" else "Enter Get"
		text_at(307+i*90,388,[action,"I  Get item","R  Materials","A  Get ally","L  +1 level"][i],MINT,13)
	text_at(307,432,status,GOLD)
	text_at(24,463,"X  Clear active allies     •     N  Night after closing     •     F7  Wave",DIM,13)
	draw_rect(NEXT_DAY,Color("645035"))
	text_at(606,463,"G   Day %d → %d"%[$"../../Session".state.day,$"../../Session".state.day+1],MINT,14)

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
	if planted:
		var seconds := ceili(maxf(0,inspected.decay_at-field.world_seconds()))
		heading += "   •   Wilts in %d:%02d"%[seconds/60,seconds%60]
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
	if not planted and id=="light_plant":
		var pack_button := Rect2(0,51,180,36)
		Art.panel(self,RIDE,11,Color("536139"))
		Art.label(self,RIDE.get_center(),"Dismount" if garden.mount==inspected else "Ride  +10% speed",MINT,14)
		Art.panel(self,pack_button,11,Color("634633"))
		Art.label(self,pack_button.get_center(),"Return to pack",MINT,14)
	else:
		Art.panel(self,RECALL,11,Color("634633"))
		Art.label(self,RECALL.get_center(),"Pick up plant" if planted else "Return companion to pack",MINT,15)
	Art.label(self,Vector2(0,111),status if status!="" else "Keeps current HP   •   Esc to close",GOLD,13)

func _draw() -> void:
	if page==0:
		if not field.opened and (not local_pings.is_empty() or (arena.coop!=null and not arena.coop.menu.opened and not arena.coop.pings.is_empty())):
			draw_team_pings()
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
