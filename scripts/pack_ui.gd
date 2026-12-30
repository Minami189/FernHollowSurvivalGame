extends Control

const Field = preload("res://scripts/foraging.gd")
const Pack = preload("res://scripts/pack.gd")
const Icons = preload("res://scripts/icons.gd")
const Art = preload("res://scripts/hud_art.gd")
const INK := Art.INK
const MINT := Art.SAGE
const GOLD := Color("ffcb82")
@onready var field: Field = $"../../Foraging"
const Implants = preload("res://scripts/implants.gd")
var toast := ""
var toast_left := 0.0
var last_selected := 0
var choosing_plant := false
var compass_point := Vector2.INF
var compass_tick := 0.0

func compass_equipped() -> bool:
	return not field.opened and $"../Guide".page==0 and field.bag.slots[field.selected].get("id","")=="compass"

func plant_row(i: int) -> Rect2:
	return Rect2(size*0.5+Vector2(-200+204*(i%2),-110+40*floori(i/2.0)),Vector2(196,36))

var monsters := false
var scan_left := 0.0
var remote_target := ""
var remote_point := Vector2.INF
var query_left := 0.0

func targets() -> Array:
	return Pack.Atlas.TRACKABLE if monsters else Pack.Atlas.FLORA.keys()

func tab_box(index: int) -> Rect2:
	return Rect2(plant_row(index).position-Vector2(0,42),Vector2(196,34))

func matching_drop(id: String) -> String:
	return Pack.Atlas.FAUNA[id][1] if id in Pack.Atlas.TRACKABLE else Pack.Atlas.FLORA[id][1]

func target_title(id: String) -> String:
	return Pack.Atlas.FAUNA[id][0] if id in Pack.Atlas.TRACKABLE else Pack.CATALOG[id].title

func sighted(id: String) -> bool:
	if id in Pack.Atlas.TRACKABLE:
		return field.learned.has("seen_"+id) or field.crafting.discovered.has(matching_drop(id))
	return field.learned.has("seen_"+id) or field.crafting.discovered.has(id)

func remaining_track() -> int:
	return maxi(0,ceili(field.bag.slots[field.selected].get("track_until",0.0)-field.world_seconds()))

func known_target() -> String:
	var id: String = field.bag.slots[field.selected].get("target_plant","")
	return id if (id in Pack.Atlas.FLORA or id in Pack.Atlas.TRACKABLE) and sighted(id) and remaining_track()>0 else ""

func track_plant() -> void:
	compass_point = Vector2.INF
	var id := known_target()
	if id=="":
		return
	if id in Pack.Atlas.TRACKABLE:
		if field.guest():
			if query_left<=0 or remote_target!=id:
				remote_target = id
				query_left = 0.5
				field.network().locate.rpc_id(1,id)
			compass_point = remote_point
		else:
			compass_point = nearest_monster($"../../Combat",id,field.player.position)
		return
	var best := INF
	for plant in $"../../Garden".plants:
		if plant.wild and plant.hp>0 and plant.kind==id:
			var d: float = field.player.position.distance_squared_to(plant.position)
			if d<best:
				best = d
				compass_point = plant.position

static func nearest_monster(arena: Node,id: String,origin: Vector2) -> Vector2:
	var point := Vector2.INF
	for foe in arena.enemies:
		if foe.species==id and foe.life.current>0 and origin.distance_squared_to(foe.position)<origin.distance_squared_to(point):
			point = foe.position
	if not point.is_finite():
		for den in arena.wild.dens:
			if den.species==id and den.hp>0 and origin.distance_squared_to(den.pos)<origin.distance_squared_to(point):
				point = den.pos
	return point

func compass_input(event: InputEvent) -> bool:
	if not compass_equipped():
		return false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_X:
			choosing_plant = not choosing_plant
			return true
		if choosing_plant and event.keycode==KEY_ESCAPE:
			choosing_plant = false
			return true
	if choosing_plant and event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT:
			for tab in 2:
				if tab_box(tab).has_point(event.position):
					monsters = tab==1
					return true
			for i in targets().size():
				if plant_row(i).has_point(event.position):
					var kind: String = targets()[i]
					if not sighted(kind):
						return true
					if known_target()==kind:
						choosing_plant = false
						return true
					var cost: String = matching_drop(kind)
					if not field.bag.spend(cost,1):
						field.tell("Need 1 "+Pack.CATALOG[cost].title)
						return true
					field.bag.slots[field.selected].target_plant = kind
					field.bag.slots[field.selected].track_until = field.world_seconds()+field.session.state.tuning.cycle_seconds
					remote_point = Vector2.INF
					query_left = 0
					track_plant()
					break
		choosing_plant = false
		return true
	return false

func draw_compass() -> void:
	var id := known_target()
	if choosing_plant:
		Art.panel(self,Rect2(size*0.5-Vector2(214,163),Vector2(428,326)))
		for tab in 2:
			var rect := tab_box(tab)
			draw_rect(rect,Art.BRASS if tab==int(monsters) else Art.INK)
			Art.label(self,rect.get_center(),["Plants","Monsters"][tab],Art.CREAM,15)
		var i := 0
		for kind in targets():
			var box := plant_row(i)
			var known := sighted(kind)
			var hover := known and box.has_point(get_local_mouse_position())
			draw_rect(box,Art.BRASS if hover else Art.INK)
			draw_set_transform(box.position+Vector2(21,18))
			Icons.paint(self,matching_drop(kind) if monsters else kind,false,Color.WHITE if known else Color.BLACK)
			draw_set_transform(Vector2.ZERO)
			var caption: String = target_title(kind) if known else "Undiscovered"
			Art.label(self,box.get_center()+Vector2(15,-7 if known else 0),caption,(MINT if kind==id else Art.CREAM) if known else Art.BRASS,13)
			if known:
				var part: String = matching_drop(kind)
				var cost: String = field.recovery_text(remaining_track()) if kind==id else "1 "+Pack.CATALOG[part].title
				Art.label(self,box.get_center()+Vector2(15,8),cost,MINT if kind==id or field.bag.total(part)>0 else Color("ffa589"),11)
			i += 1
		Art.prompt(self,plant_row(i).get_center(),"X Close • 1 day",GOLD,13)
		return
	var label := "X / Click   Choose target"
	if id!="":
		label = "X / Click   "+target_title(id)+"  •  "+field.recovery_text(remaining_track())
		if Pack.Atlas.in_cave(field.player.position) and id!="queen":
			label += "  •  Return to surface"
		elif not compass_point.is_finite():
			label += "  •  None nearby" if id in Pack.Atlas.TRACKABLE else "  •  None growing"
		else:
			var destination: Vector2 = Pack.Atlas.LAIRS[1] if Pack.Atlas.in_cave(compass_point) and not Pack.Atlas.in_cave(field.player.position) else compass_point
			var offset := destination-field.player.position
			label += "  •  %d units" % roundi(offset.length())
			var origin := field.player.get_global_transform_with_canvas().origin
			var dir := offset.normalized()
			var p := origin+dir*67
			var side := dir.orthogonal()
			var arrow := PackedVector2Array([p-dir*10-side*9,p+dir*9,p-dir*10+side*9,p-dir*5])
			draw_circle(p,17,Art.INK)
			draw_arc(p,16,0,TAU,32,GOLD,2)
			if offset.length()>1:
				draw_colored_polygon(arrow,MINT)
	Art.prompt(self,Vector2(size.x/2,98),label,GOLD,14)

func announce(stack: Dictionary) -> void:
	if not stack.is_empty():
		toast = Pack.CATALOG[stack.id].title
		toast_left = 3.5

var filters := preload("res://scripts/item_filter.gd").new()

func filter_origin() -> Vector2:
	return size*0.5-Vector2(261,188 if field.storing else 123)

func excluded(stack: Dictionary) -> bool:
	return field.opened and not field.crafting_open and not stack.is_empty() and not filters.accepts(stack.id)

var source: Pack
var index := -1
var split := false
var drag_bag: Pack
var drag_from := -1
var drag_open := false
var dragging := false
var drag_start := Vector2.ZERO
var drag_point := Vector2.ZERO
var drag_stack := {}

func cancel_drag() -> void:
	drag_bag = null
	drag_from = -1
	dragging = false
	drag_stack = {}

func slot_at(bag: Pack, point: Vector2) -> int:
	if bag==field.chest and not field.storing:
		return -1
	for i in bag.slots.size() if field.opened else Pack.BAR:
		# Include the narrow gutter between adjacent slots.
		if box(i,bag==field.chest).grow(2).has_point(point):
			return i
	return -1

func update_drag(event: InputEvent) -> bool:
	if drag_bag==null:
		return false
	if field.opened!=drag_open or field.crafting_open or get_tree().paused or (drag_bag!=field.bag and (not field.storing or drag_bag!=field.chest)) or not is_same(drag_bag.slots[drag_from],drag_stack):
		cancel_drag()
		return false
	if event is InputEventMouseMotion:
		drag_point = event.position
		dragging = dragging or drag_point.distance_to(drag_start)>=4
		if dragging:
			source = null
		return true
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		if dragging or event.position.distance_to(drag_start)>=4:
			source = null
			var outside := true
			for bag: Pack in [field.bag,field.chest]:
				var target := slot_at(bag,event.position)
				if target>=0:
					outside = false
					if excluded(bag.slots[target]):
						break
					if drag_bag.move(drag_from,bag,target) and bag==field.bag and target<Pack.BAR:
						field.selected = target
					break
			if outside and drag_bag==field.bag and not box(0,false).merge(box(Pack.BAR-1,false)).grow(7).has_point(event.position):
				if not field.opened or not pack_panel().has_point(event.position):
					field.spawn_drop(field.bag.take(drag_from,drag_stack.count),field.player.position+field.player.aim*22)
		else:
			click(drag_bag,drag_from,false,false)
		cancel_drag()
		return true
	if event is InputEventMouseButton and event.pressed:
		cancel_drag()
	return false

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_PAUSED:
		cancel_drag()
		source = null

func _process(_delta: float) -> void:
	query_left -= _delta
	scan_left -= _delta
	if scan_left<=0 and field.session.state.health>0:
		scan_left = 0.25
		var view := get_viewport_rect()
		for foe in $"../../Combat".enemies:
			if foe.species in Pack.Atlas.TRACKABLE and foe.life.current>0 and view.has_point(foe.get_global_transform_with_canvas().origin) and $"../../Garden".illuminated(foe.position):
				field.learned["seen_"+str(foe.species)] = true
	if compass_equipped():
		compass_tick -= _delta
		if compass_tick<=0 or field.selected!=last_selected:
			track_plant()
			compass_tick = 0.2
	else:
		choosing_plant = false
		compass_tick = 0
	if field.selected!=last_selected:
		last_selected = field.selected
		announce(field.bag.slots[last_selected])
	toast_left = maxf(0,toast_left-_delta)
	if not field.opened or field.crafting_open:
		filters.editing = false
		filters.query = ""
		filters.tab = 0
	if field.crafting_open or not field.opened or (source != field.bag and (not field.storing or source != field.chest)):
		source = null
	visible = not get_tree().paused
	queue_redraw()

func box(i: int, storage: bool) -> Rect2:
	var p := Vector2(size.x/2-216,size.y-65)
	if storage:
		var columns := 5 if field.chest.extracts_only else 6
		p = size*0.5+Vector2(40 if columns==5 else 13,-114)+Vector2(i%columns,floori(float(i)/columns))*54
		return Rect2(p,Vector2(50,50))
	elif i >= Pack.BAR:
		i -= Pack.BAR
		var columns := 6 if field.storing else 9
		p = size*0.5+Vector2(-333,-114) if field.storing else size*0.5-Vector2(241,70)
		p += Vector2(i%columns,floori(float(i)/columns))*54
		return Rect2(p,Vector2(50,50))
	return Rect2(p+Vector2(i*54,0),Vector2(50,50))

func shortcut_point(key: String) -> Vector2:
	match key:
		"E": return Vector2(127,size.y-40)
		"V": return Vector2(size.x-119,size.y-40)
		_: return Vector2(size.x-51,size.y-40)

func shortcut_at(point: Vector2) -> String:
	for key in ["E","V","C"]:
		var center := shortcut_point(key)
		if center.distance_to(point)<=24 or (center+Vector2(19,15)).distance_to(point)<=12:
			return key
	return ""

func shortcut(key: String,icon: String,title: String) -> void:
	var p := shortcut_point(key)
	var hover := shortcut_at(get_local_mouse_position())==key
	Art.rim(self,p,23,hover)
	Art.glyph(self,icon,p)
	var badge := p+Vector2(19,15)
	draw_circle(badge,11,INK)
	draw_circle(badge,9,Art.CREAM)
	draw_string(ThemeDB.fallback_font,badge+Vector2(-8,5),key,HORIZONTAL_ALIGNMENT_CENTER,16,13,INK)
	if hover:
		Art.label(self,p-Vector2(0,37),title)

func _input(event: InputEvent) -> void:
	if field.session.state.health<=0 or $"../Guide".page!=0:
		return
	if compass_input(event):
		get_viewport().set_input_as_handled()
		return
	if field.opened and not field.crafting_open and filters.input(event,filter_origin()):
		cancel_drag()
		source = null
		get_viewport().set_input_as_handled()
		return
	if update_drag(event):
		get_viewport().set_input_as_handled()
		return
	if field.crafting_open:
		return
	if not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index != MOUSE_BUTTON_LEFT and event.button_index != MOUSE_BUTTON_RIGHT:
		return
	if not field.opened and event.button_index==MOUSE_BUTTON_LEFT:
		var key := shortcut_at(event.position)
		if key!="":
			match key:
				"V": $"../Guide".show_page(1)
				"C": field.craft_menu()
				"E": field._menu("Pack")
			get_viewport().set_input_as_handled()
			return
	for bag: Pack in [field.bag,field.chest]:
		var i := slot_at(bag,event.position)
		if i<0:
			continue
		get_viewport().set_input_as_handled()
		if excluded(bag.slots[i]):
			return
		if event.button_index==MOUSE_BUTTON_RIGHT and not bag.slots[i].is_empty() and Pack.CATALOG[bag.slots[i].id].damage>0:
			source = null
			$"../Guide".sockets.open(bag.slots[i],field.bag)
			$"../Guide".show_page(6)
			return
		if event.button_index==MOUSE_BUTTON_LEFT and not (field.storing and event.shift_pressed) and not bag.slots[i].is_empty():
			# Wait for release before resolving a click, even with a previous selection.
			drag_bag = bag
			drag_from = i
			drag_open = field.opened
			drag_start = event.position
			drag_point = drag_start
			drag_stack = bag.slots[i]
		else:
			click(bag,i,event.button_index==MOUSE_BUTTON_RIGHT,event.shift_pressed)
		return
	source = null
	if not field.opened and event.button_index==MOUSE_BUTTON_LEFT and not get_tree().paused:
		var arena = $"../../Combat"
		if event.shift_pressed:
			$"../Guide".ping(field.player.get_canvas_transform().affine_inverse()*event.position)
		elif compass_equipped():
			choosing_plant = true
		else:
			return
		arena.held = false
		arena.requested = false
		get_viewport().set_input_as_handled()

func click(bag: Pack, i: int, right: bool, quick: bool) -> void:
	announce(bag.slots[i])
	if not field.opened:
		field.selected = i
		if right:
			field.eat()
		return
	if quick and field.storing:
		var other := field.chest if bag == field.bag else field.bag
		if other.insert(bag.slots[i]):
			bag.slots[i] = {}
		source = null
	elif source != null:
		source.move(index,bag,i,split)
		source = null
	elif not bag.slots[i].is_empty():
		source = bag
		index = i
		split = right

func caption(y: float, text: String, tint := Color.WHITE) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(0,y),text,HORIZONTAL_ALIGNMENT_CENTER,int(size.x),14,tint)

func slots(bag: Pack, count: int) -> void:
	var storage := bag==field.chest
	for i in count:
		var rect := box(i,storage)
		var active := bag==field.bag and field.selected==i
		var picked := source==bag and index==i
		var hotbar := not storage and i<Pack.BAR
		var columns := 5 if storage and bag.extracts_only else 6 if field.storing else 9
		var offset := i if storage or hotbar else i-Pack.BAR
		if offset==0:
			var cells := 8 if hotbar else columns
			var rows := 1 if hotbar else ceili(float(count-(0 if storage else Pack.BAR))/cells)
			Art.panel(self,Rect2(rect.position-Vector2(5,3),Vector2(cells*54+6,54*rows)),10,Color("38261deb"))
		elif not hotbar and offset%columns==0:
			draw_line(rect.position+Vector2(4,-2),rect.position+Vector2(54*columns-8,-2),Color("77513c"),1)
		else:
			draw_line(rect.position+Vector2(-2,10),rect.position+Vector2(-2,40),Color("856044"),1)
		if active or picked:
			draw_circle(rect.get_center(),24,Art.CREAM if picked else GOLD)
			draw_circle(rect.get_center(),22,Color("73492c"))
		if not storage and i<Pack.BAR:
			Art.label(self,rect.position+Vector2(9,9),str(i+1),Art.CREAM if active else Color("d6ba91"),11)
		var stack := bag.slots[i]
		if stack.is_empty() or (dragging and bag==drag_bag and i==drag_from):
			continue
		if excluded(stack):
			draw_rect(rect.grow(-3),Color("241918ed"))
			Art.label(self,rect.get_center(),"•",Color("aa9077"))
			continue
		if stack.get("xp",0)>=50:
			var shade := Color(Implants.TINT[Implants.level(stack)])
			draw_circle(rect.get_center(),21,Color(shade,0.22))
			draw_circle(rect.get_center(),21,shade,false,1.5)
		draw_set_transform(rect.get_center()+Vector2(1,-2),0,slot_scale(stack.id))
		Icons.paint(self,stack.id)
		draw_set_transform(Vector2.ZERO)
		var cap: int = Pack.max_durability(stack)
		var remaining := field.pet_recovery(stack)
		if remaining>0:
			Art.label(self,rect.position+Vector2(25,44),field.recovery_text(remaining).trim_suffix(" left"),GOLD,11)
		elif stack.has("ally_hp"):
			draw_rect(Rect2(rect.position+Vector2(7,41),Vector2(36,4)),Color("913d36"))
			draw_rect(Rect2(rect.position+Vector2(7,41),Vector2(36.0*stack.ally_hp/stack.ally_max,4)),MINT)
			if stack.count>1:
				Art.label(self,rect.position+Vector2(38,34),str(stack.count),Art.CREAM,12)
		elif cap > 0:
			draw_rect(Rect2(rect.position+Vector2(11,40),Vector2(28,3)),Color("ce4259"))
			draw_rect(Rect2(rect.position+Vector2(11,40),Vector2(28.0*stack.durability/cap,3)),MINT)
		else:
			var item: Resource = Pack.CATALOG[stack.id]
			if item.stack_limit>1 or item.ammo_capacity>0:
				var amount: int = stack.ammo if item.ammo_capacity>0 else stack.count
				Art.label(self,rect.position+Vector2(39,40),str(amount),Art.CREAM,13)

func _draw() -> void:
	draw_pack()
	if compass_equipped():
		draw_compass()
		if choosing_plant:
			return
	if toast_left>0 and not field.crafting_open:
		var fade := minf(1,toast_left*2)
		draw_string_outline(ThemeDB.fallback_font,Vector2(0,size.y-79),toast,HORIZONTAL_ALIGNMENT_CENTER,size.x,15,4,Color(Art.INK,fade))
		draw_string(ThemeDB.fallback_font,Vector2(0,size.y-79),toast,HORIZONTAL_ALIGNMENT_CENTER,size.x,15,Color(Art.CREAM,fade))
	if not dragging and not field.crafting_open:
		tooltip()
	if dragging and not drag_stack.is_empty():
		for bag: Pack in [field.bag,field.chest]:
			var i := slot_at(bag,drag_point)
			if i>=0 and not excluded(bag.slots[i]):
				draw_circle(box(i,bag==field.chest).get_center(),24,GOLD,false,2)
		draw_circle(drag_point,21,INK)
		draw_set_transform(drag_point,0,slot_scale(drag_stack.id))
		Icons.paint(self,drag_stack.id)
		draw_set_transform(Vector2.ZERO)

func tooltip() -> void:
	var point := get_local_mouse_position()
	for bag: Pack in [field.bag,field.chest]:
		var i := slot_at(bag,point)
		if i<0 or bag.slots[i].is_empty() or excluded(bag.slots[i]):
			continue
		var stack := bag.slots[i]
		var item: Resource = Pack.CATALOG[stack.id]
		var title: String = item.title
		if item.damage>0:
			title += "   Lv %d"%Implants.level(stack)
		if stack.id=="pick":
			title += "   Lv %d"%Pack.level(stack)
		if item.ammo_capacity>0:
			title += "    %d / %d ammo"%[stack.ammo,item.ammo_capacity]
		var remaining := field.pet_recovery(stack)
		if remaining>0:
			title += "   Recovering • "+field.recovery_text(remaining)
		elif stack.has("ally_hp"):
			title += "    %d / %d HP"%[ceili(stack.ally_hp),stack.ally_max]
		if item.durability>0:
			title += "    %d / %d durability"%[stack.durability,Pack.max_durability(stack)]
		var pos := (point+Vector2(14,-75)).clamp(Vector2(5,5),size-Vector2(356,78))
		Art.panel(self,Rect2(pos,Vector2(350,63)),8,Art.INK)
		if item.damage>0:
			Art.prompt(self,pos+Vector2(330,19),"Right-click")
		draw_string(ThemeDB.fallback_font,pos+Vector2(12,24),title,HORIZONTAL_ALIGNMENT_LEFT,300 if item.damage>0 else 326,14,GOLD)
		draw_string(ThemeDB.fallback_font,pos+Vector2(12,47),Pack.description(stack.id,$"../../Combat".trials.attack_rate()),HORIZONTAL_ALIGNMENT_LEFT,326,13,Art.CREAM)
		return

func slot_scale(id: String) -> Vector2:
	return Vector2.ONE*({"sword":2.0,"thorn":1.25,"ice_sabre":2.0}.get(id,1.0))

func pack_panel() -> Rect2:
	var width := 716 if field.storing else 582
	return Rect2(size.x/2-width/2.0,size.y/2-(204 if field.storing else 139),width,366 if field.storing else 238)

func draw_pack() -> void:
	var mid := size.y/2
	if field.crafting_open:
		slots(field.bag,8)
		return
	if field.opened:
		Art.panel(self,pack_panel())
		filters.paint(self,filter_origin())
		if field.storing:
			Art.label(self,Vector2(size.x/2-173,mid-135),"Backpack",MINT,14)
		slots(field.bag,Pack.CAPACITY)
		if field.storing:
			Art.label(self,Vector2(size.x/2+173,mid-135),"Plant Box" if field.chest.extracts_only else "Chest",MINT,14)
			slots(field.chest,field.chest.slots.size())
			if field.chest.extracts_only:
				Art.label(self,Vector2(size.x/2+173,mid+78),"Plant extracts only",Art.SAGE,14)
				Art.label(self,Vector2(size.x/2+173,mid+102),"Collects within 240 units",GOLD,13)
			Art.prompt(self,Vector2(size.x/2-173,mid+78),"Shift-click  Transfer",GOLD,13)
		else:
			Art.prompt(self,Vector2(size.x/2,mid+68),"X Use     Q Drop     Shift + Q Stack     Right-click Split     R Repair     Esc Close",Art.CREAM,13)
		if field.storing:
			Art.prompt(self,Vector2(size.x/2-173,mid+102),"Drag to move  •  Right-click Split",Art.CREAM,13)
			Art.prompt(self,Vector2(size.x/2-173,mid+126),"R Repair     Esc Close",Art.CREAM,13)
		return
	slots(field.bag,8)
	shortcut("V","map","Map")
	shortcut("C","tools","Craft")
	shortcut("E","pack","Pack")
	var held := field.bag.slots[field.selected]
	if not held.is_empty():
		var point := Vector2(48,size.y-43)
		Art.rim(self,point,30)
		draw_set_transform(point,0,Vector2.ONE*1.5)
		Icons.paint(self,held.id)
		draw_set_transform(Vector2.ZERO)
		if point.distance_to(get_local_mouse_position())<=30:
			Art.label(self,Vector2(100,size.y-86),Pack.CATALOG[held.id].title)
	var hint := ""
	var site := field.nearby(field.sites)
	var drop := field.nearby(field.drops)
	if field.notice_left > 0:
		hint = field.notice
	elif drop!="" and field.drops[drop].get("harvest",false) and field.closest_building(true)=="":
		hint = "F   Gather nearby produce    •    Click   Take one stack"
	elif held.get("id","") in Pack.ROAST:
		hint = "Click or X   Eat raw   /   F   Cook at lit fire"
	elif held.get("id","") in Pack.Gourmet.DISHES:
		hint = "Click or X   Eat   •   "+Pack.description(held.id)
	elif held.get("id","") in Pack.HEAL:
		hint = "Click or X   Use   +%d HP"%Pack.HEAL[held.id]
	elif not held.is_empty() and Pack.CATALOG[held.id].nutrition>0:
		hint = "Click or X   Eat"
	elif drop != "":
		var stack: Dictionary = field.drops[drop].item
		hint = "Click  Pick up %s ×%d" % [Pack.CATALOG[stack.id].title,stack.count]
	elif site != "":
		var entry: Dictionary = field.sites[site]
		var item: Resource = Pack.CATALOG[entry.id]
		if field.stump(entry):
			hint = "Click  Clear stump"
		elif entry.get("loose",false):
			hint = "Click  Loose " + item.title
		else:
			var labels := {"wood":"Chop tree","stone":"Mine rock","berries":"Pick berries","vine":"Gather fiber grass"}
			hint = "Click  %s   %d/%d" % [labels[item.id],entry.hits,item.strikes]
	elif not held.is_empty():
		if not Pack.CATALOG[held.id].repair.is_empty() and held.durability<Pack.max_durability(held):
			hint = field.bag.repair_hint(field.selected)
		elif held.id.begins_with("ally_"):
			hint = "Click to summon"
		elif held.id=="pumpkin_armor":
			hint = "X   Equip armor"
	if held.is_empty() and field.armor>0 and hint.is_empty():
		hint = "X   Remove armor"
	if not hint.is_empty():
		var width := ThemeDB.fallback_font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
		Art.prompt(self,Vector2(maxf(120,width*0.5+34),size.y-107),hint)
