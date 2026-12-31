extends RefCounted

const Pack = preload("res://scripts/pack.gd")
const Atlas = preload("res://scripts/atlas.gd")
var query := ""
var editing := false
var tab := 0
var crafting := false
const TYPES := ["All","Gear","Food","Plants","Building","Parts"]

func accepts(id: String,words := "",ready := false) -> bool:
	var item: Resource = Pack.CATALOG[id]
	if query!="" and not (item.title+" "+words).to_lower().contains(query.to_lower()):
		return false
	if tab==0:
		return true
	if tab==6:
		return ready
	var category := 5
	if id=="compass" or item.damage>0 or item.durability>0:
		category = 1
	elif item.nutrition>0 or id in Pack.HEAL:
		category = 2
	elif id in Atlas.FLORA or id.begins_with("ally_"):
		category = 3
	elif id in Atlas.KITS or id in ["post","light_wire"]:
		category = 4
	return category==tab

func input(event: InputEvent,origin: Vector2) -> bool:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var point: Vector2 = event.position-origin
		editing = Rect2(0,0,162,30).has_point(point)
		if editing:
			if point.x>138:
				query = ""
			return true
		if Rect2(168,0,59*(7 if crafting else 6),30).has_point(point):
			tab = floori((point.x-168)/59)
			return true
	if event is InputEventKey and event.pressed:
		if not editing:
			editing = event.keycode==KEY_SLASH
			return editing
		match event.keycode:
			KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER: editing = false
			KEY_BACKSPACE: query = query.left(maxi(0,query.length()-1))
			_:
				if event.unicode>=32 and event.unicode<127 and query.length()<20:
					query += String.chr(event.unicode)
		return true
	return false

func paint(canvas: Control,origin: Vector2) -> void:
	var font := ThemeDB.fallback_font
	var gold := Color("ffe199")
	canvas.draw_rect(Rect2(origin,Vector2(162,30)),Color("281e1b"))
	canvas.draw_rect(Rect2(origin,Vector2(162,30)),gold if editing else Color("80684e"),false,1)
	var text := query.right(15)+("|" if editing else "")
	canvas.draw_string(font,origin+Vector2(8,20),text if text!="" else "/  Search",HORIZONTAL_ALIGNMENT_LEFT,128,13,Color("ffedd1"))
	canvas.draw_string(font,origin+Vector2(141,20),"×",HORIZONTAL_ALIGNMENT_LEFT,-1,15,gold)
	for i in (7 if crafting else 6):
		var p := origin+Vector2(168+i*59,0)
		if i==tab:
			canvas.draw_rect(Rect2(p,Vector2(58,30)),Color("795032"))
			canvas.draw_rect(Rect2(p+Vector2(0,28),Vector2(58,2)),gold)
		canvas.draw_string(font,p+Vector2(0,20),"Ready" if i==6 else TYPES[i],HORIZONTAL_ALIGNMENT_CENTER,58,12,gold if tab==i else Color("ebd9bc"))
