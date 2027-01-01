extends Control

const Art = preload("res://scripts/hud_art.gd")

const Field = preload("res://scripts/foraging.gd")
const Book = preload("res://scripts/crafting.gd")
const Pack = preload("res://scripts/pack.gd")
const Icons = preload("res://scripts/icons.gd")
const INK := Art.PANEL
const MINT := Art.SAGE
const GOLD := Color("ffcc87")
const DIM := Color("d8c5ae")
const ALERT := Color("ff977c")
const ACTION := Rect2(308,320,336,38)
@onready var field: Field = $"../../Foraging"
var filters := preload("res://scripts/item_filter.gd").new()
var guided := -1
var choice := 0
var status := ""
var timer := 0.0
const RETURN := Rect2(305,7,202,31)
var history: Array[Dictionary] = []
var linked_station := ""
var ingredient_links := {}

func station_view() -> String:
	return field.active_station if linked_station=="" else linked_station

func ingredient_box(recipe: Book.Recipe,i: int) -> Rect2:
	if recipe.station=="Deconstructor":
		var columns := recipe.costs.size()
		var gap := minf(166.0,348.0/columns)
		var x := roundf(476+(i-(columns-1)*0.5)*gap)
		return Rect2(x-gap/2+8,53,gap-16,133)
	return Rect2(306,162+i*31,340,30)

func ingredient_at(p: Vector2) -> int:
	if choice<0:
		return -1
	var r: Book.Recipe = Book.RECIPES[choice]
	for i in r.costs.size():
		if ingredient_box(r,i).has_point(p):
			return ingredient_links.get(r.costs.keys()[i],-1)
	return -1

func follow_recipe(index: int) -> void:
	if index<0 or index==choice:
		return
	history.append({"index":choice,"query":filters.query,"tab":filters.tab,"station":linked_station})
	var target: Book.Recipe = Book.RECIPES[index]
	linked_station = target.station if target.station!="Pack" else ("Workbench" if field.active_station=="Workbench" else "Pack")
	filters.query = ""
	filters.tab = 0
	select_link(index)

func select_link(index: int) -> void:
	_filter(field.active_station)
	if index in rows:
		choice = index
		first = floori(rows.find(choice)/float(PAGE))*PAGE

func go_back() -> void:
	var last: Dictionary = history.pop_back()
	linked_station = last.station
	filters.tab = last.tab
	filters.query = last.query
	select_link(last.index)
	if last.index not in rows:
		filters.tab = 0
		filters.query = ""
		select_link(last.index)

const COLS := 5
const PAGE := COLS*5
var availability := {}
var preferred: Array[int] = []
const BACK := Rect2(16,321,46,32)
const FORWARD := Rect2(230,321,46,32)

func tile(n: int) -> Rect2:
	return Rect2(16+n%COLS*53,47+floori(float(n)/COLS)*53,49,49)

func turn(step: int) -> void:
	first = clampi(first+step*PAGE,0,floori((rows.size()-1)/float(PAGE))*PAGE)
	choice = rows[first]

var first := 0
var rows: Array[int] = []

func _ready() -> void:
	field.recipes_opened.connect(func(station: String) -> void:
		filters = preload("res://scripts/item_filter.gd").new()
		filters.crafting = true
		history.clear()
		linked_station = ""
		preferred.clear()
		choice = -1
		_filter(station,true))
	field.materials_changed.connect(_refresh)
	_filter("")

func _refresh() -> void:
	if field.crafting_open:
		_filter(field.active_station)

func _filter(station: String,opening := false) -> void:
	if field.crafting_open:
		field.update_guide()
	guided = -1 if not field.guiding() else field.guide.recipe_index
	if linked_station!="":
		station = linked_station
	ingredient_links.clear()
	rows.clear()
	availability.clear()
	var storage := field.reserve()
	var stations := field.stations()
	first = 0
	for i in Book.RECIPES.size():
		var recipe: Book.Recipe = Book.RECIPES[i]
		if recipe.refill or not field.crafting.unlocked(recipe):
			continue
		if not ingredient_links.has(recipe.output):
			ingredient_links[recipe.output] = i
		if recipe.station!=station and (recipe.station!="Pack" or station=="Deconstructor"):
			continue
		var words: String = recipe.title
		for id in recipe.costs:
			words += " "+Pack.CATALOG[id].title
		var ready_now := not field.guided_lock(i) and field.crafting.transact(recipe,field.bag,storage,stations,field.selected,false)==""
		if not filters.accepts(recipe.output,words,ready_now):
			continue
		availability[i] = ready_now
		rows.append(i)
	# Keep the order stable after crafting, even if a material runs out.
	if opening:
		for index in rows:
			if availability[index]:
				preferred.append(index)
	if not preferred.is_empty():
		var ordered: Array[int] = []
		for index in preferred:
			if index in rows:
				ordered.append(index)
		for index in rows:
			if index not in ordered:
				ordered.append(index)
		rows = ordered
	if guided in rows:
		rows.erase(guided)
		rows.push_front(guided)
		choice = guided
	elif not rows.has(choice):
		choice = -1 if rows.is_empty() else rows[0]
	first = maxi(0,floori(rows.find(choice)/float(PAGE))*PAGE)
	timer = 0

func origin() -> Vector2:
	return (size/2 - Vector2(336,196 if not field.guiding() else 212)).floor()

func _process(delta: float) -> void:
	visible = field.crafting_open and not get_tree().paused
	if visible:
		if guided!=(-1 if not field.guiding() else field.guide.recipe_index):
			_filter(field.active_station)
		timer -= delta
		queue_redraw()

func _input(event: InputEvent) -> void:
	if not field.crafting_open or get_tree().paused or not event.is_pressed() or event.is_echo():
		return
	if filters.input(event,origin()+Vector2(40,-35)):
		_filter(field.active_station)
		get_viewport().set_input_as_handled()
		return
	if not history.is_empty() and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and RETURN.has_point(event.position-origin()):
		go_back()
		get_viewport().set_input_as_handled()
		return
	if rows.is_empty():
		return
	var previous := choice
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if rows.size()>PAGE:
			turn(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = event.position - origin()
		var link := ingredient_at(p)
		if link>=0:
			follow_recipe(link)
		elif ACTION.has_point(p):
			make()
		elif rows.size()>PAGE and (BACK.has_point(p) or FORWARD.has_point(p)):
			turn(-1 if BACK.has_point(p) else 1)
		else:
			for n in mini(PAGE,rows.size()-first):
				if tile(n).has_point(p):
					choice = rows[first+n]
					break
		get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		match event.keycode:
			KEY_UP: choice = rows[posmod(rows.find(choice)-COLS,rows.size())] if rows.size()>COLS else rows[posmod(rows.find(choice)-1,rows.size())]
			KEY_DOWN: choice = rows[(rows.find(choice)+(COLS if rows.size()>COLS else 1))%rows.size()]
			KEY_LEFT: choice = rows[posmod(rows.find(choice)-1,rows.size())]
			KEY_RIGHT: choice = rows[(rows.find(choice)+1)%rows.size()]
			KEY_ENTER: make()
			_: return
		get_viewport().set_input_as_handled()
	if previous != choice and choice >= 0:
		first = floori(rows.find(choice)/float(PAGE))*PAGE

func make() -> void:
	if choice < 0:
		return
	var product: String = Book.RECIPES[choice].title
	var result := field.craft(choice)
	if result.is_empty() or filters.tab==6 or field.guiding():
		if result.is_empty() and field.guiding():
			filters.tab = 0
			filters.query = ""
		_filter(field.active_station)
	timer = 1.35 if result.is_empty() else 0.0
	status = "Completed   /   " + product

func label(x: float, y: float, text: String, color := Color.WHITE, height := 14) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,height,color)

func highlight(rect: Rect2,side: int) -> void:
	var gold := Color("ffdb74")
	draw_rect(rect.grow(1),gold,false,2)
	var tip := rect.get_center()+Vector2(side*(rect.size.x/2+5+sin(Time.get_ticks_msec()*0.007)*3),0)
	var arrow := PackedVector2Array([tip+Vector2(side*9,-7),tip,tip+Vector2(side*9,7)])
	draw_polyline(arrow,Art.INK,7)
	draw_polyline(arrow,gold,3)

func guidance() -> void:
	var text: String = field.guide.message
	if guided in rows:
		var step: Book.Recipe = Book.RECIPES[guided]
		var verb := "Mix" if step.station=="Deconstructor" else "Craft"
		if first>0:
			text = "Scroll to the top for "+step.title
		elif choice!=guided:
			text = "Select the highlighted recipe   •   "+step.title
		elif field.craft(guided,false).is_empty():
			text = "Choose "+verb+" or press Enter   •   "+step.title
			highlight(ACTION,1)
	elif guided>=0 and (filters.tab!=0 or filters.query!=""):
		text = "Choose All and clear the search to see your guide step"
	elif guided>=0 and field.crafting.unlocked(Book.RECIPES[guided]) and Book.RECIPES[guided].station!=field.active_station:
		var step: Book.Recipe = Book.RECIPES[guided]
		text = "Go to the "+step.station+" for "+step.title if step.station!="Pack" else "Press C away from the lab for "+step.title
	elif guided<0:
		text = "Esc to continue   •   "+text
	if text.is_empty():
		return
	Art.panel(self,Rect2(20,383,632,30),16,Art.INK)
	if $"../..".touch_enabled:
		text = field.guide.touch_tip(text)
	Art.prompt(self,Vector2(336,398),text,Color("ffdb74"),14)

func draw_mixer(recipe: Book.Recipe) -> void:
	var stock := field.reserve()
	var reason := field.craft(choice,false)
	var ready := reason.is_empty()
	var middle := 476.0
	var columns := recipe.costs.size()
	var spacing := minf(166.0,348.0/columns)
	for i in columns:
		var id: String = recipe.costs.keys()[i]
		var need: int = recipe.costs[id]
		var have := field.bag.total(id)+(stock.total(id) if stock!=null else 0)
		var hit := ingredient_box(recipe,i)
		var center := Vector2(hit.get_center().x,97)
		if id in ingredient_links:
			draw_arc(center,45,0,TAU,48,GOLD if hit.has_point(get_local_mouse_position()-origin()) else Color("ab884d"),2)
			Art.label(self,center+Vector2(40,-35),"↗",GOLD,15)
		var tone := MINT if have>=need else Color("988e86")
		if i>0:
			Art.label(self,center-Vector2(spacing/2,0),"+",GOLD,22)
		draw_circle(center,42,Art.INK)
		draw_circle(center,41,tone,false,2)
		draw_circle(center,36,tone.darkened(0.58),false,1)
		Icons.ui(self,id,center,have<need)
		var title: String = Pack.CATALOG[id].title
		var font_size := 13
		while font_size>10 and ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>spacing-3:
			font_size -= 1
		Art.label(self,center+Vector2(0,59),title,Art.CREAM,font_size)
		Art.label(self,center+Vector2(0,79),"%d / %d" % [have,need],MINT if have>=need else ALERT,14)
	draw_polyline(PackedVector2Array([Vector2(470,187),Vector2(476,193),Vector2(482,187)]),GOLD,2)
	Art.panel(self,Rect2(321,199,310,54),10,Art.INK)
	Icons.ui(self,recipe.output,Vector2(357,226))
	label(391,219,"RESULT",GOLD,11)
	label(391,240,"%s  ×%d" % [Pack.CATALOG[recipe.output].title,recipe.amount],Art.CREAM,15)
	$"../../Effects".bubbles(self,Vector2(618,238))
	Art.paragraph(self,Vector2(middle,265),Book.result_description(recipe),338,12)
	if timer>0 or not ready:
		Art.label(self,Vector2(middle,303),status if timer>0 else reason,MINT if timer>0 else ALERT,13)
	Art.panel(self,ACTION,9,MINT if ready else Color("59473b"))
	Art.prompt(self,ACTION.get_center(),"Enter  Mix" if ready and not $"../..".touch_enabled else "Mix",Art.CREAM if ready else DIM,16)

func _draw() -> void:
	if not field.crafting_open or get_tree().paused:
		return
	draw_set_transform(origin())
	Art.panel(self,Rect2(0,-44,672,420))
	filters.paint(self,Vector2(40,-35))
	label(20,31,"HAND CRAFTING" if station_view() in ["","Pack"] else station_view().to_upper(),MINT,17)
	if history.is_empty():
		label(306,30,"Pack + nearby chest" if field.reserve()!=null else "Pack only",GOLD)
	else:
		Art.panel(self,RETURN,7,Art.INK)
		Art.label(self,RETURN.get_center(),"<  Previous recipe",GOLD,14)
	if not $"../..".touch_enabled:
		Art.prompt(self,Vector2(599,23),"Esc Close",DIM,13)
	if field.guiding():
		guidance()
	if rows.is_empty():
		label(26,96,"No matching recipes yet",GOLD,19)
		label(26,134,"Discover each material once or try another filter.",DIM)
		var hint := "Gather tall grass. Braid 3 Plant Fiber into a cord."
		if field.active_station=="Workbench":
			hint = "Bring sticks, flint and braided cord for tools."
		elif field.active_station=="Deconstructor":
			hint = "Process plants, then mix their matter with enemy drops."
		label(26,168,hint)
		if timer>0:
			label(26,305,status,MINT)
		return
	var mouse := get_local_mouse_position()-origin()
	var hovered := ""
	for line in mini(PAGE,rows.size()-first):
		var i := rows[first+line]
		var r: Book.Recipe = Book.RECIPES[i]
		var box := tile(line)
		var locked := field.guided_lock(i)
		var ready: bool = availability.get(i,false)
		var hot := box.has_point(mouse)
		if hot:
			hovered = r.title
		draw_rect(box,Color("796043") if choice==i else Color("604636") if hot else Color("41442b") if ready else Art.INK)
		draw_rect(box,GOLD if choice==i or hot else MINT if ready else Color("705241"),false,2 if choice==i else 1)
		Icons.ui(self,r.output,box.get_center())
		if not ready:
			draw_rect(box.grow(-2),Color("291b1c70" if locked else "291b1c33"))
		else:
			var corner := box.end-Vector2(9,8)
			draw_polyline(PackedVector2Array([corner+Vector2(-4,0),corner+Vector2(-1,3),corner+Vector2(5,-4)]),MINT,2)
		if i==guided:
			highlight(box,-1)
	if rows.size()>PAGE:
		for btn in [BACK,FORWARD]:
			Art.panel(self,btn,7,Art.INK)
			Art.label(self,btn.get_center(),"<" if btn==BACK else ">",GOLD)
	Art.label(self,Vector2(146,337),hovered if hovered!="" else "%d / %d"%[1+floori(first/float(PAGE)),ceili(rows.size()/float(PAGE))] if rows.size()>PAGE else "✓  Ready to craft" if true in availability.values() else "Select a recipe",DIM,12)
	draw_rect(Rect2(290,47,1,308),Color("715741"))
	var recipe: Book.Recipe = Book.RECIPES[choice]
	if recipe.station=="Deconstructor":
		draw_mixer(recipe)
		return
	Icons.ui(self,recipe.output,Vector2(328,72))
	var product: String = Pack.CATALOG[recipe.output].title
	var title := product + "  ×" + str(recipe.amount)
	if recipe.refill:
		title = product+"  +%d" % recipe.amount
		var slot := field.bag.slots[field.selected]
		if slot.get("id") == recipe.output:
			label(308,274,"Selected   %d / %d" % [slot.ammo,Pack.CATALOG[recipe.output].ammo_capacity],DIM)
	if recipe.refill and field.bag.slots[field.selected].get("id") == recipe.output:
		var remaining: int = Pack.CATALOG[recipe.output].ammo_capacity - field.bag.slots[field.selected].ammo
		if remaining > 0 and remaining < recipe.amount:
			title = product+"  +%d" % remaining
	label(356,78,title,MINT,18)
	Art.paragraph(self,Vector2(476,95),Pack.purpose(recipe.output),334,13)
	label(308,151,"Ingredients",DIM,13)
	label(553,151,"Have / need",DIM,13)
	var ingredient_index := 0
	for id in recipe.costs:
		var hit := ingredient_box(recipe,ingredient_index)
		var row := hit.get_center().y+5
		if id in ingredient_links:
			draw_rect(hit,Color("72553e") if hit.has_point(mouse) else Color("493528"))
			label(625,row,">",GOLD,15)
		var count := field.bag.total(id)
		if field.reserve()!=null:
			count += field.chest.total(id)
		Icons.ui(self,id,Vector2(322,hit.get_center().y),false,Color.WHITE,28)
		label(344,row,Pack.CATALOG[id].title,GOLD if id in ingredient_links else Art.CREAM)
		label(558,row,"%d / %d" % [count,recipe.costs[id]],MINT if count>=recipe.costs[id] else ALERT)
		ingredient_index += 1
	var reason := field.craft(choice,false)
	if timer > 0:
		label(308,307,status,MINT)
	elif reason != "":
		label(308,307,reason,ALERT)
	Art.panel(self,ACTION,9,MINT if reason.is_empty() else Color("59473b"))
	Art.prompt(self,ACTION.get_center(),("Craft" if $"../..".touch_enabled else "Enter  Craft") if reason.is_empty() else "Unavailable",Art.CREAM if reason.is_empty() else DIM,16)
