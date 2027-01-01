extends Control

# This layer owns individual fingers. Only one non-gameplay finger can
# operate the existing pointer-driven menus at a time.
const Art = preload("res://scripts/hud_art.gd")
const Pack = preload("res://scripts/pack.gd")
const STICK := 60.0
const PREVIEW := 9999
@onready var world := $"../.."
@onready var player := $"../../Player"
@onready var controller := $"../../Player/Desktop"
@onready var field := $"../../Foraging"
@onready var arena := $"../../Combat"
@onready var garden := $"../../Garden"
@onready var pack := $"../../Overlay/PackUI"
@onready var guide := $"../../Overlay/Guide"
@onready var journal := $"../../Journal"

var move_id := -1
var attack_id := -1
var interact_id := -1
var pointer_id := -1
var pointer_position := Vector2.ZERO
var hold_left := 0.0
const PLANT_HOLD := 0.55
var plant_id := -1
var chosen: Node2D
var plant_start := Vector2.ZERO
var plant_time := 0.0
var action_label := "Gather"
var label_wait := 0.0
var movement := Vector2.ZERO
var aim_origin := Vector2.ZERO
var manual := Vector2.ZERO
var tap := false
var dash_pending := false
var weapon: Dictionary
var target: Node2D
var scan_at := 0
var buttons := {}
var forwarding := false
var last_mode := ""

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(layout)
	layout()

func layout() -> void:
	var safe := Rect2(Vector2.ZERO,size)
	if OS.has_feature("android"):
		var display := Rect2(DisplayServer.get_display_safe_area())
		if display.has_area():
			safe = safe.intersection(get_viewport().get_screen_transform().affine_inverse()*display)
	var left := Vector2(safe.position.x,safe.end.y)
	buttons = {
		"move":left+Vector2(106,-170),
		"attack":safe.end-Vector2(89,165),
		"dash":safe.end-Vector2(181,135),
		"use":safe.end-Vector2(83,258),
		"extra":safe.end-Vector2(175,222),
		"pause":Vector2(safe.end.x-153,safe.position.y+42),
		"back":safe.position+Vector2(40,40),
		"restart":safe.get_center()+Vector2(0,105)
	}
	queue_redraw()

func mode() -> String:
	if journal.panel.visible or (arena.coop!=null and arena.coop.menu.opened and guide.page!=8):
		return "menu"
	if $"../../Awakening".active:
		return "wake"
	if guide.page!=0 or field.opened or pack.choosing_plant:
		return "panel"
	if arena.survival.health<=0:
		return "ghost" if world.online else "dead"
	return "menu" if get_tree().paused else "play"

func cancel_attack() -> void:
	if not weapon.is_empty() and is_same(arena.charging,weapon):
		arena.charging = {}
		arena.charge = 0.0
	weapon = {}
	attack_id = -1
	tap = false
	manual = Vector2.ZERO
	target = null

func reset() -> void:
	clear_plant()
	cancel_attack()
	move_id = -1
	interact_id = -1
	movement = Vector2.ZERO
	dash_pending = false

func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		reset()
		pointer_id = -1
		pack.cancel_drag()
		guide.dragging_map = false
		queue_redraw()
	elif what==NOTIFICATION_WM_GO_BACK_REQUEST:
		back()

func _process(delta: float) -> void:
	var state := mode()
	if state!=last_mode:
		if state!="play":
			reset()
		last_mode = state
	if state=="play":
		label_wait -= delta
		if label_wait<=0:
			action_label = field.interaction_title()
			label_wait = 0.12
		if not is_instance_valid(chosen) or (chosen not in garden.allies and chosen not in garden.plants) or chosen.hp<=0 or garden.moving or garden.moving_fire:
			clear_plant()
		elif plant_id>=0:
			plant_time = minf(PLANT_HOLD,plant_time+delta)
			if plant_time>=PLANT_HOLD and chosen in garden.allies:
				var companion := chosen
				reset()
				guide.inspect_ally(companion)
	if hold_left>0:
		hold_left -= delta
		if hold_left<=0 and pointer_id>=0 and field.opened and guide.page==0 and pack.drag_bag!=null and not pack.dragging:
			pack.cancel_drag()
			pointer_id = -1
			mouse(pointer_position,true,MOUSE_BUTTON_RIGHT)
			mouse(pointer_position,false,MOUSE_BUTTON_RIGHT)
	queue_redraw()

func take_dash() -> bool:
	var consume := dash_pending and mode()=="play"
	dash_pending = false
	return consume

func nearest_hostile() -> Node2D:
	var nearest: Node2D
	var best := INF
	var view := get_viewport_rect()
	for group in [arena.enemies,garden.plants]:
		for unit in group:
			if unit is CharacterBody2D:
				if unit.life.current<=0 or unit.neutral() or (unit.boss and not unit.alerted):
					continue
			elif not unit.wild or unit.hp<=0:
				continue
			var distance: float = player.position.distance_squared_to(unit.position)
			if distance>=best or not view.has_point(unit.get_global_transform_with_canvas().origin):
				continue
			if garden.visible_target(player,unit):
				nearest = unit
				best = distance
	return nearest

func facing(walk: Vector2) -> Vector2:
	if attack_id<0 and not tap and weapon.is_empty():
		return walk
	if mode()!="play" or not is_same(weapon,field.bag.slots[field.selected]):
		cancel_attack()
		return walk
	# Keep aim through the release frame of a charged shot.
	var direction := manual
	if direction.is_zero_approx():
		var tick := Engine.get_physics_frames()
		if tick>=scan_at:
			target = nearest_hostile()
			scan_at = tick+6
		if is_instance_valid(target):
			direction = player.position.direction_to(target.position)
	if attack_id<0 and not tap:
		weapon = {}
		target = null
	return direction if not direction.is_zero_approx() else player.aim

func firing() -> bool:
	if not tap and attack_id<0:
		return false
	if mode()!="play" or not is_same(weapon,field.bag.slots[field.selected]):
		cancel_attack()
		return false
	tap = false
	return true

func back() -> void:
	reset()
	pointer_id = -1
	pack.cancel_drag()
	if guide.page!=0:
		guide.show_page(0)
	elif pack.choosing_plant:
		pack.choosing_plant = false
	elif field.opened:
		field._menu("")
	elif arena.coop!=null:
		arena.coop.menu.toggle()
	elif journal.panel.visible:
		journal.choose("back")
	elif garden.active:
		key(KEY_ESCAPE)
	elif not get_tree().paused:
		journal.open_menu()

func primary(index: int,point: Vector2) -> void:
	var slot: Dictionary = field.bag.slots[field.selected]
	var id: String = slot.get("id","")
	if garden.active:
		var point_to_build: Vector2 = garden.cursor()
		controller.approach(point_to_build,200,garden.finish_placement.bind(point_to_build))
	elif id!="" and Pack.CATALOG[id].damage>0:
		attack_id = index
		aim_origin = point
		manual = Vector2.ZERO
		scan_at = 0
		tap = true
		weapon = slot
	elif id=="compass":
		pack.choosing_plant = true
	elif id.begins_with("ally_"):
		if garden.summon(id.trim_prefix("ally_"),slot):
			field.bag.take(field.selected,1)
	elif id=="" and field.armor<=0:
		field.collect_nearest()
	else:
		field.eat()

func clear_plant() -> void:
	chosen = null
	plant_id = -1
	plant_time = 0

func plant_option(i: int) -> Rect2:
	var center: Vector2 = chosen.get_global_transform_with_canvas().origin
	var origin := (center-Vector2(112,110)).clamp(Vector2(8,8),size-Vector2(232,62))
	return Rect2(origin+Vector2(i*115,0),Vector2(109,50))

func hold_plant(index: int,point: Vector2,spot: Vector2) -> bool:
	var best := 26.0
	# Keep the original pet selected even if it moves during the hold.
	for pet in garden.allies:
		var distance := spot.distance_to(pet.position-Vector2(0,12))
		if pet.hp>0 and distance<best:
			chosen = pet
			best = distance
	for plant in garden.plants:
		if plant.wild or plant.kind not in Pack.Atlas.FLORA or plant.hp<=0:
			continue
		var gap := spot.distance_to(plant.position-Vector2(0,13))
		if gap<best:
			chosen = plant
			best = gap
	if not is_instance_valid(chosen):
		return false
	plant_id = index
	plant_start = point
	plant_time = 0
	return true

func press(index: int,point: Vector2) -> void:
	var state := mode()
	if state=="wake":
		$"../../Awakening".finish()
		return
	if state=="dead":
		if point.distance_to(buttons.restart)<44:
			get_tree().paused = false
			journal.restart()
		return
	if state=="panel" and point.distance_to(buttons.back)<32:
		back()
		return
	if state in ["panel","menu"]:
		if pointer_id<0:
			pointer_id = index
			pointer_position = point
			mouse(point,true)
			hold_left = 0.48 if pack.drag_bag!=null else 0.0
		return
	if is_instance_valid(chosen) and plant_time>=PLANT_HOLD:
		var action := KEY_M if plant_option(0).has_point(point) else (KEY_DELETE if plant_option(1).has_point(point) else KEY_NONE)
		if action!=KEY_NONE:
			var pos := chosen.position
			garden.pointer = chosen.get_global_transform_with_canvas().origin
			controller.approach(pos,200,garden.manage_at.bind(pos,action,chosen.get_instance_id()))
		clear_plant()
		return
	if point.distance_to(buttons.pause)<30:
		back()
		return
	if point.distance_to(buttons.move)<=STICK+20:
		if move_id<0:
			move_id = index
			drag(index,point)
		return
	if state=="ghost":
		return
	controller.stop_walk()
	if not arena.trials.offers.is_empty() and Rect2(size.x-184,137,174,32).has_point(point):
		reset()
		key(KEY_Y)
	elif arena.trials.needs_review() and Rect2(size.x-178,104,174,32).has_point(point):
		reset()
		key(KEY_L)
	elif not garden.allies.is_empty() and Rect2(size.x/2-144,27,288,32).has_point(point):
		key(KEY_J)
	elif point.distance_to(buttons.dash)<=39:
		dash_pending = true
	elif point.distance_to(buttons.attack)<=48:
		if attack_id<0:
			primary(index,point)
	elif point.distance_to(buttons.use)<=38:
		if interact_id<0:
			interact_id = index
			field.interact_nearby()
	elif point.distance_to(buttons.extra)<=35 and extra_title()!="":
		if garden.active:
			key(KEY_R)
		else:
			field.reload_or_repair()
	else:
		var slot: int = pack.slot_at(field.bag,point)
		if slot>=0:
			cancel_attack()
			pack.click(field.bag,slot,false,false)
			garden.equip()
		elif pack.shortcut_at(point)!="" or guide.book.shortcut(size).has_point(point):
			reset()
			mouse(point,true)
			mouse(point,false)
		else:
			var spot: Vector2 = player.get_canvas_transform().affine_inverse()*point
			if plant_id>=0 or (not garden.moving and not garden.moving_fire and hold_plant(index,point,spot)):
				return
			if garden.active:
				garden.pointer = point
				return
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_RIGHT
			if not garden.building_click(event,spot):
				field.clicked_resource(spot)

func drag(index: int,point: Vector2) -> void:
	if index==plant_id:
		if point.distance_to(plant_start)>16:
			clear_plant()
		return
	if index==move_id:
		var stick: Vector2 = point-buttons.move
		movement = stick.normalized()*clampf((stick.length()-8)/38,0,1)
	elif index==attack_id:
		manual = (point-aim_origin).normalized() if point.distance_to(aim_origin)>14 else Vector2.ZERO
	elif index==pointer_id:
		var event := InputEventMouseMotion.new()
		event.position = point
		event.relative = point-pointer_position
		pointer_position = point
		if hold_left>0 and point.distance_to(pack.drag_start)<10:
			return
		hold_left = 0
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		forward(event)

func release(index: int,point: Vector2,canceled: bool) -> void:
	if index==plant_id:
		plant_id = -1
		if canceled or plant_time<PLANT_HOLD:
			clear_plant()
		return
	if index==move_id:
		move_id = -1
		movement = Vector2.ZERO
	elif index==attack_id:
		attack_id = -1
		if canceled:
			cancel_attack()
	elif index==interact_id:
		interact_id = -1
	elif index==pointer_id:
		pointer_id = -1
		if hold_left>0 and point.distance_to(pack.drag_start)<10:
			point = pack.drag_start
		hold_left = 0
		if canceled:
			pack.cancel_drag()
			guide.dragging_map = false
		else:
			mouse(point,false)

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	forward(event)

func mouse(point: Vector2,down: bool,button_index := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button_index
	event.position = point
	event.pressed = down
	forward(event)

func forward(event: InputEvent) -> void:
	forwarding = true
	get_viewport().push_input(event,true)
	forwarding = false

func _input(event: InputEvent) -> void:
	if forwarding:
		return
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			press(event.index,event.position)
		else:
			release(event.index,event.position,event.canceled)
	elif event is InputEventScreenDrag:
		drag(event.index,event.position)
	elif OS.has_feature("editor") and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			press(PREVIEW,event.position)
		else:
			release(PREVIEW,event.position,false)
	elif OS.has_feature("editor") and event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		drag(PREVIEW,event.position)
	else:
		return
	get_viewport().set_input_as_handled()

func button(id: String,title: String,radius: float,down := false) -> void:
	var p: Vector2 = buttons[id]
	Art.rim(self,p,radius,down)
	if down:
		draw_circle(p,radius-5,Color("84512c"))
	Art.label(self,p,title,Art.CREAM,13 if title.length()>5 else 15)

func extra_title() -> String:
	if garden.active:
		return "Turn" if not garden.moving_fire and garden.TYPES[garden.choice] in Pack.Atlas.PANELS else ""
	var id: String = field.bag.slots[field.selected].get("id","")
	if id=="" or Pack.CATALOG[id].damage<=0:
		return ""
	return "Reload" if Pack.CATALOG[id].ammo_capacity>0 else "Repair"

func _draw() -> void:
	match mode():
		"panel":
			button("back","Back",29)
			return
		"dead":
			button("restart","Retry",39)
			return
		"menu","wake":
			return
	var center: Vector2 = buttons.move
	draw_circle(center,STICK,Color("24160e70"))
	draw_arc(center,STICK,0,TAU,48,Color("ffe3a7bc"),3,true)
	Art.rim(self,center+movement*39,24,move_id>=0)
	Art.rim(self,buttons.pause,24)
	for x in [-6,2]:
		draw_rect(Rect2(buttons.pause+Vector2(x,-9),Vector2(5,18)),Art.CREAM)
	if arena.survival.health<=0:
		return
	var id: String = field.bag.slots[field.selected].get("id","")
	var armed: bool = id!="" and Pack.CATALOG[id].damage>0
	var title := "Attack" if armed else ("Gather" if id=="" and field.armor<=0 else "Use")
	button("attack","Place" if garden.active else title,43,attack_id>=0)
	button("dash","Dash",33,player.dash_left>0)
	button("use","Revive" if arena.coop!=null and arena.coop.helping() else action_label,32,interact_id>=0)
	if is_instance_valid(chosen):
		center = chosen.get_global_transform_with_canvas().origin-Vector2(0,13)
		draw_arc(center,25,0,TAU,40,Art.INK,5)
		draw_arc(center,25,-PI/2,-PI/2+TAU*plant_time/PLANT_HOLD,40,Art.SAGE,3)
		if plant_time>=PLANT_HOLD:
			for i in 2:
				var rect := plant_option(i)
				Art.panel(self,rect,10,Art.INK)
				Art.label(self,rect.get_center(),["Move","Destroy"][i],Art.SAGE if i==0 else Color("ff9980"),16)
	var extra := extra_title()
	if extra!="":
		button("extra",extra,31)
	if attack_id>=0:
		var p: Vector2 = player.get_global_transform_with_canvas().origin
		if not manual.is_zero_approx():
			draw_line(p+manual*24,p+manual*64,Art.CREAM,3)
		elif is_instance_valid(target):
			draw_arc(target.get_global_transform_with_canvas().origin,22,0,TAU,24,Art.CREAM,2)
