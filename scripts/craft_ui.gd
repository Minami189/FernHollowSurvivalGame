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

const PAGE := 11
var first := 0
var rows: Array[int] = []

func _ready() -> void:
	field.recipes_opened.connect(func(station: String) -> void:
		filters = preload("res://scripts/item_filter.gd").new()
		filters.crafting = true
		_filter(station))
	field.materials_changed.connect(_refresh)
	_filter("")

func _refresh() -> void:
	if field.crafting_open:
		_filter(field.active_station)

func _filter(station: String) -> void:
	if field.crafting_open:
		field.update_guide()
	guided = -1 if field.summoned_once else field.guide.recipe_index
	rows.clear()
	first = 0
	for i in Book.RECIPES.size():
		var recipe: Book.Recipe = Book.RECIPES[i]
		if recipe.refill or not field.crafting.unlocked(recipe):
			continue
		var words: String = recipe.title
		for id in recipe.costs:
			words += " "+Pack.CATALOG[id].title
		var ready_now := filters.tab==6 and not field.guided_lock(i) and field.crafting.transact(recipe,field.bag,field.reserve(),field.stations(),field.selected,false)==""
		if not filters.accepts(recipe.output,words,ready_now):
			continue
		if recipe.station == station or (recipe.station == "Pack" and station != "Deconstructor"):
			rows.append(i)
	if guided in rows:
		rows.erase(guided)
		rows.push_front(guided)
		choice = guided
	elif not rows.has(choice):
		choice = -1 if rows.is_empty() else rows[0]
	first = maxi(0,rows.find(choice)-PAGE+1)
	timer = 0

func origin() -> Vector2:
	return (size/2 - Vector2(336,196 if field.summoned_once else 212)).floor()

func _process(delta: float) -> void:
	visible = field.crafting_open and not get_tree().paused
	if visible:
		if guided!=(-1 if field.summoned_once else field.guide.recipe_index):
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
	if rows.is_empty():
		return
	var previous := choice
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		first = clampi(first+(3 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -3),0,maxi(0,rows.size()-PAGE))
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = event.position - origin()
		if Rect2(16,48,264,mini(PAGE,rows.size())*26).has_point(p):
			choice = rows[first+floori((p.y-48)/26)]
		elif ACTION.has_point(p):
			make()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		match event.keycode:
			KEY_UP: choice = rows[posmod(rows.find(choice)-1,rows.size())]
			KEY_DOWN: choice = rows[(rows.find(choice)+1)%rows.size()]
			KEY_ENTER: make()
			_: return
		get_viewport().set_input_as_handled()
	if previous != choice and choice >= 0:
		first = clampi(first,maxi(0,rows.find(choice)-PAGE+1),rows.find(choice))

func make() -> void:
	if choice < 0:
		return
	var product: String = Book.RECIPES[choice].title
	var result := field.craft(choice)
	if filters.tab==6 or not field.summoned_once:
		if result.is_empty() and not field.summoned_once:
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
	Art.label(self,Vector2(336,398),text,Color("ffdb74"),14)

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
		var center := Vector2(roundf(middle+(i-(columns-1)*0.5)*spacing),97)
		var tone := MINT if have>=need else Color("988e86")
		if i>0:
			Art.label(self,center-Vector2(spacing/2,0),"+",GOLD,22)
		draw_circle(center,42,Art.INK)
		draw_circle(center,41,tone,false,2)
		draw_circle(center,36,tone.darkened(0.58),false,1)
		draw_set_transform(origin()+center,0,Vector2.ONE*2)
		Icons.paint(self,id,have<need)
		draw_set_transform(origin())
		var title: String = Pack.CATALOG[id].title
		var font_size := 13
		while font_size>10 and ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>spacing-3:
			font_size -= 1
		Art.label(self,center+Vector2(0,59),title,Art.CREAM,font_size)
		Art.label(self,center+Vector2(0,79),"%d / %d" % [have,need],MINT if have>=need else ALERT,14)
	draw_polyline(PackedVector2Array([Vector2(470,187),Vector2(476,193),Vector2(482,187)]),GOLD,2)
	Art.panel(self,Rect2(321,199,310,54),10,Art.INK)
	draw_set_transform(origin()+Vector2(357,226),0,Vector2.ONE*1.6)
	Icons.paint(self,recipe.output)
	draw_set_transform(origin())
	label(391,219,"RESULT",GOLD,11)
	label(391,240,"%s  ×%d" % [Pack.CATALOG[recipe.output].title,recipe.amount],Art.CREAM,15)
	$"../../Effects".bubbles(self,Vector2(618,238))
	Art.paragraph(self,Vector2(middle,265),Book.result_description(recipe),338,12)
	if timer>0 or not ready:
		Art.label(self,Vector2(middle,303),status if timer>0 else reason,MINT if timer>0 else ALERT,13)
	Art.panel(self,ACTION,9,MINT if ready else Color("59473b"))
	draw_string(ThemeDB.fallback_font,ACTION.position+Vector2(0,25),"Mix     /     Enter" if ready else "Mix",HORIZONTAL_ALIGNMENT_CENTER,ACTION.size.x,16,INK if ready else DIM)

func _draw() -> void:
	if not field.crafting_open or get_tree().paused:
		return
	draw_set_transform(origin())
	Art.panel(self,Rect2(0,-44,672,420))
	filters.paint(self,Vector2(40,-35))
	label(20,31,"HAND CRAFTING" if field.active_station == "" else field.active_station.to_upper(),MINT,17)
	label(306,30,"Pack + nearby chest" if field.reserve()!=null else "Pack only",GOLD)
	label(548,30,"C / Esc   Close" if field.active_station == "" else "F / Esc   Close",DIM)
	if not field.summoned_once:
		guidance()
	if rows.is_empty():
		label(26,96,"No matching recipes yet",GOLD,19)
		label(26,134,"Discover each material once or try another filter.",DIM)
		var hint := "Find sticks, flint and vines to make a workbench."
		if field.active_station=="Workbench":
			hint = "Bring sticks, flint and vines for tools."
		elif field.active_station=="Deconstructor":
			hint = "Process plants, then mix their matter with enemy drops."
		label(26,168,hint)
		if timer>0:
			label(26,305,status,MINT)
		return
	label(20,356,"Scroll / arrows    %d–%d of %d" % [first+1,mini(first+PAGE,rows.size()),rows.size()],DIM,13)
	for line in mini(PAGE,rows.size()-first):
		var i := rows[first+line]
		var r: Book.Recipe = Book.RECIPES[i]
		var y := 48+line*26
		var state := field.crafting.transact(r,field.bag,field.reserve(),field.stations(),field.selected,false)
		var locked := field.guided_lock(i)
		var ready_now := state.is_empty() and not locked
		if choice == i:
			draw_rect(Rect2(16,y,264,25),Color("645035"))
			draw_rect(Rect2(16,y,3,25),MINT)
		if i==guided:
			highlight(Rect2(16,y,264,24),-1)
		draw_string(ThemeDB.fallback_font,Vector2(28,y+18),r.title,HORIZONTAL_ALIGNMENT_LEFT,188,13,DIM if locked else MINT if ready_now else Color.WHITE)
		if locked:
			label(219,y+19,"Locked",DIM,12)
			continue
		label(219,y+19,"Ready" if ready_now else ("Short" if state.begins_with("Need more") else "Check"),MINT if ready_now else GOLD,12)
	draw_rect(Rect2(290,47,1,308),Color("715741"))
	var recipe: Book.Recipe = Book.RECIPES[choice]
	if field.active_station=="Deconstructor":
		draw_mixer(recipe)
		return
	draw_set_transform(origin()+Vector2(328,72))
	Icons.paint(self,recipe.output)
	draw_set_transform(origin())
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
	var available := recipe.station == "Pack" or field.stations().has(recipe.station)
	label(308,106,Pack.purpose(recipe.output),Art.CREAM,12)
	label(308,128,recipe.station + ("   /   In reach" if available else "   /   Out of reach"),GOLD if available else ALERT,12)
	label(308,151,"MATERIALS",DIM,12)
	label(541,151,"HAVE / NEED",DIM,12)
	var row := 181
	for id in recipe.costs:
		var count := field.bag.total(id)
		if field.reserve()!=null:
			count += field.chest.total(id)
		draw_set_transform(origin()+Vector2(322,row-5),0,Vector2(0.8,0.8))
		Icons.paint(self,id)
		draw_set_transform(origin())
		label(344,row,Pack.CATALOG[id].title)
		label(558,row,"%d / %d" % [count,recipe.costs[id]],MINT if count>=recipe.costs[id] else ALERT)
		row += 28
	var reason := field.craft(choice,false)
	if timer > 0:
		label(308,307,status,MINT)
	elif reason != "":
		label(308,307,reason,ALERT)
	draw_rect(ACTION,MINT if reason.is_empty() else Color("715741"))
	$"../../Effects".bubbles(self,Vector2(610,291))
	label(410,344,"Craft    /    Enter" if reason.is_empty() else "Unavailable",INK if reason.is_empty() else DIM,16)
