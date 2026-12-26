extends RefCounted

const I = preload("res://scripts/implants.gd")
const Pack = preload("res://scripts/pack.gd")
const Icons = preload("res://scripts/icons.gd")
const Art = preload("res://scripts/hud_art.gd")
const GOLD := Color("ffcf82")
const CENTERS := [Vector2(-108,76),Vector2(-144,-12),Vector2(-104,-82),Vector2(-40,-129)]
var weapon := {}
var status := ""
var modifiers := false
var selected := -1
var bag: RefCounted

func open(stack: Dictionary,inventory: RefCounted) -> void:
	weapon = stack
	bag = inventory
	selected = -1
	modifiers = stack.has("implant") and stack.get("implant")!="glow"
	status = "Select the glowing socket, then a compatible drop" if stack.get("socket_tip",false) else ""

func options() -> Array:
	var rows := I.MODS.keys() if modifiers else I.PLANTS.keys()
	var have := []
	var missing := []
	for id in rows:
		if bag.total(id)>0:
			have.append(id)
		else:
			missing.append(id)
	return have+missing

func input(ui: Control,event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE,KEY_E]:
		ui.show_page(0)
	if not event is InputEventMouseButton or not event.pressed:
		return
	var p: Vector2 = event.position-ui.size*0.5
	if event.button_index==MOUSE_BUTTON_RIGHT or not Rect2(-435,-235,870,470).has_point(p) or Rect2(387,-234,46,44).has_point(p):
		ui.show_page(0)
		return
	if event.button_index!=MOUSE_BUTTON_LEFT:
		return
	for i in 4:
		if p.distance_to(CENTERS[i])<=(43 if i==0 else 25):
			if i>=I.level(weapon):
				status = "Unlocks at level %d"%(i+1)
			else:
				selected = i
				modifiers = i>0
				status = "Choose a drop for the highlighted socket" if i==0 or weapon.has("implant") else "Install a plant in the level 1 socket first"
			ui.queue_redraw()
			return
	if Rect2(26,-207,350,35).has_point(p):
		selected = -1
		modifiers = p.x>201
		status = ""
	for i in options().size():
		if Rect2(28,-165+i*31,377,30).has_point(p):
			var id: String = options()[i]
			status = I.install(weapon,id,ui.field.bag,selected)
			if status.begins_with("Installed"):
				selected = -1
			if weapon.get("implant")==id:
				modifiers = true
	ui.queue_redraw()

func icon(ui: Control,id: String,p: Vector2,zoom: float) -> void:
	ui.draw_set_transform(ui.size*0.5+p,0,Vector2.ONE*zoom)
	Icons.paint(ui,id)
	ui.draw_set_transform(ui.size*0.5)

func paint(ui: Control) -> void:
	ui.draw_set_transform(ui.size*0.5)
	Art.panel(ui,Rect2(-435,-235,870,470),20)
	var lv := I.level(weapon)
	var hue := Color(I.TINT[lv])
	var main: String = weapon.get("implant","")
	var mods: Array = weapon.get("mods",[])
	Art.label(ui,Vector2(-207,-201),Pack.CATALOG[weapon.id].title+"   •   Lv %d"%lv,hue,21)
	ui.draw_line(Vector2(6,-204),Vector2(6,177),Color("805739"),2)
	Art.label(ui,Vector2(406,-211),"×",Art.CREAM,25)
	for i in 2:
		var rect := Rect2(26+175*i,-207,170,33)
		Art.panel(ui,rect,9,Color("775537") if modifiers==(i==1) else Art.INK)
		Art.label(ui,rect.get_center(),["Plant implant","Enemy modifiers"][i],GOLD,15)
	for i in range(1,4):
		ui.draw_line(CENTERS[i-1],CENTERS[i],Color("81583a"),3)
	for i in 4:
		var p: Vector2 = CENTERS[i]
		var tint := hue if lv>i else Color("886951")
		var id: String = main if i==0 else mods[i-1] if i<=mods.size() else ""
		var radius := 43 if i==0 else 25
		if selected==i or (selected<0 and weapon.get("socket_tip",false) and i==(I.level(weapon)-1 if main!="" else 0)):
			ui.draw_circle(p,radius+5,GOLD,false,2)
		ui.draw_circle(p,radius,Art.INK)
		ui.draw_circle(p,radius,tint,false,3)
		if id!="":
			icon(ui,id,p,2.4 if i==0 else 1.6)
		else:
			Art.label(ui,p,"+" if lv>i else str(i+1),tint,21)
		Art.label(ui,p+Vector2(-radius-27,0),"Lv %d"%(i+1),tint,12)
	icon(ui,weapon.id,Vector2(-312,-26),6.5)
	Art.label(ui,Vector2(-310,60),"Right-click or Esc to close",Art.CREAM,12)
	Art.label(ui,Vector2(-211,144),Pack.description(weapon.id,ui.get_node("../../Combat").trials.attack_rate()),Art.CREAM,14)
	var ratio: float = 1.0 if lv==4 else float(weapon.get("xp",0)-I.XP[lv])/(I.XP[lv+1]-I.XP[lv])
	ui.draw_rect(Rect2(-390,162,356,6),Art.INK)
	ui.draw_rect(Rect2(-390,162,356*ratio,6),hue)
	Art.label(ui,Vector2(-211,187),"Mastered" if lv==4 else "%d / %d XP   •   +1 per enemy hit"%[weapon.get("xp",0)-I.XP[lv],I.XP[lv+1]-I.XP[lv]],hue,14)
	for i in options().size():
		var id: String = options()[i]
		var pos := Vector2(28,-165+i*31)
		var have: int = ui.field.bag.total(id)
		var ok: bool = I.allows(main,id) if modifiers else main=="" and (id!="pulp" or Pack.CATALOG[weapon.id].ammo_capacity>0)
		var hover := Rect2(pos,Vector2(377,30)).has_point(ui.get_local_mouse_position()-ui.size*0.5)
		if hover or main==id:
			ui.draw_rect(Rect2(pos,Vector2(377,30)),Color("785336"))
		icon(ui,id,pos+Vector2(14,15),1.1)
		if have==0:
			ui.draw_rect(Rect2(pos,Vector2(30,30)),Color("43372bcc"))
		var title: String = Pack.CATALOG[id].title+"   •   %s %d%%"%I.MODS[id] if modifiers else I.PLANTS[id]
		ui.draw_string(ThemeDB.fallback_font,pos+Vector2(32,20),title,HORIZONTAL_ALIGNMENT_LEFT,317,14,Art.CREAM if have and ok else Color("98918c"))
		Art.label(ui,pos+Vector2(361,15),str(have),Art.SAGE if have else Color("bb937c"),13)
	if modifiers:
		Art.label(ui,Vector2(212,83),I.PLANTS.get(main,"Choose a plant at level 1"),GOLD,14)
		for i in 3:
			var k: String = ["Chance","Potency","Cooldown"][i]
			Art.label(ui,Vector2(212,110+i*23),"%s   %+.0f%%"%[k,100*(I.scale(weapon,k)-1)],Art.CREAM,13)
	Art.label(ui,Vector2(0,211),status if status!="" else "Select a socket, then a drop   •   Replaced drops return to your pack   •   G activates abilities",GOLD,14)
