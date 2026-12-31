extends Node2D

# Local, disposable test room. Never register these drops with the save or network.
const Pack = preload("res://scripts/pack.gd")
const Icons = preload("res://scripts/icons.gd")
const Art = preload("res://scripts/hud_art.gd")
const Avatar = preload("res://scripts/avatar.gd")
const PREV := Rect2(548,393,82,34)
const NEXT := Rect2(792,393,82,34)
const BOX := Rect2(672,458,78,64)
var chest := Pack.new(Pack.CATALOG.size())
var drops := []
var hero := Vector2(602,484)
var opened := true
var sheet := 0
var focus := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	position = ((get_parent().size-Vector2(928,530))*0.5).floor()
	var ids := Pack.CATALOG.keys()
	ids.sort_custom(func(a,b): return Pack.CATALOG[a].title<Pack.CATALOG[b].title)
	for i in ids.size():
		chest.slots[i] = Pack.make(ids[i])
		drops.append({"item":Pack.make(ids[i]),"pos":Vector2(41+i%12*40,81+floori(i/12.0)*42)})

func _process(delta: float) -> void:
	var dir := Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	if dir!=Vector2.ZERO:
		hero = (hero+dir.normalized()*150*delta).clamp(Vector2(16,77),Vector2(910,516))
		queue_redraw()

func slot(i: int) -> Vector2:
	return Vector2(576+i%6*54,138+floori(i/6.0)*54)

func at(p: Vector2) -> int:
	for i in drops.size():
		if p.distance_squared_to(drops[i].pos-Vector2(0,5))<361:
			return i
	if opened:
		for i in Pack.STORAGE:
			var index := sheet*Pack.STORAGE+i
			if index<drops.size() and Rect2(slot(i)-Vector2(26,26),Vector2(52,52)).has_point(p):
				return index
	return -1

func handle(event: InputEvent) -> void:
	var turn := 0
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE,KEY_F6:
				get_parent().show_page(2 if event.keycode==KEY_ESCAPE else 0)
				return
			KEY_LEFT: turn = -1
			KEY_RIGHT: turn = 1
			KEY_F: opened = not opened
	elif event is InputEventMouse:
		var p: Vector2 = event.position-position
		focus = at(p)
		if event is InputEventMouseButton and event.pressed:
			if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: turn = 1
			elif event.button_index==MOUSE_BUTTON_WHEEL_UP: turn = -1
			elif event.button_index==MOUSE_BUTTON_LEFT:
				if BOX.has_point(p): opened = not opened
				elif opened and NEXT.has_point(p): turn = 1
				elif opened and PREV.has_point(p): turn = -1
				elif focus>=0:
					opened = true
					sheet = floori(float(focus)/Pack.STORAGE)
	else:
		return
	if turn:
		opened = true
		sheet = posmod(sheet+turn,ceili(float(drops.size())/Pack.STORAGE))
		focus = -1
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(-position,get_parent().size),Color("929e54"))
	for i in 185:
		var p := Vector2(i*83%928,i*i*7%530)
		draw_rect(Rect2(p,Vector2(3,2)),Color("818e49"))
		draw_rect(Rect2(p+Vector2(4,-2),Vector2(2,3)),Color("b3bc66"))
	Art.panel(self,Rect2(10,6,908,42))
	Art.label(self,Vector2(107,27),"ITEM WORLD   ·   %d"%drops.size(),Art.SAGE,15)
	Art.label(self,Vector2(560,27),"WASD  Walk     F  Chest     Click  Locate     Esc  Back     F6  Exit",Art.CREAM,14)
	for i in drops.size():
		var point: Vector2 = drops[i].pos-Vector2(0,5)
		draw_set_transform(point)
		if i==focus:
			draw_circle(Vector2.ZERO,18,Color("ffefa9"),false,2)
		draw_rect(Rect2(-6,5,12,3),Color("45422455"))
		Icons.pickup(self,drops[i].item.id,false)
	draw_set_transform(BOX.get_center()+Vector2(0,15))
	preload("res://scripts/station_art.gd").paint(self,"chest_kit")
	draw_set_transform(hero.round()-Vector2(15,40))
	for x in [8,16]:
		draw_rect(Rect2(x,34,6,6),Avatar.PALETTE.b)
		draw_rect(Rect2(x,36,4,2),Avatar.PALETTE.s)
	for y in Avatar.COAT.size():
		for x in Avatar.COAT[y].length():
			var c: String = Avatar.COAT[y][x]
			if c!=".":
				draw_rect(Rect2(x*2,y*2,2,2),Avatar.PALETTE[c])
	draw_set_transform(Vector2.ZERO)
	if opened:
		Art.panel(self,Rect2(524,64,374,380))
		Art.label(self,Vector2(711,87),"Chest    ·    %d / %d"%[sheet+1,ceili(float(drops.size())/Pack.STORAGE)],Art.SAGE,16)
		for i in Pack.STORAGE:
			var index := sheet*Pack.STORAGE+i
			draw_rect(Rect2(slot(i)-Vector2(26,26),Vector2(52,52)),Color("99613e") if index==focus else Color("291c17"))
			if index<chest.slots.size():
				Icons.ui(self,chest.slots[index].id,slot(i))
		for button in [PREV,NEXT]:
			draw_rect(button,Color("785033"))
			Art.label(self,button.get_center(),"Previous" if button==PREV else "Next")
		Art.label(self,Vector2(711,410),"Wheel or arrows",Art.CREAM,13)
	Art.panel(self,Rect2(16,480,468,40))
	var hint := "Hover to compare ground and chest sizes"
	if focus>=0:
		var id: String = drops[focus].item.id
		var px := Icons.ui_rect(id,Vector2.ZERO).size
		var ground := Icons.pickup_rect(id).size
		hint = "%s    ·    Ground %d×%d    ·    Chest %d×%d"%[Pack.CATALOG[id].title,ground.x,ground.y,px.x,px.y]
	Art.label(self,Vector2(250,500),hint)
