extends CanvasLayer

const Art = preload("res://scripts/hud_art.gd")
const HERO := ["position","velocity","recoil","aim","cooldown_left","dash_left","_dash_direction","stun_time"]
var store := preload("res://scripts/save_slots.gd").new()
var check := preload("res://scripts/save_check.gd").new()
var dawn: Dictionary
var slot := 0
var dead := false
var startup := false
var previous_pause := false
var confirm := ""
var exploration := preload("res://scripts/exploration.gd").new()
var message := ""
var labels: Array[String] = []
var buttons := {}
var panel := Control.new()
const Updater = preload("res://scripts/updater.gd")
var updates := Updater.new()
var notice := Control.new()
const LATER := Rect2(12,65,68,33)
const DOWNLOAD := Rect2(87,65,119,33)
var notice_time := 12.0
@onready var world := get_parent()
@onready var session := $"../Session"
@onready var field := $"../Foraging"
@onready var hero := $"../Player"

func _ready() -> void:
	add_child(updates)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.draw.connect(paint)
	panel.hide()
	add_child(notice)
	notice.size = Vector2(218,110)
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice.draw.connect(paint_notice)
	notice.hide()

func begin() -> void:
	dawn = snapshot()
	check.initial = dawn
	check.capacity = $"../Garden".ally_limit
	store.legacy_bank = $"../Waters".relocate_legacy
	rooms.legacy_bank = $"../Waters".relocate_legacy
	store.map_template = dawn
	rooms.map_template = dawn
	store.validate = check.valid
	rooms.folder = "user://multiplayer" if store.folder=="user://journeys" else store.folder+"-multiplayer"
	rooms.validate = check.valid
	if not world.play_intro:
		return
	if updates.packaged() and DisplayServer.get_name()!="headless":
		updates.check_release(true)
	get_tree().auto_accept_quit = false
	if OS.get_cmdline_user_args().has("--rooms"):
		startup = true
		$"../Awakening".process_mode = Node.PROCESS_MODE_DISABLED
		open_menu()
		open_rooms()
		return
	for index in range(1,4):
		if not store.files(index).is_empty() or not rooms.files(index).is_empty():
			startup = true
			$"../Awakening".process_mode = Node.PROCESS_MODE_DISABLED
			open_menu()
			return
	slot = 1
	persist(dawn)

func snapshot() -> Dictionary:
	var motion := {}
	for key in HERO:
		motion[key] = hero.get(key)
	exploration.visit(hero.position)
	var record := {"fire_present":session.fire.visible,"campfire":session.fire.position,"trials":$"../Combat".trials.snapshot(),"has_dashed":hero.has_dashed,"map_cover":exploration.cover.duplicate(),"area":"forest","life":session.state.snapshot(),"hero":motion,
		"combat":$"../Combat".snapshot()}.duplicate(true)
	# Field already copies the thousands of gathering sites.
	record.field = field.snapshot()
	return record

func restore(record: Dictionary) -> void:
	$"../Overlay/Guide".clear_local_pings()
	var data := record.duplicate(true)
	exploration.restore(data.get("map_cover",PackedByteArray()),data.hero.position)
	$"../Combat".trials.restore(data.get("trials",{}),data.field.bosses)
	$"../Combat".trials.apply_stats($"../Combat",true)
	session.state.restore(data.life)
	$"../Combat".weather = preload("res://scripts/biome_weather.gd").new()
	hero.immobilized = false
	hero.frost_slow = false
	hero.get_node("Camera").offset = Vector2.ZERO
	hero.chilled = false
	session.fire.visible = data.get("fire_present",true)
	$"../Garden".cancel()
	$"../Garden".set_fire_position(data.get("campfire",Vector2(800,480)))
	session.speed = 1.0
	for key in HERO:
		hero.set(key,data.hero[key])
	hero.has_dashed = data.get("has_dashed",false)
	hero.reset_physics_interpolation()
	hero.get_node("Camera").reset_smoothing()
	field._menu("")
	field.notice_left = 0
	$"../Overlay/PackUI".cancel_drag()
	$"../Overlay/PackUI".toast_left = 0.0
	$"../Overlay/PackUI".last_selected = data.field.selected
	$"../Overlay/HUD".guide.wait = 0.0
	$"../Overlay/PackUI".index = -1
	$"../Overlay/PackUI".source = null
	$"../Overlay/HUD".finds.clear()
	$"../Overlay/HUD".toast_time = 0
	var effects := $"../Effects"
	effects.shake_left = 0
	effects.shaking = ""
	effects.particles.clear()
	effects.healing.clear()
	effects.queue_redraw()
	field.restore(data.field)
	$"../Combat".restore(data.combat)

	$"../Garden".equip()
	dead = false
	get_tree().paused = false

func persist(record: Dictionary) -> bool:
	if slot==0:
		return true
	if store.commit(slot,dawn,record):
		return true
	message = store.error+"  •  Check disk space or choose an empty slot"
	field.tell(message)
	return false

func resume(index: int) -> bool:
	var data := store.load_slot(index)
	if data.is_empty():
		message = store.error
		return false
	slot = index
	dawn = data.dawn
	restore(data.resume)
	return true

func restart() -> void:
	restore(dawn)
	$"../Combat".halls.rollback($"../Combat")
	if persist(dawn):
		field.tell("Day %d   •   Back at dawn"%session.state.day)

func _physics_process(_delta: float) -> void:
	if dawn.is_empty() or startup or dead:
		return
	if not get_tree().paused:
		exploration.visit(hero.position)
	if session.state.health<=0:
		dead = true
		persist(dawn)
	elif session.state.day>dawn.life.day and not session.state.night:
		dawn = snapshot()
		if slot>0 and not store.autosave(slot,dawn,dawn):
			field.tell(store.error)

func save_now() -> bool:
	return persist(dawn if session.state.health<=0 else snapshot())

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_PAUSED and is_node_ready() and world.touch_enabled and not world.online:
		if not startup and slot>0 and not $"../Awakening".active:
			save_now()
			if not get_tree().paused and session.state.health>0:
				field._menu("")
				open_menu()
		return
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready() and world.play_intro:
		if updates.state==Updater.INSTALLING:
			return
		updates.finish()
		if startup or save_now():
			get_tree().quit()
		else:
			open_menu()

func open_menu() -> void:
	previous_pause = get_tree().paused
	get_tree().paused = true
	confirm = ""
	labels.clear()
	for index in range(1,4):
		var data := store.load_slot(index)
		var label := "Empty" if store.error.is_empty() else store.error
		if not data.is_empty():
			var life: Dictionary = data.resume.life
			label = "%s %d    •    %d:%02d"%["Night" if life.night else "Day",life.day,int(life.elapsed/60),int(life.elapsed)%60]
		labels.append(label)
	panel.show()
	panel.queue_redraw()

func close_menu() -> void:
	panel.hide()
	get_tree().paused = previous_pause
	message = ""

func choose(action: String) -> void:
	if updates.modal():
		if updates.state==Updater.INSTALLING:
			return
		match action:
			"back": updates.finish()
			"releases": OS.shell_open(Updater.RELEASES+"/latest")
			"download": updates.download()
			"install":
				if startup or save_now():
					updates.install()
				else:
					updates.status = "Could not save. Installation paused."
		return
	if action=="updates":
		notice.hide()
		updates.check_release()
		return
	if action=="settings":
		panel.hide()
		$"../Overlay/Guide".open_settings()
		return
	if room_page:
		room_action(action)
		return
	if action=="rooms":
		open_rooms()
		return
	if startup and confirm.begins_with("clear") and action not in ["erase","back"]:
		return
	if action=="menu" and not startup:
		if save_now():
			startup = true
			slot = 0
			message = "Journey saved"
			$"../Awakening".begin()
			$"../Awakening".process_mode = Node.PROCESS_MODE_DISABLED
			open_menu()
	elif action.begins_with("clear") and startup:
		confirm = action
		message = "Erase slot %d and its backups? This is permanent."%action.trim_prefix("clear").to_int()
	elif action=="erase" and startup and confirm.begins_with("clear"):
		var index := confirm.trim_prefix("clear").to_int()
		var cleared := store.clear_slot(index)
		message = "Slot %d cleared"%index if cleared else store.error
		open_menu()
	elif action=="back":
		if not confirm.is_empty():
			confirm = ""
			message = ""
		elif not startup:
			close_menu()
	elif action=="quit":
		if startup or save_now():
			get_tree().quit()
	elif action=="save":
		if save_now():
			close_menu()
			field.tell("Saved   •   Slot %d"%slot)
	elif action=="restart":
		if confirm=="restart":
			close_menu()
			restart()
		else:
			confirm = action
			message = "Discard today’s progress? Press R again."
	else:
		var index := action.to_int()
		var empty := labels[index-1]=="Empty"
		if startup and empty:
			dawn = check.initial.duplicate(true)
			slot = index
			if not persist(dawn):
				slot = 0
				panel.queue_redraw()
				return
			close_menu()
			restore(dawn)
			startup = false
			$"../Awakening".begin()
		elif empty:
			var old := slot
			slot = index
			if save_now():
				close_menu()
				field.tell("Saved   •   Now using slot %d"%slot)
			else:
				slot = old
		elif not startup and confirm!=action:
			confirm = action
			message = "Replace unsaved progress? Select slot %d again."%index
		elif resume(index):
			if startup:
				$"../Awakening".finish()
			startup = false
			previous_pause = false
			close_menu()
			field.tell("Resumed   •   Slot %d"%slot)
	panel.queue_redraw()

const InvitePeer = preload("res://scripts/invite_peer.gd")
var online_service := ""
var internet_toggle: CheckBox
var join_box: ConfirmationDialog
var rooms := preload("res://scripts/save_slots.gd").new()
var room_page := false
var room_labels: Array[String] = []
var room_codes := {}
var host_names := {}
const Profiles = preload("res://scripts/room_profiles.gd")
var username_input: LineEdit
var username_label: Label
var creating := 0
var address: LineEdit
var pin: LineEdit

func open_rooms() -> void:
	# The desktop launcher restarts the process with room arguments.
	if world.touch_enabled:
		message = "The touch preview supports solo journeys."
		panel.queue_redraw()
		return
	room_page = true
	online_service = InvitePeer.settings().get_value("online","service","")
	confirm = ""
	message = ""
	room_labels.clear()
	room_codes.clear()
	host_names.clear()
	for index in range(1,4):
		var data := rooms.load_slot(index)
		var title := "New world" if rooms.error.is_empty() else rooms.error
		if not data.is_empty():
			var life: Dictionary = data.resume.life
			title = "%s %d   •   %d:%02d   /   Host"%["Night" if life.night else "Day",life.day,int(life.elapsed/60),int(life.elapsed)%60]
			room_codes[index] = data.resume.get("room_code","")
			host_names[index] = data.resume.get("host_name","")
			if host_names[index]!="":
				title = "%s %d   •   %s"%["Night" if life.night else "Day",life.day,host_names[index]]
		room_labels.append(title)
	panel.queue_redraw()

func paint_rooms() -> void:
	var origin := (panel.size/2-Vector2(235,225)).floor()
	panel.draw_rect(Rect2(Vector2.ZERO,panel.size),Color("1d1412db"))
	Art.panel(panel,Rect2(origin,Vector2(470,450)),22)
	label_at(Rect2(origin,Vector2(470,58)),"Multiplayer worlds",Art.CREAM,23)
	for i in 3:
		var saved := room_labels[i]!="New world"
		var box := Rect2(origin+Vector2(25,62+i*51),Vector2(322 if saved else 420,43))
		button(str(i+1),box,"World %d     •     %s"%[i+1,room_labels[i]])
		if saved:
			button("clear%d"%(i+1),Rect2(box.end-Vector2(-8,43),Vector2(90,43)),"Clear")
	label_at(Rect2(origin+Vector2(0,216),Vector2(470,36)),message if message else "Select a saved world to host it immediately.",Art.BRASS,14)
	if confirm.begins_with("clear"):
		button("back",Rect2(origin+Vector2(25,268),Vector2(202,42)),"Esc    Cancel")
		button("erase",Rect2(origin+Vector2(243,268),Vector2(202,42)),"Erase permanently")
	else:
		button("join",Rect2(origin+Vector2(25,261),Vector2(420,44)),"J    Join a friend's world")
		button("relay",Rect2(origin+Vector2(25,314),Vector2(420,39)),"Online hosting   •   "+("Set up relay" if online_service=="" else "Enabled   /   Settings"))
		button("back",Rect2(origin+Vector2(25,368),Vector2(202,42)),"Esc    Back")
		button("quit",Rect2(origin+Vector2(243,368),Vector2(202,42)),"Q    Quit game")

func room_action(action: String) -> void:
	if confirm.begins_with("clear"):
		if action=="erase":
			var index := confirm.trim_prefix("clear").to_int()
			var cleared := rooms.clear_slot(index)
			var error := rooms.error
			open_rooms()
			message = "World %d cleared"%index if cleared else error
		elif action=="back":
			open_rooms()
		return
	if action.begins_with("clear"):
		confirm = action
		message = "Permanently erase world %s and both saves?"%action.trim_prefix("clear")
	elif action=="back":
		room_page = false
		panel.queue_redraw()
		message = ""
	elif action=="quit":
		if startup or save_now():
			get_tree().quit()
	elif action=="relay":
		join_room(-1)
	elif action=="join":
		join_room(0)
	elif action in ["1","2","3"]:
		var index := action.to_int()
		if room_codes.get(index,"")!="" and host_names.get(index,"")!="":
			launch_room(index,room_codes[index],"")
		elif room_labels[index-1]=="New world" or room_codes.has(index):
			join_room(index)

func launch_room(index: int,room: String,server: String,via_invite := false) -> void:
	if not startup and not save_now():
		return
	var args := PackedStringArray(["--","--join",server,"--code",room])
	if index>0:
		args = PackedStringArray(["--","--host","--room-slot",str(index),"--code",room])
	var username: String = host_names.get(index,"")
	if username=="":
		username = username_input.text.strip_edges()
	Profiles.remember(username)
	args.append_array(["--username",username])
	if via_invite or (index>0 and online_service!=""):
		args.append("--relay")
	if OS.has_feature("editor"):
		args = PackedStringArray(["--path",ProjectSettings.globalize_path("res://")])+args
	OS.set_restart_on_exit(true,args)
	get_tree().quit()

func join_room(index: int) -> void:
	creating = index
	if not join_box:
		join_box = ConfirmationDialog.new()
		join_box.exclusive = true
		add_child(join_box)
		var form := VBoxContainer.new()
		join_box.add_child(form)
		internet_toggle = CheckBox.new()
		internet_toggle.text = "Host saved worlds through Render"
		form.add_child(internet_toggle)
		username_label = Label.new()
		username_label.text = "Username • Saved per world"
		form.add_child(username_label)
		username_input = LineEdit.new()
		username_input.placeholder_text = "Username • 1–16 letters, numbers or _"
		username_input.max_length = 16
		form.add_child(username_input)
		address = LineEdit.new()
		pin = LineEdit.new()
		address.text_changed.connect(func(value: String) -> void:
			if creating==0:
				pin.visible = not value.strip_edges().to_upper().begins_with("FH-"))
		address.max_length = 200
		form.add_child(address)
		pin.placeholder_text = "Room code (6+ letters or digits)"
		pin.max_length = 64
		form.add_child(pin)
		join_box.confirmed.connect(func() -> void:
			var server := address.text.strip_edges()
			var room := pin.text.strip_edges()
			if creating==-1:
				var cfg := ConfigFile.new()
				if internet_toggle.button_pressed:
					var service := InvitePeer.slug(server)
					if service.is_empty() or room.length()<16 or " " in room:
						message = "Check the Render URL and HOST_KEY."
						return
					cfg.set_value("online","service",service)
					cfg.set_value("online","key",room)
				if cfg.save(InvitePeer.SETTINGS)!=OK:
					message = "Cannot save relay settings"
					return
				open_rooms()
				message = "Hosting mode saved"
				return
			if not Profiles.valid_name(username_input.text.strip_edges()):
				message = "Use 1–16 letters, numbers or _ for your name."
				return
			if creating==0 and server.to_upper().begins_with("FH-"):
				var invite := InvitePeer.parse_invite(server)
				if invite.is_empty():
					message = "Paste the complete invite from your host."
					return
				launch_room(0,invite[0],invite[1],true)
				return
			var valid := RegEx.new()
			valid.compile("^[a-zA-Z0-9]{6,64}$")
			var name_rule := RegEx.new()
			name_rule.compile("^[a-zA-Z0-9][a-zA-Z0-9.-]*$")
			if not valid.search(room) or (creating==0 and not name_rule.search(server)):
				message = "Check server address and room code."
				return
			launch_room(creating,room,server))
	var setup := index==-1
	join_box.title = "Online hosting" if setup else ("Host world %d • Choose a username"%index if index>0 else "Join a world • Use your saved username")
	username_label.visible = not setup
	username_input.visible = not setup
	username_input.text = Profiles.last_name()
	join_box.ok_button_text = "Save settings" if setup else ("Host & Play" if index>0 else "Join")
	internet_toggle.visible = setup
	internet_toggle.button_pressed = true
	address.visible = index<=0
	address.placeholder_text = "https://your-service.onrender.com" if setup else "Paste an FH- invite or enter a direct IP"
	address.text = online_service+".onrender.com" if setup and online_service!="" else ""
	pin.visible = index<=0 or (online_service=="" and room_codes.get(index,"")=="")
	pin.secret = index<=0
	pin.placeholder_text = "Private HOST_KEY from Render" if setup else "Room code for direct IP only"
	pin.max_length = 192 if setup else 64
	pin.text = InvitePeer.settings().get_value("online","key","") if setup else (Crypto.new().generate_random_bytes(4).hex_encode() if index>0 else "")
	if index>0 and room_codes.get(index,"")!="":
		pin.text = room_codes[index]
	join_box.popup_centered(Vector2i(440,225))
	if not setup:
		username_input.grab_focus()
		username_input.select_all()

func _input(event: InputEvent) -> void:
	if $"../Overlay/Guide".page==8:
		return
	if join_box and join_box.visible:
		return
	if notice.visible and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		var point: Vector2 = event.position-notice.position
		if event.pressed and Rect2(Vector2.ZERO,notice.size).has_point(point):
			get_viewport().set_input_as_handled()
			if LATER.has_point(point):
				notice.hide()
				updates.finish()
			elif DOWNLOAD.has_point(point):
				if not panel.visible:
					$"../Combat".held = false
					$"../Combat".requested = false
					open_menu()
				choose("updates")
				choose("download")
			return
	if panel.visible and not updates.modal() and event is InputEventKey and event.pressed and event.keycode==KEY_F9:
		get_viewport().set_input_as_handled()
		if room_page:
			room_action("back")
		elif confirm=="":
			open_rooms()
		return
	if not panel.visible:
		if event is InputEventKey and event.pressed and event.keycode==KEY_F5 and session.state.health<=0 and not startup:
			choose("menu")
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_F5] and session.state.health>0 and not field.opened and $"../Overlay/Guide".page==0 and $"../Overlay".visible:
			if event.keycode==KEY_ESCAPE and $"../Garden".active:
				return
			$"../Combat".held = false
			$"../Combat".requested = false
			open_menu()
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		for action in buttons:
			if buttons[action].has_point(event.position):
				choose(action)
				return
	elif event is InputEventKey and event.pressed and not event.echo:
		var action: String = {KEY_1:"1",KEY_2:"2",KEY_3:"3",KEY_J:"join",KEY_M:"menu",KEY_S:"save",KEY_R:"restart",KEY_Q:"quit",KEY_ESCAPE:"back",KEY_F5:"back"}.get(event.keycode,"")
		if buttons.has(action):
			choose(action)

func label_at(box: Rect2,value: String,color: Color,px: int) -> void:
	panel.draw_string(ThemeDB.fallback_font,box.position+Vector2(0,box.size.y/2+px*0.35),value,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,px,color)

func button(action: String,box: Rect2,value: String) -> void:
	buttons[action] = box
	var active := box.has_point(panel.get_local_mouse_position()) or confirm==action
	Art.panel(panel,box,10,Color("755039") if active else Art.INK)
	label_at(box,value,Art.SAGE if not room_page and action==str(slot) else Art.CREAM,15)

func _exit_tree() -> void:
	store.finish_write()
	rooms.finish_write()

func _process(delta: float) -> void:
	for saves in [store,rooms]:
		if saves.writer!=null and not saves.writer.is_alive():
			if not saves.finish_write():
				field.tell("Save failed   •   "+saves.error)
			elif saves==store:
				field.tell("Day %d   •   Dawn saved"%session.state.day)
	if panel.visible:
		panel.queue_redraw()
	notice.visible = show_notice()
	if notice.visible:
		if not panel.visible:
			notice_time -= delta
		notice.position = Vector2(panel.size.x-notice.size.x-13,16 if panel.visible else 130)
		notice.queue_redraw()

func show_notice() -> bool:
	if not updates.background or updates.state!=Updater.AVAILABLE or confirm!="" or (join_box and join_box.visible):
		return false
	if panel.visible:
		return true
	return notice_time>0 and not get_tree().paused and not field.opened and session.state.health>0 and $"../Overlay/Guide".page==0

func paint_notice() -> void:
	Art.panel(notice,Rect2(Vector2.ZERO,notice.size),14)
	# Pixel arrow and tray.
	for i in 4:
		notice.draw_rect(Rect2(14+i*2,23+i*2,14-i*4,2),Art.SAGE)
	notice.draw_rect(Rect2(19,14,4,10),Art.SAGE)
	notice.draw_rect(Rect2(13,33,16,2),Art.BRASS)
	Art.label(notice,Vector2(120,23),"Update available",Art.SAGE,16)
	Art.label(notice,Vector2(109,47),"Build %s  •  %.1f MB"%[updates.latest,updates.bytes/1048576.0],Art.CREAM,13)
	for box: Rect2 in [LATER,DOWNLOAD]:
		var hover := box.has_point(notice.get_local_mouse_position())
		Art.panel(notice,box,8,Color("805635") if hover else (Color("445531") if box==DOWNLOAD else Art.INK))
		Art.label(notice,box.get_center(),"Later" if box==LATER else "Download",Art.CREAM,14)

func paint_updates() -> void:
	var origin := (panel.size/2-Vector2(235,125)).floor()
	panel.draw_rect(Rect2(Vector2.ZERO,panel.size),Color("1d1412db"))
	Art.panel(panel,Rect2(origin,Vector2(470,250)),22)
	label_at(Rect2(origin,Vector2(470,64)),"Fern Hollow   •   Updates",Art.CREAM,21)
	var versions := "Installed  "+updates.current if updates.packaged() else "Development copy"
	if updates.latest!="":
		versions += "     •     Latest  "+updates.latest
	label_at(Rect2(origin+Vector2(0,66),Vector2(470,30)),versions,Art.SAGE,16)
	label_at(Rect2(origin+Vector2(0,105),Vector2(470,42)),updates.status,Art.CREAM,15)
	if updates.state==Updater.INSTALLING:
		return
	button("back",Rect2(origin+Vector2(25,173),Vector2(162,44)),"Esc   Cancel" if updates.state in [Updater.DOWNLOADING,Updater.CHECKING] else "Esc   Back")
	var box := Rect2(origin+Vector2(200,173),Vector2(245,44))
	match updates.state:
		Updater.AVAILABLE: button("download",box,"Download update")
		Updater.VERIFIED: button("install",box,"Install & restart" if startup else "Save, install & restart")
		Updater.DONE: button("releases",box,"Open GitHub Releases")

func paint() -> void:
	buttons.clear()
	if updates.modal():
		paint_updates()
		return
	if room_page:
		paint_rooms()
		return
	var height := 354 if startup else 400
	var origin := (panel.size/2-Vector2(235,height*0.5)).floor()
	panel.draw_rect(Rect2(Vector2.ZERO,panel.size),Color("1d1412db"))
	Art.panel(panel,Rect2(origin,Vector2(470,height)),22)
	if confirm=="" and not world.touch_enabled:
		button("rooms",Rect2(origin+Vector2(25,-44),Vector2(258,38)),"F9    Multiplayer worlds")
		button("updates",Rect2(origin+Vector2(291,-44),Vector2(154,38)),"Updates")
	label_at(Rect2(origin,Vector2(470,64)),"Choose a journey" if startup else "Paused   •   Slot %d"%slot,Art.CREAM,21)
	if not startup and confirm=="":
		var gear := Rect2(origin+Vector2(404,13),Vector2(38,38))
		buttons.settings = gear
		Art.rim(panel,gear.get_center(),18,gear.has_point(panel.get_local_mouse_position()))
		Art.glyph(panel,"gear",gear.get_center(),1)
		if gear.has_point(panel.get_local_mouse_position()):
			Art.label(panel,gear.position+Vector2(-36,19),"Settings")
	for i in 3:
		var empty := labels[i]=="Empty"
		var verb := ("New journey" if startup else "Save a copy") if empty else "Resume"
		if empty and slot==i+1:
			verb = "Save here"
		var erasable := startup and not empty
		if erasable:
			var key := "clear%d"%(i+1)
			button(key,Rect2(origin+Vector2(355,65+i*51),Vector2(90,43)),"Selected" if confirm==key else "Clear")
		button(str(i+1),Rect2(origin+Vector2(25,65+i*51),Vector2(321 if erasable else 420,43)),"%d      %s      /      %s"%[i+1,labels[i],verb])
	label_at(Rect2(origin+Vector2(0,214),Vector2(470,40)),message if message else ("Each morning creates a checkpoint." if startup else "Restarting returns you to the start of this day."),Art.BRASS,14)
	if startup and confirm.begins_with("clear"):
		button("back",Rect2(origin+Vector2(25,272),Vector2(202,42)),"Esc    Cancel")
		button("erase",Rect2(origin+Vector2(243,272),Vector2(202,42)),"Erase permanently")
	elif startup:
		button("quit",Rect2(origin+Vector2(135,272),Vector2(200,42)),"Q    Quit")
	else:
		button("save",Rect2(origin+Vector2(25,258),Vector2(202,37)),"S    Save")
		button("restart",Rect2(origin+Vector2(243,258),Vector2(202,37)),"R    Restart day")
		button("back",Rect2(origin+Vector2(25,302),Vector2(202,37)),"Esc    Resume")
		button("quit",Rect2(origin+Vector2(243,302),Vector2(202,37)),"Q    Save & quit")


		button("menu",Rect2(origin+Vector2(25,346),Vector2(420,37)),"M    Save & return to journeys")
