extends Control

const Art = preload("res://scripts/hud_art.gd")
var net: Node
var opened := false
var failed := false
var discard := false
var buttons := {}
var local: Array[String] = []
var selected := 0
var public_ip := ""
var notice := ""
var looking := false
var reveal := false
var request := HTTPRequest.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(request)
	request.timeout = 8
	request.body_size_limit = 128
	request.request_completed.connect(received)
	if net.host:
		refresh()
	if net.dedicated:
		print("LAN addresses ",local)
		if OS.get_cmdline_user_args().has("--public-ip"):
			lookup()
		set_process_input(false)
		hide()

func refresh() -> void:
	local.clear()
	selected = 0
	for ip in IP.get_local_addresses():
		if ip.is_valid_ip_address() and not ":" in ip and not ip.begins_with("127.") and not ip.begins_with("169.254.") and ip!="0.0.0.0" and ip not in local:
			local.append(ip)

func lookup() -> void:
	if looking:
		return
	looking = true
	notice = "Looking up your public IPv4 address…"
	if request.request("https://api.ipify.org")!=OK:
		received(-1,0,PackedStringArray(),PackedByteArray())

func received(result: int,http: int,_headers: PackedStringArray,body: PackedByteArray) -> void:
	looking = false
	var ip := body.get_string_from_ascii().strip_edges()
	if result==HTTPRequest.RESULT_SUCCESS and http==200 and ip.is_valid_ip_address() and not ":" in ip:
		public_ip = ip
		notice = "Internet players need a reachable UDP port %d."%net.PORT
	else:
		public_ip = ""
		notice = "Lookup failed. Check your router's internet address."
	if net.dedicated:
		print("Public IPv4 ",public_ip if public_ip else notice)
	queue_redraw()

func copy_value(value: String) -> void:
	DisplayServer.clipboard_set(value)
	notice = "Copied to clipboard" if DisplayServer.clipboard_get()==value else "Clipboard unavailable"

func toggle() -> void:
	opened = not opened
	notice = ""
	reveal = false
	if opened:
		if net.host:
			refresh()
		net.c.held = false
		net.c.requested = false
		net.world.get_node("Overlay/PackUI").cancel_drag()
	buttons.clear()
	queue_redraw()

func select(action: String) -> void:
	if net.leaving:
		return
	match action:
		"menu","back": toggle()
		"settings": net.world.get_node("Overlay/Guide").open_settings()
		"lan": copy_value(local[selected])
		"next": selected = (selected+1)%local.size()
		"find": lookup()
		"public": copy_value(public_ip)
		"code": copy_value(net.code)
		"invite": copy_value(net.invite)
		"show": reveal = not reveal
		"save":
			failed = not net.save_world()
			notice = net.journal.rooms.error if failed else "World saved"
		"discard":
			discard = true
			net.finish_leave(false)
		"leave": net.leave(true)
		"quit": net.leave(false)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if net.world.get_node("Overlay/Guide").page==8:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_F5,KEY_F9,KEY_ESCAPE]:
			if not opened and event.keycode==KEY_ESCAPE and (net.f.opened or net.garden.active or net.world.get_node("Overlay/Guide").page!=0):
				return
			toggle()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		for key in buttons:
			if buttons[key].has_point(event.position):
				select(key)
				get_viewport().set_input_as_handled()
				return
	if opened:
		get_viewport().set_input_as_handled()

func button(key: String,title: String,x: int,y: int,w: int) -> void:
	var rect := Rect2((size/2).floor()+Vector2(x,y),Vector2(w,35))
	buttons[key] = rect
	Art.panel(self,rect,10,Color("755039") if rect.has_point(get_local_mouse_position()) else Art.INK)
	Art.label(self,rect.get_center(),title,Art.CREAM,14)

func _draw() -> void:
	buttons.clear()
	if net.world.get_node("Overlay/Guide").page==8:
		return
	var mid := (size/2).floor()
	if not opened:
		if net.f.opened or net.world.get_node("Overlay/Guide").page!=0:
			return
		var rect := Rect2(size.x-119,122,109,29)
		buttons.menu = rect
		Art.panel(self,rect,10)
		Art.label(self,rect.get_center(),"Esc   Room",Art.CREAM,13)
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("1d1412bb"))
	var hosting: bool = net.playing_host and net.ready_to_play
	var offset := 0 if hosting else -101
	Art.panel(self,Rect2(mid-Vector2(268,209+offset),Vector2(536,418+offset*2)),22)
	var title: String = "World %d   •   %d / 4 players"%[net.room_slot,net.roster.size()] if hosting else net.username
	Art.label(self,mid+Vector2(0,-175-offset),title+"   •   "+net.username if hosting else title,Art.CREAM,17)
	if net.ready_to_play and not net.relay_lost:
		var gear := Rect2(mid+Vector2(202,-194-offset),Vector2(38,38))
		buttons.settings = gear
		Art.rim(self,gear.get_center(),18,gear.has_point(get_local_mouse_position()))
		Art.glyph(self,"gear",gear.get_center(),1)
		if gear.has_point(get_local_mouse_position()):
			Art.label(self,gear.get_center()+Vector2(0,32),"Settings")
	if hosting and net.relay:
		if net.invite!="":
			Art.label(self,mid+Vector2(0,-130),"Online   •   Private invite",Art.SAGE,17)
			Art.label(self,mid+Vector2(0,-95),net.invite.left(45)+("…" if net.invite.length()>45 else ""))
			button("invite","Copy invite",-138,-67,276)
			Art.label(self,mid+Vector2(0,2),"Friends paste it in Join a world. It expires when you leave.",Art.BRASS,14)
		else:
			Art.label(self,mid+Vector2(0,-71),net.status)
		button("save","Save world",-239,37,478)
	elif hosting:
		Art.label(self,mid+Vector2(-98,-129),"LAN    "+("No address" if local.is_empty() else local[selected]))
		if local.size()>1:
			button("next","Next",47,-146,64)
		if not local.is_empty():
			button("lan","Copy LAN IP",120,-146,119)
		Art.label(self,mid+Vector2(-98,-84),"Internet    "+("via ipify.org" if public_ip=="" else public_ip))
		if public_ip=="":
			button("find","Checking…" if looking else "Find public IP",72,-101,167)
		else:
			button("public","Copy public IP",72,-101,167)
		Art.label(self,mid+Vector2(-98,-39),"Room code    "+(net.code.left(20)+("…" if net.code.length()>20 else "") if reveal else "••••••••"))
		button("show","Hide" if reveal else "Show",47,-56,64)
		button("code","Copy code",120,-56,119)
		Art.label(self,mid+Vector2(0,9),"Send the IP and room code privately. Friends join with F5 → F9.",Art.BRASS,13)
		button("save","Save world",-239,37,478)
	Art.label(self,mid+Vector2(0,96+offset),notice if notice else ("Leaving ends the session for everyone." if hosting else "The world keeps running while this menu is open."),Art.SAGE,14)
	button("leave","Save & return to worlds" if net.ready_to_play else "Leave to worlds",-239,119+offset,273)
	if failed:
		button("discard","Quit without saving",43,119+offset,196)
	else:
		button("quit","Save & quit" if net.ready_to_play else "Quit game",43,119+offset,196)
	Art.label(self,mid+Vector2(0,178+offset),"Esc    Back",Art.BRASS,14)
	buttons.back = Rect2(mid+Vector2(-80,160+offset),Vector2(160,35))
