extends Control

const Session = preload("res://scripts/session.gd")
@onready var session: Session = $"../../Session"
@onready var shade: ShaderMaterial = $Shade.material
@onready var garden := $"../../Garden"
var font := ThemeDB.fallback_font
const Art = preload("res://scripts/hud_art.gd")
const INK := Art.INK
const GOLD := Color("ffcc84")
const MINT := Art.SAGE
const RED := Color("ff7462")

@onready var guide = $"../../Foraging".guide
@onready var touch: bool = $"../..".touch_enabled
var finds: Array[Dictionary] = []
var toast_time := 0.0
var raid_top := 8.0
const NightArt = preload("res://scripts/night_art.gd")

func observe_raiders() -> void:
	var viewport := Rect2(Vector2.ZERO,size)
	var view: Transform2D = garden.arena.get_global_transform_with_canvas()
	for foe in garden.arena.enemies:
		if foe.species in NightArt.PORTRAITS and foe.visible and foe.life.current>0 and viewport.has_point(view*foe.position):
			garden.field.learned["seen_"+foe.species] = true

func raid_banner(text: String,kinds: Array) -> void:
	var px := 16
	var icons := kinds.size()*48
	var width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	while width+icons+36>size.x-300 and px>12:
		px -= 1
		width = font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var extent := Vector2(ceilf(width)+icons+32,36 if kinds.is_empty() else 54)
	var box := Rect2(Vector2(roundf((size.x-extent.x)/2),raid_top),extent)
	Art.panel(self,box,16,Color("30201cf5"))
	Art.label(self,box.get_center()-Vector2(icons/2,0),text,Art.CREAM,px)
	for i in kinds.size():
		var kind: String = kinds[i]
		var learned: Dictionary = garden.field.learned
		var known := learned.has("seen_"+kind) or learned.has("fought_"+kind)
		NightArt.portrait(self,Vector2(box.end.x-icons+16+i*48,box.get_center().y),kind,known)


func _ready() -> void:
	garden.field.collected.connect(_collected)
	garden.field.recipe_found.connect(func(id: String,title: String) -> void:
		_collected(id,0,true,PackedStringArray([title])))

func _collected(id: String,count: int,fresh: bool,recipes: PackedStringArray) -> void:
	finds.append({"id":id,"count":count,"fresh":fresh or not recipes.is_empty(),"recipes":recipes})

func add_light(lights: PackedVector3Array,center: Vector2,radius: float) -> void:
	if lights.size()<128 and Rect2(Vector2.ZERO,size).grow(absf(radius)*1.39).has_point(center):
		lights.append(Vector3(center.x,center.y,radius))

func _process(_delta: float) -> void:
	guide.wait -= _delta
	if guide.wait<=0 and not get_tree().paused:
		guide.refresh(garden)
		if not garden.field.opened and $"../Guide".page==0:
			observe_raiders()
		guide.wait = 0.2
	if not finds.is_empty() and not get_tree().paused and not garden.field.opened:
		toast_time += _delta
		if toast_time> (2.4 if finds[0].fresh else 0.8):
			finds.pop_front()
			toast_time = 0.0
	var s := session.state
	var fade := minf(s.tuning.fade_seconds,s.duration())
	var dusk := smoothstep(0.0,fade,s.elapsed - s.duration() + fade)
	var dawn := 1.0 - smoothstep(0.0,fade,s.elapsed)
	var twilight := maxf(dusk,dawn) if s.night or s.day > 1 else dusk
	var transform := session.fire.get_global_transform_with_canvas()
	var morning := 0.0 if s.night else 1.0 - smoothstep(0.0,s.duration() * 0.45,s.elapsed)
	var lights := PackedVector3Array()
	var radius: float = garden.LIGHT*transform.x.length()
	var implants = garden.arena.implants
	if implants.held(garden.arena).get("implant")=="glow":
		var spot: Vector2 = garden.player.get_global_transform_with_canvas().origin
		add_light(lights,spot,radius)
	for sun in implants.suns:
		if sun.left<=0 or lights.size()>=128:
			continue
		var spot: Vector2 = garden.get_global_transform_with_canvas()*sun.point
		add_light(lights,spot,radius)
	for pet in garden.light_allies():
		if pet.kind in ["flare","light_plant"]:
			for point in pet.lights():
				var center: Vector2 = garden.get_global_transform_with_canvas()*point
				add_light(lights,center,radius)
	for plant in garden.plants:
		if garden.shines(plant) and lights.size()<128:
			var center: Vector2 = plant.get_global_transform_with_canvas().origin
			var light_size: float = garden.light_radius(plant)*transform.x.length()
			add_light(lights,center,-light_size if plant.kind=="fire_kit" else light_size)
	shade.set_shader_parameter("count",lights.size())
	if not lights.is_empty():
		lights.resize(128)
		shade.set_shader_parameter("lights",lights)
	shade.set_shader_parameter("morning",morning)
	shade.set_shader_parameter("viewport_size",size)
	shade.set_shader_parameter("hearth",transform.origin)
	shade.set_shader_parameter("radius",s.tuning.light_radius * transform.x.length())
	shade.set_shader_parameter("lit",1.0 if s.fuel > 0 else 0.0)
	shade.set_shader_parameter("darkness",0.0 if garden.Atlas.in_cave(session.player.position) else (1.0 - twilight * 0.15 if s.night else twilight * 0.85))
	queue_redraw()

func stamp(x: float, y: float, value: String, color := Color.WHITE, width := -1) -> void:
	if y<150 and width>0 and absf(x+width/2.0-size.x/2)<10:
		raid_top = maxf(raid_top,y+13)
	if width>0 and Art.has_input(value):
		Art.prompt(self,Vector2(x+width/2.0,y-5),value,color)
		return
	draw_string_outline(font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_CENTER if width > 0 else HORIZONTAL_ALIGNMENT_LEFT,width,14,5,Color(INK,color.a))
	draw_string(font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_CENTER if width > 0 else HORIZONTAL_ALIGNMENT_LEFT,width,14,color)

func clock(seconds: float) -> String:
	var n := ceili(seconds)
	return "%02d:%02d" % [floori(n / 60.0),n % 60]

func daylight_dial(p: Vector2) -> void:
	var state := session.state
	var elapsed := clampf(state.elapsed/state.duration(),0,1)
	var half_night: float = PI*state.night_share()
	var dusk := PI/2-half_night
	var dawn := PI/2+half_night
	var angle := lerpf(dusk,dawn,elapsed) if state.night else lerpf(dawn,dusk+TAU,elapsed)
	var cave := preload("res://scripts/atlas.gd").in_cave(session.player.position)
	if cave:
		angle = -PI/2
	Art.rim(self,p,50)
	draw_arc(p,35.5,dawn,dusk+TAU,64,Color("f6ba50"),17,true)
	draw_arc(p,35.5,dusk,dawn,64,Color("69506a"),17,true)
	for i in 24:
		var ray := Vector2.RIGHT.rotated(TAU*i/24)
		draw_line(p+ray*(29 if i%6==0 else 39),p+ray*44,INK,2)
	draw_circle(p,27,INK)
	draw_circle(p,25,Color("4a3326"))
	draw_circle(p+Vector2(0,-35),9,Color("924425"))
	Art.glyph(self,"sun",p+Vector2(0,-35),2)
	draw_circle(p+Vector2(0,35),9,Color("382738"))
	Art.glyph(self,"moon",p+Vector2(0,35),2)
	Art.label(self,p+Vector2(0,-9),"DAY",GOLD,10)
	Art.label(self,p+Vector2(0,7),str(state.day),Art.CREAM,19)
	var arm := Vector2.RIGHT.rotated(angle)
	var side := arm.orthogonal()
	for layer in [0,1]:
		var half: int = 8-layer*3
		draw_colored_polygon(PackedVector2Array([p+arm*(39+layer*3),p+arm*48+side*half,p+arm*(56-layer*2),p+arm*48-side*half]),INK if layer==0 else Art.CREAM)
	if get_local_mouse_position().distance_to(p)<=51:
		Art.label(self,p+Vector2(-21,67),"Daylight in cave" if cave else ("Dawn in " if state.night else "Dusk in ")+clock(state.duration()-state.elapsed))

func status_dials() -> void:
	var state := session.state
	var tuning := state.tuning
	var heart := Vector2(46,46)
	var food := Vector2(112,46)
	Art.gauge(self,heart,30,"heart",state.health/state.life.maximum,RED)
	Art.gauge(self,food,30,"food",state.hunger/tuning.hunger_max,Color("efb64c"))
	Art.label(self,heart+Vector2(0,10),str(ceili(state.health)),Art.CREAM,14)
	Art.label(self,food+Vector2(0,10),str(ceili(state.hunger)),Art.CREAM,14)
	var mouse := get_local_mouse_position()
	if mouse.distance_to(heart)<=30:
		Art.label(self,Vector2(71,92),"Health  %d / %d" % [ceili(state.health),state.life.maximum])
	elif mouse.distance_to(food)<=30:
		Art.label(self,Vector2(103,92),"Hunger  %d / %d" % [ceili(state.hunger),tuning.hunger_max])
	daylight_dial(Vector2(size.x-67,67))
	if garden.field.armor>0:
		Art.label(self,Vector2(80,112),"Armor %d / 120"%ceili(garden.field.armor),GOLD,13)
	if garden.field.opened:
		return
	if session.fire.visible:
		fire_gauge(session.fire,state.fuel,heart,food)
	for plant in garden.plants:
		if plant.kind=="fire_kit":
			fire_gauge(plant,plant.fuel,heart,food)

func fire_gauge(node: Node2D,fuel: float,heart: Vector2,food: Vector2) -> void:
	var tuning := session.state.tuning
	var fire := node.get_global_transform_with_canvas()
	var point := (fire.origin-Vector2(0,34*fire.x.length()+17)).round()
	if not Rect2(Vector2.ZERO,size).grow(-17).has_point(point):
		return
	if point.distance_to(heart)<=48 or point.distance_to(food)<=48 or point.distance_to(Vector2(size.x-67,67))<=66:
		return
	var icon := "flame" if fuel>0 else "embers"
	Art.gauge(self,point,16,icon,fuel/tuning.capacity,GOLD if fuel>tuning.wood_seconds else RED)

func guardian_bar(actor: CharacterBody2D) -> void:
	var width := minf(414,size.x-322)
	var center := size.x/2
	var accent := Color(garden.Atlas.FAUNA[actor.species][8])
	var box := Rect2(roundf(center-width/2),34,width,17)
	var ratio: float = actor.life.current/actor.life.maximum
	var title: String = garden.Atlas.FAUNA[actor.species][0]
	if actor.boss.enraged:
		title += "   •   Enraged"
	var move: String = actor.boss.cast_name()
	if move!="":
		title += "   /   "+move
	stamp(box.position.x,25,title,accent,width)
	draw_rect(box.grow(5),INK)
	draw_rect(box.grow(3),GOLD,false,2)
	draw_rect(box,Color("482335"))
	var fill := Rect2(box.position,Vector2(width*ratio,17))
	draw_rect(fill,Color("bf3242" if actor.boss.enraged else "ac443d"))
	draw_rect(Rect2(fill.position,Vector2(fill.size.x,4)),Color("ff9372"))
	for side in [-1,1]:
		var tip := Vector2(center+side*(width/2+7),43)
		for j in 3:
			var d := Vector2(0,12-j*3)
			var h := Vector2(12-j*3,0)
			draw_colored_polygon(PackedVector2Array([tip-d,tip+h,tip+d,tip-h]),[INK,GOLD,accent][j])
	stamp(box.position.x,48,"%d / %d" % [ceili(actor.life.current),actor.life.maximum],Color.WHITE,width)

func _draw() -> void:
	raid_top = 8
	var s := session.state
	var t := s.tuning
	var mid := size.x / 2
	garden.arena.weather.overlay(self)
	status_dials()
	var boss = garden.arena.halls.focus
	if is_instance_valid(boss) and not garden.field.opened and $"../Guide".page==0:
		guardian_bar(boss)
		raid_top = 65
	if not garden.field.opened and not get_tree().paused and $"../Guide".page==0:
		$"../Guide".book.shortcuts(self,garden.field)
	if not get_tree().paused and not garden.field.opened and session.speed==1 and session.player.get_node("Avatar").wake<0:
		if not is_instance_valid(boss) and not garden.arena.trials.teaching(session.player.position) and garden.arena.trials.celebration<=0:
			guide.paint(self,garden)
			if not preload("res://scripts/preferences.gd").skip and (garden.field.box_tip>0 or not guide.message.is_empty() or not session.player.has_dashed):
				raid_top = 63
	var waves := $"../../Waves"
	var warning: String = waves.banner()
	var show_raid: bool = not warning.is_empty() and (waves.night>0 or warning.begins_with("Tonight"))
	if garden.arena.weather.cracks.any(func(q: Dictionary) -> bool: return q.left>0 and q.point.distance_to(session.player.position)<110):
		show_raid = false
		warning = "Quake   •   Move out of the ring"
	if not show_raid and not warning.is_empty() and not garden.field.opened:
		var span := mini(710,int(size.x)-28)
		stamp(mid-span*0.5,size.y-135,warning,GOLD,span)
	var message := ""
	var color := Art.CREAM
	var progress = garden.arena.trials.progress
	var p: Vector2 = session.player.position
	if garden.arena.halls.prompt(p)!="":
		message = garden.arena.halls.prompt(p)
	elif garden.arena.halls.sealing:
		message = "The ice gate is closing"
	elif garden.arena.weather.snow and garden.arena.weather.storm_left>0:
		message = "Stay near a lit campfire or leave the snow"
	elif garden.arena.weather.cold and not is_instance_valid(boss):
		message = "Cold drains stamina   •   Carry a Woolleaf Wrap"
	elif garden.Atlas.region(p)==2 and garden.arena.weather.cracks.is_empty():
		message = "Volcanic ground   •   Dodge glowing cracks"
	elif garden.Atlas.flooded(p) and not is_instance_valid(boss):
		message = "Wade through pale water   •   Avoid dark pools"
	if progress.landing(p)>=0:
		message = "F  •  Ride the marsh ferry" if progress.state.has(24) else "Search Lantern Island to unlock this ferry"
	elif progress.near(p)==4 and not progress.state.has(24):
		message = "F  •  Search Lantern Island and unlock ferry"
	if s.wood==0 and session.fire_fuel()<=0 and session.fire_point().distance_to(p)<=t.reach:
		message = "Bring wood to relight the fire"
	if s.exposure > 0:
		var danger: float = s.exposure/t.warning_seconds
		for i in 7:
			var angle := i*TAU/7+0.23
			var eye := (size*0.5+Vector2(cos(angle),sin(angle))*size*(0.44-danger*0.19)).round()
			var glow := Color(1,0.8-danger*0.55,0.3,clampf(danger*2,0,1))
			if sin(s.exposure*5+i*2)<-0.85:
				continue
			for side in [-1,1]:
				var iris := eye+Vector2(7*side,0)
				draw_rect(Rect2(iris-Vector2(5,2),Vector2(10,4)),glow)
				draw_rect(Rect2(iris+Vector2(side*3,-4),Vector2(3,2)),glow)
				draw_rect(Rect2(iris-Vector2(1,2),Vector2(2,4)),Color("391827"))
		message = "DARKNESS    −50 HP in    %.1f s" % (t.warning_seconds-s.exposure)
		color = RED
		var direction := session.player.global_position.direction_to(session.fire_point()) if session.fire_point().is_finite() else Vector2.ZERO
		var origin := session.player.get_global_transform_with_canvas().origin
		draw_arc(origin,19,0,TAU,32,RED,2)
		var tip: Vector2 = origin + direction*49
		for side in [-1,1]:
			draw_line(tip,tip-direction*12+direction.orthogonal()*side*7,GOLD,4)
	if session.speed != 1:
		stamp(mid-60,23,"TIME  ×%s" % session.speed,RED,120)
	if not message.is_empty() and not garden.field.opened:
		stamp(mid-168,size.y-92,message,color,336)
	if not garden.allies.is_empty() and not garden.active and not is_instance_valid(boss):
		stamp(mid-144,44,("Tap  •  %s     •     Allies %d / %d" if touch else "J   %s     •     Allies %d / %d") % [garden.ORDERS[garden.order],garden.allies.size(),garden.ally_limit],MINT,288)
		if session.player.hart_cooldown>0 and not garden.field.opened:
			Art.label(self,Vector2(mid+163,39),"Hart  %ds"%ceili(session.player.hart_cooldown),GOLD,13)
		if Rect2(mid-144,25,288,26).has_point(get_local_mouse_position()) or (get_tree().paused and not $"../../Journal".panel.visible):
			for i in garden.allies.size():
				var ally = garden.allies[i]
				var nameplate := "%s    •    %s    %d / %d" % [garden.Pack.CATALOG[garden.Atlas.hybrid(ally.kind)].title,ally.role,ceili(ally.hp),ally.maximum]
				stamp(mid-170,66+i*20,nameplate,Art.CREAM,340)
	var pot = garden.field.crafting.gourmet
	if pot.left>0:
		raid_top = maxf(raid_top,104)
		var center := Vector2(size.x/2,78)
		Art.panel(self,Rect2(center-Vector2(136,18),Vector2(272,36)),9)
		Art.label(self,center-Vector2(0,3),"Cooking   •   %s   %.1fs"%[garden.field.Pack.CATALOG[pot.output].title,pot.left],Art.CREAM,14)
		draw_rect(Rect2(center.x-125,center.y+10,250*(1-pot.left/(pot.TIME if pot.output in pot.DISHES else pot.ROAST_TIME)),3),Art.BRASS)
	elif touch and garden.active:
		stamp(mid-225,78,"Tap a spot, then tap Place. Switch slots to cancel.",MINT,450)
	elif garden.moving_fire:
		stamp(mid-255,73,"Move campfire    •    Right-click to place    /    Esc to cancel",MINT,510)
	elif not touch and not garden.field.opened and garden.cursor().distance_to(garden.session.fire.position)<40 and garden.session.distance()<=200:
		stamp(mid-150,73,"M / Middle  Move    •    Del  Dismantle",GOLD,300)
	elif garden.active or (not touch and not garden.field.opened and garden.hovered()):
		var id: String = garden.TYPES[garden.choice]
		var button := "Left-click" if id in garden.Atlas.FLORA else "Right-click"
		var title := "%s  ×%d     %s to place    /    Esc to cancel" % [garden.Pack.CATALOG[id].title,garden.field.bag.total(id),button]
		var target = garden.hovered()
		if target:
			title = "%s    %d HP" % [garden.Pack.CATALOG[target.kind].title,ceili(target.hp)]
			if target.kind in ["post","fire_kit"]:
				title += "    %ds fuel" % ceili(target.fuel)
			if target.kind=="post":
				title += "   •   On" if target.post_on else "   •   Off"
		elif garden.moving:
			title = "Moving "+garden.Pack.CATALOG[id].title
		stamp(mid-255,73,title,MINT,510)
		var controls := "Right-click  Use     M / Middle  Move     Del  Salvage"
		if garden.active and not garden.moving_fire and garden.piece(id):
			controls = "Auto-connect    R Rotate free piece    Right-click to snap" if id in garden.Atlas.PANELS else "Right-click to lay floor    Esc Cancel"
		elif target and target.kind in garden.Atlas.PANELS:
			controls = ("F Toggle    " if target.kind=="door_kit" else "")+("Right-click stone" if target.kind=="stone_wall" else "Right-click wood")+" to mend    M Move    Del Salvage"
		elif target and target.kind in garden.Atlas.FLOORS:
			controls = "M Move    Del Salvage"
		if target and target.kind=="post":
			controls = "Right-click to toggle   •   Hold Glow to refill"
		if target and target.kind=="kitchen_kit":
			controls = "Right-click  Cook    M / Middle  Move    Del Salvage"
		if target and target.kind=="fire_kit":
			controls = "Right-click  Stoke / Cook     M / Middle  Move"
		if target and target.kind in garden.Atlas.FLORA:
			controls = "Right-click for details     M Move     H Repair     Del Salvage"
		stamp(mid-255,95,controls,GOLD,510)
	if show_raid and not garden.field.opened and $"../Guide".page==0 and not get_tree().paused:
		raid_banner(warning,waves.portraits())
	var target_name: String = "" if garden.field.opened or get_tree().paused else garden.field.closest_building(true)
	if garden.arena.coop!=null and garden.arena.coop.helping():
		target_name = ""
	if target_name!="":
		interaction_marker(target_name)
	if not finds.is_empty() and not garden.field.opened:
		pickup_banner(mid)
	if not garden.field.opened and not get_tree().paused:
		var w: Dictionary = garden.arena.implants.held(garden.arena)
		if garden.arena.implants.ACTIVE.has(w.get("implant","")):
			var rest: int = ceili(w.get("implant_rest",0))
			stamp(12,size.y-112,"G   •   "+("Ready" if rest==0 else "%d s"%rest),MINT,112)
		garden.arena.trials.paint(self)
		if not preload("res://scripts/preferences.gd").skip:
			garden.arena.trials.hint(self,garden.arena)
	if get_tree().paused:
		draw_rect(Rect2(Vector2.ZERO,size),Color("211713bc"))
		var text := "PAUSED     /     P to resume     /     F5 to save or restart"
		if s.health <= 0:
			text = s.cause.to_upper() + "     /     R to return to dawn     /     F5 for journeys"
		if touch:
			text = s.cause.to_upper()+"    •    Retry from dawn" if s.health<=0 else ""
		stamp(0,size.y/2,text,Color.WHITE,int(size.x))


func interaction_marker(target: String) -> void:
	var point: Vector2 = garden.field.interaction_point(target)
	if not point.is_finite():
		return
	var world: Transform2D = garden.get_global_transform_with_canvas()
	if target==garden.field.Gourmet.COOKS:
		var pot = garden.field.crafting.gourmet
		var center := (world*point-Vector2(0,95)).round()
		center.x = clampf(center.x,178,size.x-178)
		var line := "Janzel & Friendslee"
		var hint := "F   •   Talk to the cooks"
		if pot.simmer>0:
			line = "Friendslee   •   Let the berries simmer…"
			hint = "Berry Glazed Boar   •   %.1f s"%pot.simmer
		elif pot.simmer==0:
			line = "Friendslee   •   Have our recipe book!"
			hint = "F   •   Take the meal and cookbook"
		elif pot.asked:
			line = "Janzel   •   Help us make Berry Glazed Boar!"
			var bag = garden.field.bag
			hint = "F   •   Give boar meat %d/1   +   berries %d/2"%[mini(1,bag.total("boar_meat")),mini(2,bag.total("berries"))]
		Art.panel(self,Rect2(center-Vector2(174,28),Vector2(348,56)),10)
		Art.label(self,center-Vector2(0,10),line,Art.CREAM,14)
		Art.prompt(self,center+Vector2(0,11),hint.replace("F   •","Act   •") if touch else hint,GOLD,13)
		return
	if target=="Door":
		var door_pin := (world*point+Vector2(0,28 if point.y>garden.player.position.y else -55)).round()
		Art.panel(self,Rect2(door_pin-Vector2(42,12),Vector2(84,24)),8)
		Art.prompt(self,door_pin,"Tap door" if touch else "F / Right-click",GOLD,13)
		return
	var height: float = {"Stoke fire":79,"Cook meat":79,"Recover core":83,"Deconstructor":60,"Workbench":49,"Chest":30}.get(target,53)
	var pin := (world*point-Vector2(0,height*world.x.length()+17+sin(Time.get_ticks_msec()*0.005)*2)).round()
	var width := font.get_string_size(target,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+40
	var box := Rect2(pin-Vector2(width/2,13).round(),Vector2(width,26))
	Art.panel(self,box,8)
	if touch:
		Art.label(self,pin,target,GOLD,13)
		return
	Art.prompt(self,box.position+Vector2(16,13),"F",GOLD,13)
	Art.label(self,pin+Vector2(11,0),target,Art.CREAM,13)
	draw_colored_polygon(PackedVector2Array([pin+Vector2(-5,12),pin+Vector2(5,12),pin+Vector2(0,18)]),Art.BRASS)

func pickup_banner(mid: float) -> void:
	var entry := finds[0]
	var t := toast_time
	var remaining := (2.4 if entry.fresh else 0.8)-t
	var alpha := clampf(remaining*4.0,0,1)
	var y := size.y-214+roundf(12*(1-smoothstep(0.0,0.23,t)))
	if not entry.fresh:
		var point := Vector2(mid-14,y+14-12*t)
		draw_set_transform(point,0,Vector2.ONE*(1+0.15*sin(minf(t*11,PI))))
		preload("res://scripts/icons.gd").paint(self,entry.id)
		draw_set_transform(Vector2.ZERO)
		stamp(point.x+17,point.y+5,"+%d"%entry.count,Color(Art.CREAM,alpha))
		return
	var item = garden.Pack.CATALOG[entry.id]
	var recipes: PackedStringArray = entry.recipes
	var label := "Discovered  "+str(item.title)
	if entry.count==0:
		label = "New recipe"
	var lines := PackedStringArray()
	if entry.id=="lab_core":
		lines.append("Deconstructor blueprint  •  Workbench")
		lines.append("Core + 4 stone + 2 sticks + 2 flint")
	for title in recipes:
		if entry.id!="lab_core" or title!="Deconstructor kit":
			lines.append("Unlocked  •  "+title)
	if lines.size()>2:
		var rest := lines.size()-1
		lines.resize(1)
		lines.append("+%d more recipes in the field book"%rest)
	y = size.y-166-20*lines.size()+roundf(10*(1-smoothstep(0.0,0.23,t)))
	Art.panel(self,Rect2(mid-188,y,376,34+20*lines.size()),16,Color(INK,0.9*alpha))
	stamp(mid-150,y+22,label,Color(MINT,alpha),314)
	for i in lines.size():
		stamp(mid-188,y+44+20*i,lines[i],Color(GOLD,alpha),376)
	draw_set_transform(Vector2(mid-162,y+17),0,Vector2.ONE*(1.0+0.24*sin(minf(t*9,PI))))
	preload("res://scripts/icons.gd").paint(self,entry.id)
	draw_set_transform(Vector2.ZERO)
	if t<0.52:
		var center := session.player.get_global_transform_with_canvas().origin
		for i in 7:
			var ray := Vector2.RIGHT.rotated(TAU*i/7)
			draw_rect(Rect2(center+ray*(17+35*t)-Vector2(2,14),Vector2(4,4)),Color(GOLD,1-t/0.52))
