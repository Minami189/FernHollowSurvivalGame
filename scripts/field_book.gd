extends RefCounted

const Art = preload("res://scripts/hud_art.gd")
const Icons = preload("res://scripts/icons.gd")
const Implants = preload("res://scripts/implants.gd")
const Book = preload("res://scripts/crafting.gd")
const Pack = preload("res://scripts/pack.gd")
const Atlas = preload("res://scripts/atlas.gd")
const Pref = preload("res://scripts/preferences.gd")
const SOURCES := {
	"stick":"Look for fallen branches on forest grass. Press F or left-click nearby to pick one up.",
	"flint":"Collect loose blue shards on the ground. A planted Coalroot also produces flint.",
	"stone":"Break large boulders with a pick and gather the stones.",
	"wood":"Chop a tree with an axe and collect the logs. Press F beside a fire to add fuel.",
	"berries":"Gather from berry bushes in the wild. Eat directly or preserve as a ration.",
	"vine":"Gather tall grass by hand or sweep a sword through several clumps. Each gives 1 Plant Fiber.",
	"lab_core":"Search the abandoned lab northeast of the starting clearing. Press F near the ruins to recover the core."
}
const CLOSE := Rect2(716,16,46,32)
const SKIP := Rect2(209,330,362,44)
const PAGE := 36
const LEGACY := "Legacy material from earlier expeditions."
var catalog := []
var selected := ""
var ids := []
var first := 0
var scroll := 0
var dragging := -1
var recipes := []

func start(field: Node) -> void:
	dish = ""
	catalog.clear()
	for known in [true,false]:
		for id in Pack.CATALOG:
			if not known and source(id)==LEGACY:
				continue
			if field.crafting.discovered.has(id)==known:
				catalog.append(id)
	filter(field,0)
	selected = ""
	dragging = -1

func revealed_recipe(row: Array,known: Dictionary) -> bool:
	if known.has(row[0]):
		return true
	return row[1]!="Repair" and not row[3] and row[2].keys().all(func(key): return known.has(key))

func choose(field: Node,id: String) -> void:
	if not field.crafting.discovered.has(id):
		return
	selected = id
	field.read_items[id] = true
	if tab==2:
		ids.erase(id)
		if first>=ids.size():
			first = maxi(0,first-PAGE)
	scroll = 0
	recipes.clear()
	for r in Book.RECIPES:
		if r.costs.has(id):
			recipes.append([r.output,r.station,r.costs,r.refill])
	if id in Pack.ROAST:
		recipes.append([Pack.ROAST[id],"Campfire",{id:1},false])
	for key in Pack.CATALOG:
		if Pack.CATALOG[key].repair.has(id):
			recipes.append([key,"Repair",Pack.CATALOG[key].repair,false])

	var known: Dictionary = field.crafting.discovered
	recipes.sort_custom(func(a: Array,b: Array) -> bool: return revealed_recipe(a,known) and not revealed_recipe(b,known))

func source(id: String) -> String:
	if SOURCES.has(id):
		return SOURCES[id]
	if id in Atlas.FLORA:
		return "Wild plant • "+Atlas.habitat(id)+". Defeat the wild plant and collect its drop."
	if id in Pack.Gourmet.DISHES:
		return "Cook at a Cooking Station. See Gourmet for ingredients."
	if id in Pack.ROAST.values():
		return "Press F at a lit fire while holding the raw meat."
	for plant in Atlas.FLORA:
		if Atlas.FLORA[plant][1]==id:
			return "Process "+Atlas.FLORA[plant][0]+" at the deconstructor. Habitat • "+Atlas.habitat(plant)+"."
	for key in Atlas.FAUNA:
		var info: Array = Atlas.FAUNA[key]
		if info[1]==id:
			return "Dropped by "+info[0]+" • "+Atlas.habitat(key)+"."
	for r in Book.RECIPES:
		if r.output==id and not r.refill:
			return "Made at the "+r.station.to_lower()+"." if r.station!="Pack" else "Craft by hand with C."
	return LEGACY

func cell(i: int) -> Rect2:
	return Rect2(30+(i%6)*53,115+floori(i/6.0)*46,48,41)

func button(ui: Control,box: Rect2,text: String,active := false) -> void:
	Art.panel(ui,box,9,Color("725033") if active else Art.INK)
	Art.label(ui,box.get_center(),text,Art.CREAM,14)

func badge(ui: Control,p: Vector2) -> void:
	ui.draw_circle(p,11,Art.INK)
	ui.draw_circle(p,9,Color("ffcd60"))
	ui.draw_string(ThemeDB.fallback_font,p+Vector2(-3,5),"!",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Art.INK)

func shortcut(size: Vector2) -> Rect2:
	return Rect2(168,size.y-58,36,36)

func shortcuts(ui: Control,field: Node) -> void:
	var box := shortcut(ui.size)
	var hover := box.has_point(ui.get_local_mouse_position())
	Art.rim(ui,box.get_center(),18,hover)
	Art.glyph(ui,"book",box.get_center(),1)
	if hover:
		Art.label(ui,box.get_center()-Vector2(0,34),"Field book",Art.CREAM,13)
	for id in field.crafting.discovered:
		if id in Pack.CATALOG and not field.read_items.has(id):
			badge(ui,box.get_center()+Vector2(13,-13))
			break

func icon(ui: Control,id: String,p: Vector2,scale: float,revealed := false) -> void:
	ui.draw_set_transform(ui.origin()+p,0,Vector2.ONE*scale)
	Icons.paint(ui,id,false,Color.WHITE if revealed or ui.field.crafting.discovered.has(id) else Color.BLACK)
	ui.draw_set_transform(ui.origin())

const PAPER := Color("f2deb0")
const RUST := Color("864523")
const OLIVE := Color("475333")
var tab := 0
var dish := ""
var variation := 0
const COOK := Rect2(405,396,331,44)
func combo(i: int) -> Rect2:
	return Rect2(404+(i%3)*114,217+floori(i/3.0)*43,108,38)

func tab_box(i: int,unlocked: bool) -> Rect2:
	var width := 80 if unlocked else 106
	return Rect2(30+i*width,73,width-5,30)

func meal_row(i: int) -> Rect2:
	return Rect2(29,115+i*42,315,38)

func select_dish(field: Node,id: String) -> void:
	dish = id
	var pot = field.crafting.gourmet
	var rows: Array = pot.options(id)
	variation = 0
	for i in rows.size():
		if pot.can_pay(field.bag,rows[i]):
			variation = i
			break

func gourmet_input(ui: Control,p: Vector2) -> void:
	var pot = ui.field.crafting.gourmet
	var i := 0
	for id in Pack.Gourmet.DISHES:
		if not pot.known.has(id):
			continue
		if meal_row(i).has_point(p):
			select_dish(ui.field,id)
			return
		i += 1
	if dish=="":
		return
	var rows: Array = pot.options(dish)
	if rows.is_empty():
		return
	for n in rows.size():
		if combo(n).has_point(p):
			variation = n
			return
	if COOK.has_point(p) and pot.start(ui.field,dish,rows[variation]):
		ui.show_page(0)

func gourmet_page(ui: Control,mouse: Vector2) -> void:
	var field = ui.field
	var pot = field.crafting.gourmet
	var i := 0
	for id in Pack.Gourmet.DISHES:
		if not pot.known.has(id):
			continue
		if dish=="":
			select_dish(field,id)
		var box := meal_row(i)
		ui.draw_rect(box,Color("885333" if id==dish else "66422f" if box.has_point(mouse) else "51392c"))
		icon(ui,id,box.position+Vector2(23,19),1.15,true)
		text(ui,78,140+i*42,Pack.CATALOG[id].title,15,Art.CREAM)
		for option in pot.options(id):
			if pot.can_pay(field.bag,option):
				text(ui,316,140+i*42,"✓",16,Art.SAGE)
				break
		i += 1
	if dish=="":
		paragraph(ui,182,"No dishes discovered yet. Gather berries and plant fiber to learn your first recipe.")
		paragraph(ui,279,"Once one player has found every ingredient, the whole party learns the dish.")
		return
	var rows: Array = pot.options(dish)
	if rows.is_empty():
		return
	variation %= rows.size()
	var price: Dictionary = rows[variation]
	icon(ui,dish,Vector2(430,68),2.0,true)
	text(ui,477,56,Pack.CATALOG[dish].title,19,Art.INK,260)
	text(ui,477,82,Pack.description(dish),15,OLIVE)
	ui.draw_line(Vector2(401,104),Vector2(742,104),Color("bb8950"),1)
	if rows.size()>1:
		text(ui,406,129,"Selected ingredients",13,RUST)
		for n in rows.size():
			var option: Dictionary = rows[n]
			var tile := combo(n)
			var ready: bool = pot.can_pay(field.bag,option)
			ui.draw_rect(tile,Color("b7cb80") if ready else Color("e6c997"))
			ui.draw_rect(tile,RUST if variation==n else OLIVE if tile.has_point(mouse) else Color("c09e70"),false,3 if variation==n else 1)
			var x := tile.position.x+20
			for key in option:
				for unit in option[key]:
					icon(ui,key,Vector2(x,tile.get_center().y),0.92,true)
					x += 33
			if not ready:
				ui.draw_rect(tile.grow(-3),Color("e6c99755"))
		text(ui,406,205,"Combinations",13,RUST)
		text(ui,601,205,"Green = ready",13,OLIVE)
	else:
		text(ui,406,148,"Ingredients",14,RUST)
	i = 0
	for key in price:
		var count: int = field.bag.total(key)
		var x := 458+i*113
		var y := 148 if rows.size()>1 else 218
		icon(ui,key,Vector2(x,y),0.92 if rows.size()>1 else 1.65,true)
		var title: String = Pack.CATALOG[key].title.trim_suffix(" Meat")
		var line := "%s %d/%d"%[title,count,price[key]]
		ui.draw_string(ThemeDB.fallback_font,Vector2(x-55,y+(29 if rows.size()>1 else 46)),line,HORIZONTAL_ALIGNMENT_CENTER,110,12,OLIVE if count>=price[key] else RUST)
		i += 1
	var label := "Cook meal   •   5 sec"
	if pot.left>0:
		label = "Already cooking"
	elif field.player.position.distance_to(field.nearest_station("kitchen_kit"))>field.station_reach:
		label = "Visit a Cooking Station"
	elif not pot.can_pay(field.bag,price):
		label = "Missing ingredients"
	button(ui,COOK,label,label.begins_with("Cook meal"))

func filter(field: Node,which: int) -> void:
	tab = which
	first = 0
	ids = catalog.filter(func(id: String) -> bool:
		return tab==0 or (field.crafting.discovered.has(id) and (tab==1 or not field.read_items.has(id))))

func text(ui: Control,x: int,y: int,value: String,px := 14,color := Art.INK,width := 336) -> void:
	ui.draw_string(ThemeDB.fallback_font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,width,px,color)

func paragraph(ui: Control,y: int,value: String) -> void:
	ui.draw_multiline_string(ThemeDB.fallback_font,Vector2(401,y),value,HORIZONTAL_ALIGNMENT_LEFT,342,14,3,Art.INK)

func draw_book(ui: Control) -> void:
	var field = ui.field
	var known: Dictionary = field.crafting.discovered
	var mouse: Vector2 = ui.get_local_mouse_position()-ui.origin()
	Art.panel(ui,Rect2(0,0,780,482),18,Color("462b20"))
	ui.draw_rect(Rect2(12,12,350,458),Color("32231e"))
	ui.draw_rect(Rect2(368,12,400,458),PAPER)
	for i in 6:
		ui.draw_rect(Rect2(368+i*3,12,3,458),Color("65361c",0.26-i*0.04))
	for y in [48,71,411,434]:
		ui.draw_line(Vector2(355,y),Vector2(378,y),Art.INK,6)
		ui.draw_line(Vector2(355,y-1),Vector2(378,y-1),Art.BRASS,3)
	text(ui,29,47,"Field book",23,Art.CREAM)
	text(ui,232,44,"%d / %d found"%[known.size(),catalog.size()],13,Art.SAGE)
	ui.draw_rect(Rect2(30,59,313,4),Color("675040"))
	ui.draw_rect(Rect2(30,59,313.0*known.size()/catalog.size(),4),Art.SAGE)
	var unlocked: bool = field.crafting.gourmet.found
	for i in (4 if unlocked else 3):
		var r := tab_box(i,unlocked)
		if tab==i or r.has_point(mouse):
			ui.draw_rect(r,Color("724931"))
		Art.label(ui,r.get_center(),["All","Found","Unread","Gourmet"][i],Art.CREAM if tab==i else Art.BRASS,13)
	if tab==3 and unlocked:
		gourmet_page(ui,mouse)
		return
	var caption := ""
	for i in mini(PAGE,ids.size()-first):
		var id: String = ids[first+i]
		var box := cell(i)
		var hover := box.has_point(mouse)
		if hover:
			caption = Pack.CATALOG[id].title if known.has(id) else "Undiscovered"
		ui.draw_rect(box,Color("966337") if selected==id else (Color("735441") if hover else Color("51392c") if known.has(id) else Color("614e3d")))
		if selected==id or hover:
			ui.draw_rect(box,Art.BRASS,false,2)
		icon(ui,id,box.get_center(),1.15)
		if known.has(id) and not field.read_items.has(id):
			badge(ui,box.position+Vector2(39,6))
	if ids.is_empty():
		Art.label(ui,Vector2(185,255),"No unread entries" if tab==2 else "Nothing discovered yet",Art.BRASS)
	if caption!="":
		Art.label(ui,Vector2(185,406),caption,Art.SAGE,13)
	var pages := maxi(1,ceili(float(ids.size())/PAGE))
	if pages>1:
		button(ui,Rect2(24,427,83,34),"Prev")
		button(ui,Rect2(265,427,83,34),"Next")
	Art.label(ui,Vector2(183,444),"%d  /  %d"%[1+floori(float(first)/PAGE),pages],Art.BRASS)
	if selected=="":
		ui.draw_circle(Vector2(569,173),45,Color("674432"))
		ui.draw_set_transform(ui.origin()+Vector2(569,173))
		Art.glyph(ui,"book",Vector2.ZERO,3)
		ui.draw_set_transform(ui.origin())
		text(ui,462,259,"Field encyclopedia",22,OLIVE)
		paragraph(ui,298,"Select a discovery to see where to find it and what it makes. Gold marks show unread entries.")
		return
	ui.draw_circle(Vector2(431,65),32,Color("dcb980"))
	icon(ui,selected,Vector2(431,65),1.8)
	text(ui,479,54,"FIELD NOTES",12,RUST)
	text(ui,479,80,Pack.CATALOG[selected].title,19,Art.INK,265)
	ui.draw_line(Vector2(401,108),Vector2(742,108),Color("bb8950"),1)
	var note: String = Atlas.PLANTED.get(selected,Pack.purpose(selected))
	if selected in Implants.PLANTS:
		note = "Main weapon socket • "+Implants.PLANTS[selected]+". Right-click a level 1 weapon to fit it."
	elif selected in Implants.MODS:
		var mod: Array = Implants.MODS[selected]
		note = "Secondary weapon socket • %d%% %s. Fit to a compatible implant from level 2."%[mod[1],"cooldown reduction" if mod[0]=="Cooldown" else mod[0].to_lower()]
	elif Pack.CATALOG[selected].damage>0:
		note += " "+Pack.description(selected,ui.arena.trials.attack_rate())
	paragraph(ui,134,note)
	text(ui,401,202,"WHERE TO FIND IT",12,RUST)
	paragraph(ui,224,source(selected))
	text(ui,401,280,"RELATED USES   /   %d"%recipes.size(),12,OLIVE)
	if recipes.is_empty():
		text(ui,401,319,"No further recipes",14,RUST)
	for i in mini(3,recipes.size()-scroll):
		var row: Array = recipes[i+scroll]
		var y := 310+i*43
		var result := Rect2(397,y-19,351,40)
		var revealed := revealed_recipe(row,known)
		ui.draw_rect(result,Color("d7b070") if known.has(row[0]) and result.has_point(mouse) else Color("e2c690"))
		icon(ui,row[0],Vector2(419,y),1.0,revealed)
		if not revealed:
			text(ui,443,y+5,"Undiscovered",13,RUST)
			continue
		var costs := PackedStringArray()
		for key in row[2]:
			costs.append("%d %s"%[row[2][key],Pack.CATALOG[key].title if known.has(key) else "?"])
		text(ui,443,y-2,Pack.CATALOG[row[0]].title+"  •  "+("Reload" if row[3] else row[1]),13,OLIVE,300)
		text(ui,443,y+14," + ".join(costs),11,Art.INK,300)
	if recipes.size()>3:
		button(ui,Rect2(388,427,79,27),"Up")
		button(ui,Rect2(662,427,79,27),"Down")
		text(ui,533,445,"%d–%d of %d"%[scroll+1,scroll+3,recipes.size()],13,RUST)

func paint(ui: Control) -> void:
	ui.draw_set_transform(ui.origin())
	if ui.page==7:
		draw_book(ui)
	else:
		Art.panel(ui,Rect2(144,52,492,374),20)
		Art.label(ui,Vector2(390,96),"Settings",Art.CREAM,25)
		for i in 2:
			var y := 175+i*88
			Art.label(ui,Vector2(270,y-29),["Music","Game sounds"][i],Art.SAGE,16)
			Art.label(ui,Vector2(534,y-29),"%d%%"%Pref.levels[i])
			var end := Vector2(210+Pref.levels[i]*2.4,y)
			ui.draw_line(Vector2(210,y),Vector2(570,y),Art.INK,12)
			ui.draw_line(Vector2(210,y),end,Art.BRASS,8)
			Art.rim(ui,end,11,true)
		button(ui,SKIP,"Skip tutorial   •   "+("On" if Pref.skip else "Off"),Pref.skip)
		Art.label(ui,Vector2(390,396),"Skipping removes guide arrows and crafting restrictions.",Art.CREAM,13)
	button(ui,CLOSE if ui.page==7 else Rect2(568,71,46,32),"X")

func input(ui: Control,e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
		ui.show_page(0)
		return
	if not e is InputEventMouse:
		return
	var p: Vector2 = e.position-ui.origin()
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and not e.pressed:
		if dragging>=0:
			Pref.save()
		dragging = -1
	if e is InputEventMouseButton and e.pressed:
		var wheel := int(e.button_index==MOUSE_BUTTON_WHEEL_DOWN)-int(e.button_index==MOUSE_BUTTON_WHEEL_UP)
		if ui.page==7 and wheel:
			if p.x<360 and not ids.is_empty():
				first = clampi(first+wheel*PAGE,0,floori(float(ids.size()-1)/PAGE)*PAGE)
			else:
				scroll = clampi(scroll+wheel,0,maxi(0,recipes.size()-3))
		if e.button_index!=MOUSE_BUTTON_LEFT:
			return
		if (CLOSE if ui.page==7 else Rect2(568,71,46,32)).has_point(p):
			ui.show_page(0)
		elif ui.page==8:
			if SKIP.has_point(p):
				Pref.skip = not Pref.skip
				Pref.save()
				ui.field.update_guide()
			for i in 2:
				if Rect2(195,156+i*88,390,38).has_point(p):
					dragging = i
		else:
			var unlocked: bool = ui.field.crafting.gourmet.found
			for i in (4 if unlocked else 3):
				if tab_box(i,unlocked).has_point(p):
					filter(ui.field,i)
					return
			if tab==3:
				gourmet_input(ui,p)
				return
			for i in mini(PAGE,ids.size()-first):
				if cell(i).has_point(p):
					choose(ui.field,ids[first+i])
					return
			for i in mini(3,recipes.size()-scroll):
				if Rect2(397,291+i*43,351,40).has_point(p):
					var product: String = recipes[scroll+i][0]
					if ui.field.crafting.discovered.has(product):
						filter(ui.field,1)
						first = floori(float(ids.find(product))/PAGE)*PAGE
						choose(ui.field,product)
					return
			if Rect2(24,427,83,34).has_point(p):
				first = maxi(0,first-PAGE)
			if Rect2(265,427,83,34).has_point(p) and first+PAGE<ids.size():
				first += PAGE
			if Rect2(388,427,79,27).has_point(p):
				scroll = maxi(0,scroll-1)
			if Rect2(662,427,79,27).has_point(p) and scroll+3<recipes.size():
				scroll += 1
	if dragging>=0:
		Pref.adjust(dragging,roundi((p.x-210)/2.4))
