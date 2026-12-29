extends Control

const Model = preload("res://tools/studio_model.gd")
const Atlas = Model.Atlas
const CACHE := "res://.godot/map-studio/"
const DRAFTS := "res://map_drafts/"
const AREA := Rect2(222,62,1138,668)
const TEAL := Color("82d9b4")
const GOLD := Color("ffd584")
const WHITE := Color("f6f4df")
const FAINT := Color("a2bcb3")
const DARK := Color("142322")
const INK := Color("0c1618")
const KEYS := ["MOVE","TRAILS","RIDGES","POOLS","DIVIDES","SPANS","FALLS","GROVES","OUTSKIRTS","LAIRS","VAULTS","LAB"]
const TITLES := ["Select & move","Trail","Boulder ridge","Pond / pit","Biome border","Crossing","Waterfall","Plant grove","Den area","Boss arena","Vault","Old lab"]
const COLORS := ["ffffff","ffcc88","baaa95","74dff4","f6a4be","f1ac6c","9cffff","b7ef72","ed937b","ff6860","ffdc58","c7b6ff"]
const TIPS := [
	"Drag a pin or bend. Drag a pond by its center or resize with its corner.",
	"Drag to draw a path. Click a segment to add a bend. Drag a bend to reshape.",
	"Drag a ridge across clear ground. Rocks leave space beside trails and arenas.",
	"Drag on empty land to make a pond. The biome sets water, ice canyon or lava.",
	"Move a pink bend or click a border to split it. Check the crossings afterward.",
	"Slide a ford along its local stream. Keep the approach straight and clear of rocks.",
	"Place on the edge of a pond. The first waterfall uses the swamp palette.",
	"Click to add a grove. Its plants follow the biome. Keep rare plants far from camp.",
	"Click to add a den search area in the starting biome, away from camp and the lab.",
	"Drag a boss to move its arena. The trails connected to its center move too.",
	"Drag a chest to move its stone enclosure and connected trails.",
	"Drag the lab. Keep it reachable from camp."
]
var model := Model.new()
var tool := "RIVER"
var center := Vector2(800,480)
var zoom := 1.0
var snap := false
var grid := false
var reference := false
var drag := ""
var anchor := Vector2.ZERO
var grab := Vector2.ZERO
var cursor := Vector2.ZERO
var notice := "Wheel to zoom   •   Right-drag to pan   •   Home to fit   •   Delete point   •   Shift+Delete line"
var actions := {}
var confirm: ConfirmationDialog
var slots: OptionButton
var worker := -1
var mode := ""
var tick := 0.0
var draft_path := DRAFTS+"session.map"
var last_source := ""
var original := {}
var original_suffix := Model.Layout.SLOT_SUFFIX
var base_image: Texture2D = preload("res://assets/woodlands.png")

const PALETTE := ["RIVER","DRY","wood","stone","crag","vine","berries","stick","flint","ERASE"]
const LABELS := ["Paint water","Fill land","Tree","Mineable rock","Boulder wall","Fiber grass","Berry bush","Stick","Flint","Erase objects"]
const Forest = preload("res://scripts/forest.gd")
const Field = preload("res://scripts/foraging.gd")
var live := preload("res://tools/studio_world.gd").new()
var radius := 76
var palette := true
var last_stamp := Vector2.INF
var hover := Vector2.ZERO
var moved := -1
var terrain_choice: OptionButton

func palette_buttons() -> void:
	button("objects","Paint",17,75,89)
	button("layers","Layout",111,75,93)
	for i in PALETTE.size():
		var key: String = PALETTE[i]
		button(key,LABELS[i],17,122+i*40,187)
		var b: Button = actions[key]
		if key in ["wood","stone","crag","berries","vine"]:
			b.icon = sprite_for(key)
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width",30)
	terrain_choice = OptionButton.new()
	for text in ["Auto by biome","Fresh water","Swamp water","Ice canyon","Lava pit"]:
		terrain_choice.add_item(text)
	terrain_choice.size = Vector2(187,36)
	terrain_choice.position = Vector2(17,525)
	terrain_choice.add_theme_font_size_override("font_size",14)
	add_child(terrain_choice)
	button("smaller","−",17,571,47)
	button("larger","+",157,571,47)

func sprite_for(id: String) -> Texture2D:
	match id:
		"wood": return Forest.TREES[0]
		"stone": return Forest.STONES[0]
		"crag": return Model.Highlands.ROCKS[0][0]
		"berries","vine": return Field.PLANTS[id]
	return null

func water_tone(p: Vector2) -> int:
	if terrain_choice.selected>0:
		return [0,0,3,1,2][terrain_choice.selected]
	return 3 if p.x<Atlas.bank(0,p.y) else Atlas.region(p)

func brush_begin(p: Vector2) -> void:
	model.checkpoint()
	last_stamp = Vector2.INF
	moved = -1
	if tool in ["RIVER","DRY"]:
		drag = "water"
		model.data.PAINT.append([radius,water_tone(p) if tool=="RIVER" else -1,[p]])
		return
	if tool!="ERASE":
		for i in model.data.OBJECTS.size():
			var prop: Array = model.data.OBJECTS[i]
			if prop[0]==tool and prop[1].distance_to(p)<38:
				drag = "relocate"
				moved = i
				return
	drag = "stamp"
	stamp(p)

func stamp(p: Vector2) -> void:
	var props: Array = model.data.OBJECTS
	if drag=="relocate":
		if not model.water.touches_water(p,18):
			props[moved][1] = p
		return
	if drag=="water":
		var line: Array = model.data.PAINT[-1][2]
		var gap: float = line[-1].distance_to(p)
		var step := maxf(6,radius*0.28)
		if gap<step:
			return
		var from: Vector2 = line[-1]
		var n := ceili(gap/step)
		for i in range(1,n+1):
			line.append(from.lerp(p,float(i)/n).round())
		return
	var distance: float = {"wood":88,"crag":62,"stone":60,"ERASE":radius*0.5}.get(tool,44)
	if p.distance_to(last_stamp)<distance:
		return
	last_stamp = p
	if tool=="ERASE":
		for i in range(props.size()-1,-1,-1):
			if props[i][1].distance_to(p)<=radius:
				props.remove_at(i)
		model.data.CLEAR.append([p,radius])
		return
	if model.water.touches_water(p,18) or p.distance_to(Vector2(800,480))<54:
		notice = "Choose dry ground away from the spawn point."
		return
	if not props.any(func(prop: Array) -> bool: return prop[1].distance_to(p)<36):
		props.append([tool,p])

func ghost(id: String,p: Vector2) -> void:
	var texture := sprite_for(id)
	if texture:
		var dimensions := (Vector2.ONE*Forest.TREE_SIZE if id=="wood" else texture.get_size()*2)*zoom
		var offset := Forest.TREE_FOOT*zoom if id=="wood" else Vector2(dimensions.x/2,dimensions.y*0.8)
		draw_texture_rect(texture,Rect2(screen(p)-offset,dimensions),false,Color("ffffffbf"))
	else:
		draw_circle(screen(p),maxf(4,zoom*11),GOLD)
	draw_circle(screen(p),3,WHITE)

func preview_brush() -> void:
	if drag=="water":
		var mark: Array = model.data.PAINT[-1]
		var c: Color = live.TONES[mark[1]] if mark[1]>=0 else live.grass(mark[2][0])
		for p in mark[2]:
			draw_circle(screen(p),radius*zoom,c)
	if drag in ["stamp","relocate"]:
		for prop in model.data.OBJECTS:
			ghost(prop[0],prop[1])
	if not AREA.has_point(hover) or drag=="pan":
		return
	var p := point(hover)
	if tool in ["RIVER","DRY","ERASE"]:
		var v := screen(p)
		draw_circle(v,radius*zoom,Color("90e1ff40") if tool=="RIVER" else Color("ffffeb38"))
		draw_arc(v,radius*zoom,0,TAU,64,INK,4,true)
		draw_arc(v,radius*zoom,0,TAU,64,WHITE,1.5,true)
		draw_circle(v,2,WHITE)
	else:
		ghost(tool,p)

func brush_tip() -> String:
	if tool=="RIVER":
		return "Drag to paint a river. Sweep back and forth for a lake.   [  ]  Brush size   •   Ctrl+Z  Undo"
	if tool=="DRY":
		return "Paint dry land over water. Keep the ford approaches clear."
	if tool=="ERASE":
		return "Brush over the base of a resource to clear it. Edit ridges and border rocks under Layout."
	return "Click to place a "+actions[tool].text.to_lower()+". Drag to stamp a row or move an existing stamp by its base."

func _ready() -> void:
	add_child(live)
	for folder in [CACHE,DRAFTS]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	if not FileAccess.file_exists(DRAFTS+".gdignore"):
		FileAccess.open(DRAFTS+".gdignore",FileAccess.WRITE).close()
	last_source = FileAccess.get_md5("res://scripts/world_layout.gd")
	var first := DRAFTS+"original-headwaters.map"
	if not FileAccess.file_exists(first):
		FileAccess.open(first,FileAccess.WRITE).store_var({"data":model.saved,"suffix":original_suffix})
	var stock: Variant = FileAccess.open(first,FileAccess.READ).get_var(false)
	if stock is Dictionary and stock.get("data") is Dictionary:
		original = stock.data
		original_suffix = stock.get("suffix","")
	if FileAccess.file_exists(draft_path):
		load_map(draft_path,true)
	button("undo","Undo",238,12,68)
	button("redo","Redo",311,12,68)
	button("fit","Fit",398,12,58)
	button("grid","Grid",461,12,60)
	button("snap","Snap 20",526,12,84)
	button("view","Overview",615,12,104)
	slots = OptionButton.new()
	slots.position = Vector2(738,12)
	slots.size = Vector2(106,37)
	for i in 6:
		slots.add_item("Draft "+str(i+1))
	slots.add_item("Original")
	if FileAccess.file_exists(DRAFTS+"before-single-bridges.map"):
		slots.add_item("Earlier")
	slots.add_theme_font_size_override("font_size",14)
	add_child(slots)
	button("save","Save",850,12,67)
	button("load","Load",922,12,67)
	button("test","Playtest",1010,12,94)
	button("apply","Apply to game",1110,12,144)
	button("folder","Files",1261,12,80)
	for i in KEYS.size():
		button(KEYS[i],TITLES[i],17,120+i*41,187)
	palette_buttons()
	live.rebuild(model,base_image)
	button("back","Reset to game",17,626,187)
	button("delete","Delete selected",17,669,187)
	confirm = ConfirmationDialog.new()
	add_child(confirm)
	confirm.confirmed.connect(func() -> void: start_job("apply"))
	confirm.title = "Apply this world?"
	confirm.dialog_text = "Check the draft and replace the project map and terrain.\nThe previous files will be backed up. Each map has separate saves."
	confirm.ok_button_text = "Check and apply"
	styles()

func button(key: String,title: String,x: int,y: int,w: int) -> void:
	var b := Button.new()
	b.position = Vector2(x,y)
	b.size = Vector2(w,35)
	b.text = title
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",14)
	b.pressed.connect(action.bind(key))
	actions[key] = b
	add_child(b)

func panel(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(6)
	return box

func styles() -> void:
	terrain_choice.visible = palette
	actions.delete.visible = not palette
	for key in actions:
		var b: Button = actions[key]
		if key in KEYS:
			b.visible = not palette
		if key in PALETTE or key in ["larger","smaller"]:
			b.visible = palette
		var on: bool = (key=="objects" and palette) or (key=="layers" and not palette) or key==tool or key=="apply" or (key=="snap" and snap) or (key=="grid" and grid) or (key=="view" and reference)
		var c := GOLD if key=="apply" else TEAL
		b.add_theme_color_override("font_color",INK if on else Color(COLORS[KEYS.find(key)]) if key in KEYS else WHITE)
		b.add_theme_stylebox_override("normal",panel(c if on else Color("263836")))
		b.add_theme_stylebox_override("hover",panel(Color("47675d")))
		b.disabled = worker>0 or (key=="undo" and model.undo_stack.is_empty()) or (key=="redo" and model.redo_stack.is_empty())
	slots.disabled = worker>0
	queue_redraw()

func store_map(path: String) -> void:
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file==null:
		notice = "Cannot save draft. Check write permissions."
		return
	file.store_var({"data":model.data,"source":last_source})
	file.close()

func load_map(path: String,automatic := false) -> void:
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null:
		notice = "That slot is empty. Use Save first."
		return
	var draft: Variant = file.get_var(false)
	if not draft is Dictionary or not draft.get("data") is Dictionary or not draft.data.has_all(model.data.keys()):
		notice = "This file is not a compatible map."
		return
	if automatic and draft.get("source")!=last_source:
		if slots==null and FileAccess.file_exists(DRAFTS+"before-single-bridges.map"):
			notice = "Your previous edits are preserved. Choose Earlier, then Load to see them on this terrain."
		return
	if not automatic:
		model.checkpoint()
	# Older drafts used two spans per region. Bring their edits forward
	# while picking up revised terrain wherever the author left it alone.
	if draft.data.SPANS[1][0]>0:
		var prior := DRAFTS+("original.map" if draft.data.SPANS[0].size()==2 else "original-three.map")
		if FileAccess.file_exists(prior):
			var old: Variant = FileAccess.open(prior,FileAccess.READ).get_var(false)
			if old is Dictionary and old.get("data") is Dictionary:
				for key in draft.data:
					if old.data.get(key)==draft.data[key]:
						draft.data[key] = model.saved[key].duplicate(true)
		draft.data.SPANS = model.saved.SPANS.duplicate(true)
	model.replace(draft.data)
	notice = "Restored your last session." if automatic else "Loaded "+slots.text+". Undo restores the previous draft."

func changed() -> void:
	model.refresh()
	live.rebuild(model,base_image)
	store_map(draft_path)
	reference = false
	styles()

func action(key: String) -> void:
	if worker>0 or drag!="":
		return
	if key in ["objects","layers"]:
		palette = key=="objects"
		tool = "RIVER" if palette else "MOVE"
		model.selection = ""
		reference = false
	elif key in ["larger","smaller"]:
		radius = clampi(radius+(16 if key=="larger" else -16),24,380)
	elif key in KEYS or key in PALETTE:
		palette = key in PALETTE
		tool = key
		model.selection = ""
		reference = false
	elif key=="undo" or key=="redo":
		model.history(key=="undo")
		changed()
	elif key=="fit":
		reference = false
		center = Atlas.BOUNDS.get_center()
		zoom = 0.044
	elif key=="grid":
		grid = not grid
	elif key=="snap":
		snap = not snap
	elif key=="view":
		reference = not reference
		if reference:
			center = Atlas.BOUNDS.get_center()
			zoom = 0.044
	elif key=="save":
		if slots.selected>=6:
			notice = "Backups are read-only. Select Draft 1–6."
			queue_redraw()
			return
		notice = "Saved "+slots.text+". The game is unchanged."
		store_map(DRAFTS+str(slots.selected+1)+".map")
	elif key=="load":
		load_map(DRAFTS+("before-single-bridges.map" if slots.selected==7 else "original-headwaters.map" if slots.selected==6 else str(slots.selected+1)+".map"))
		changed()
	elif key=="back":
		model.checkpoint()
		model.replace(model.saved)
		changed()
		notice = "Restored the game map. Undo to recover your edits."
	elif key=="folder":
		OS.shell_open(ProjectSettings.globalize_path(DRAFTS))
	elif key=="delete":
		model.erase(Input.is_key_pressed(KEY_SHIFT))
		changed()
	elif key=="test":
		start_job("play")
	elif key=="apply":
		confirm.popup_centered()
	styles()

func start_job(kind: String) -> void:
	var issue := model.problem()
	if issue!="" and kind=="apply":
		notice = issue
		queue_redraw()
		return
	if kind=="apply" and FileAccess.get_md5("res://scripts/world_layout.gd")!=last_source:
		notice = "The game map changed outside Studio. Save a draft and reopen Studio."
		queue_redraw()
		return
	mode = kind
	var file := FileAccess.open(CACHE+"candidate.txt",FileAccess.WRITE)
	var suffix := "-map-"+var_to_str(model.data).sha256_text().left(16)
	if model.data==original:
		suffix = original_suffix
	file.store_string("extends RefCounted\n\n# Shared map source. Edit with Fern Hollow Map Studio.\nconst SLOT_SUFFIX := "+var_to_str(suffix)+"\nstatic var data := "+var_to_str(model.data)+"\n")
	file.close()
	notice = "Starting checks…"
	FileAccess.open(CACHE+"status.txt",FileAccess.WRITE).store_string(notice)
	worker = OS.create_process("node.exe" if OS.get_name()=="Windows" else "node",PackedStringArray([ProjectSettings.globalize_path("res://tools/studio.cjs"),OS.get_executable_path(),kind,str(center.x),str(center.y)]))
	if worker<0:
		notice = "Could not start Node.js. Check the launcher."
	styles()

func _process(delta: float) -> void:
	if worker<=0:
		return
	tick += delta
	if tick<0.3:
		return
	tick = 0
	notice = FileAccess.get_file_as_string(CACHE+"status.txt")
	if not OS.is_process_running(worker):
		worker = -1
		if notice.begins_with("Done") and mode=="apply":
			model.saved = model.data.duplicate(true)
			last_source = FileAccess.get_md5("res://scripts/world_layout.gd")
			base_image = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path("res://assets/woodlands.png")))
			live.rebuild(model,base_image)
			store_map(draft_path)
		elif not notice.begins_with("Done"):
			notice += "   •   See .godot/map-studio/checks.log"
		styles()
	queue_redraw()

func screen(p: Vector2) -> Vector2:
	return AREA.get_center()+(p-center)*zoom

func world(p: Vector2) -> Vector2:
	return center+(p-AREA.get_center())/zoom

func point(p: Vector2) -> Vector2:
	var v := world(p)
	if snap and not Input.is_key_pressed(KEY_SHIFT):
		v = v.snapped(Vector2.ONE*20)
	return v.round().clamp(Atlas.BOUNDS.position+Vector2.ONE*14,Atlas.BOUNDS.end-Vector2.ONE*14)

func resize_handle() -> Vector2:
	var pool: Array = model.data.POOLS[model.group]
	return model.pos()+Vector2(pool[2],pool[3])

func begin(p: Vector2) -> void:
	anchor = point(p)
	if palette:
		brush_begin(anchor)
		queue_redraw()
		return
	if model.selection=="POOLS" and screen(resize_handle()).distance_to(p)<13:
		model.checkpoint()
		drag = "resize"
		return
	if model.select_at(world(p),11/zoom,tool):
		grab = model.pos()-world(p)
		drag = "pick"
	elif tool in Model.LINES and model.insert_bend(tool,anchor,11/zoom+14):
		drag = "move"
		grab = Vector2.ZERO
	elif tool in ["RIDGES","TRAILS"]:
		model.add(tool,anchor)
		drag = "draw"
	elif tool in Model.OPTIONAL:
		model.add(tool,anchor)
		drag = "resize" if tool=="POOLS" else "move"
		grab = Vector2.ZERO
	else:
		drag = "pan"
	queue_redraw()

func motion(p: Vector2,relative: Vector2) -> void:
	hover = p
	cursor = world(p)
	if drag in ["stamp","water","relocate"] and AREA.has_point(p):
		stamp(point(p))
	if drag=="pan":
		center = (center-relative/zoom).clamp(Atlas.BOUNDS.position,Atlas.BOUNDS.end)
	if drag=="pick" and point(p)!=anchor:
		model.checkpoint()
		drag = "move"
	if drag=="move":
		model.move_to(point(p+grab*zoom))
	elif drag=="draw":
		var line: Array = model.data[tool][model.group]
		if line[-1].distance_to(point(p))>maxf(65,10/zoom):
			line.append(point(p))
			model.index += 1
	elif drag=="resize":
		var r := (point(p)-model.pos()).abs().clamp(Vector2(40,40),Vector2(1300,1000))
		var pool: Array = model.data.POOLS[model.group]
		pool[2] = int(r.x)
		pool[3] = int(r.y)
	queue_redraw()

func finish(p: Vector2) -> void:
	var kind := drag
	drag = ""
	if kind=="draw":
		var line: Array = model.data[tool][model.group]
		if line[-1].distance_to(point(p))>12:
			line.append(point(p))
		if line.size()<2:
			model.history(true)
			notice = "Hold left mouse and drag to draw a line."
		else:
			model.index = line.size()-1
	if kind=="water" and tool=="RIVER":
		var mark: Array = model.data.PAINT[-1]
		model.data.OBJECTS = model.data.OBJECTS.filter(func(prop: Array) -> bool:
			return not mark[2].any(func(v: Vector2) -> bool: return prop[1].distance_to(v)<mark[0]+24))
	if kind in ["move","draw","resize","water","stamp","relocate"]:
		changed()
		notice = "Draft autosaved   •   Ctrl+Z undo   •   Wheel to zoom   •   Right-drag to pan   •   F5 playtest"
	queue_redraw()

func _input(event: InputEvent) -> void:
	if worker>0 or confirm.visible or slots.get_popup().visible or terrain_choice.get_popup().visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE and drag!="":
			if drag in ["draw","move","resize","stamp","water","relocate"]:
				model.history(true)
			drag = ""
			styles()
		elif event.ctrl_pressed:
			match event.keycode:
				KEY_Z: action("redo" if event.shift_pressed else "undo")
				KEY_Y: action("redo")
				KEY_S: action("save")
		else:
			match event.keycode:
				KEY_ESCAPE: action("MOVE")
				KEY_DELETE,KEY_BACKSPACE: action("delete")
				KEY_HOME: action("fit")
				KEY_G: action("grid")
				KEY_BRACKETLEFT: action("smaller")
				KEY_BRACKETRIGHT: action("larger")
				KEY_F5: action("test")
		return
	if event is InputEventMouseMotion:
		motion(event.position,event.relative)
	if not event is InputEventMouseButton:
		return
	var p: Vector2 = event.position
	if not event.pressed:
		if drag!="" and event.button_index in [1,2,3]:
			finish(p)
		return
	if not AREA.has_point(p) or drag!="":
		return
	if not reference and not Atlas.BOUNDS.has_point(world(p)) and event.button_index==1 and not Input.is_key_pressed(KEY_SPACE):
		return
	if event.button_index in [4,5]:
		var before := world(p)
		zoom = clampf(zoom*(1.22 if event.button_index==4 else 1/1.22),0.04,1.8)
		center = (center+before-world(p)).clamp(Atlas.BOUNDS.position,Atlas.BOUNDS.end)
		queue_redraw()
	elif event.button_index in [2,3] or Input.is_key_pressed(KEY_SPACE):
		drag = "pan"
	elif event.button_index==1:
		if reference:
			center = world(p)
			zoom = 1.0
			reference = false
			styles()
		else:
			begin(p)

func label(p: Vector2,title: String,c: Color,px := 14,width := -1) -> void:
	draw_string(ThemeDB.fallback_font,p,title,HORIZONTAL_ALIGNMENT_LEFT,width,px,c)

func pin(p: Vector2,title: String,c: Color,small := false) -> void:
	var a := screen(p)
	draw_circle(a,6 if small else 9,INK)
	draw_circle(a,3.5 if small else 6,c)
	if not small:
		draw_circle(a,2,INK)
	if title!="":
		var offset := a+Vector2(11,5)
		draw_string_outline(ThemeDB.fallback_font,offset,title,HORIZONTAL_ALIGNMENT_LEFT,-1,13,4,INK)
		label(offset,title,WHITE,13)

func terrain() -> void:
	var bounds := Rect2(screen(Atlas.BOUNDS.position),Atlas.BOUNDS.size*zoom)
	if reference:
		draw_texture_rect(base_image,bounds,false)
		return
	live.focus(center,zoom)
	draw_texture_rect(live.get_texture(),AREA,false)
	if palette:
		preview_brush()
	if grid:
		var step := 20 if zoom>0.7 else 100 if zoom>0.25 else 400
		for x in range(-3900,10500,step):
			draw_line(screen(Vector2(x,-8000)),screen(Vector2(x,6400)),Color("ffffdd36"))
		for y in range(-8000,6400,step):
			draw_line(screen(Vector2(-3900,y)),screen(Vector2(10500,y)),Color("ffffdd36"))
	if palette:
		return
	for key in Model.LINES:
		if key=="DIVIDES" and tool!="DIVIDES":
			continue
		for line in model.data[key]:
			var points := PackedVector2Array()
			for pt in line:
				points.append(screen(pt))
			if points.size()>1 and (key==tool or zoom<0.25):
				var thick := clampf(46*zoom,2,25) if key=="TRAILS" else 2.0
				draw_polyline(points,Color("533834b0"),thick+2,true)
				draw_polyline(points,Color(COLORS[KEYS.find(key)]),thick,true)
			if key==tool or (tool=="MOVE" and zoom>0.23):
				for v in points:
					draw_circle(v,5,INK)
					draw_circle(v,3,WHITE)
	for i in Model.Waters.CHANNELS.size():
		var p := Model.Waters.at(i,model.data.SPANS[i][0])
		var v := Vector2.RIGHT*110*zoom
		draw_line(screen(p)-v,screen(p)+v,INK,9)
		draw_line(screen(p)-v,screen(p)+v,GOLD,5)
		if tool=="SPANS":
			pin(p,Model.Waters.NAMES[i],GOLD)
	for key in Model.PINS:
		for i in model.data[key].size():
			var title := ""
			if key=="LAIRS":
				title = Atlas.FAUNA[Atlas.BOSSES[i]][0]
			elif key=="LAB" or key==tool or zoom>0.33:
				title = Model.NAMES[key]
			pin(model.data[key][i],title,Color(COLORS[KEYS.find(key)]),title=="")
	pin(Vector2(800,480),"Camp",WHITE)
	if tool=="POOLS":
		for pool in model.data.POOLS:
			pin(Vector2(pool[0],pool[1]),"",Color("74dff4"),true)
	if model.selection!="":
		var p := screen(model.pos())
		draw_arc(p,14,0,TAU,32,GOLD,3,true)
		if model.selection=="POOLS":
			var handle := screen(resize_handle())
			draw_rect(Rect2(2*p-handle,2*(handle-p)),GOLD,false,2)
			draw_rect(Rect2(handle-Vector2(6,6),Vector2(12,12)),GOLD)
			if drag in ["move","resize"]:
				draw_set_transform(p,0,handle-p)
				draw_circle(Vector2.ZERO,1,Color("74dff475"))
				draw_set_transform(Vector2.ZERO)
	for edge in [Rect2(bounds.position-Vector2(2200,2200),Vector2(bounds.size.x+4400,2200)),Rect2(bounds.position-Vector2(2200,0),Vector2(2200,bounds.size.y)),Rect2(bounds.end-Vector2(0,bounds.size.y),Vector2(2200,bounds.size.y)),Rect2(bounds.end-Vector2(bounds.size.x+2200,0),Vector2(bounds.size.x+4400,2200))]:
		if tool!="DIVIDES":
			draw_rect(edge,INK)
	draw_rect(bounds,GOLD,false,2)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	terrain()
	draw_rect(Rect2(0,0,222,800),DARK)
	draw_rect(Rect2(0,0,1360,62),DARK)
	draw_rect(Rect2(0,730,1360,70),DARK)
	label(Vector2(22,27),"FERN HOLLOW",TEAL,17)
	label(Vector2(22,47),"M A P   S T U D I O",WHITE,12)
	if palette:
		label(Vector2(20,690),"[   ]    Brush diameter",FAINT,13)
		label(Vector2(77,594),str(radius*2)+" px",TEAL,14)
	label(Vector2(20,753),"ZOOM   %d%%" % roundi(zoom*100),TEAL,13)
	label(Vector2(20,780),"%d,  %d" % [cursor.x,cursor.y],WHITE,15)
	var msg: String = brush_tip() if palette else TIPS[KEYS.find(tool)]
	if reference:
		msg = "Click anywhere on the applied map to jump to that spot in the editable world."
	label(Vector2(239,754),msg,WHITE,15,1100)
	label(Vector2(239,782),notice,GOLD if worker>0 or notice.begins_with("Stopped") else FAINT,14,1090)
	if model.selection!="" and not reference:
		var desc := "%s %d   |   %d, %d" % [Model.NAMES[model.selection],model.group+1,model.pos().x,model.pos().y]
		if model.selection=="POOLS":
			var pool: Array = model.data.POOLS[model.group]
			desc += "    %d × %d" % [2*pool[2],2*pool[3]]
		draw_rect(Rect2(236,676,318,38),DARK)
		label(Vector2(248,701),desc,GOLD)
