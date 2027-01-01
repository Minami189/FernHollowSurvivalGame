extends Node2D

const Hero = preload("res://scenes/player.tscn")
const Pack = preload("res://scripts/pack.gd")
const Art = preload("res://scripts/hud_art.gd")
const Atlas = preload("res://scripts/atlas.gd")
const PORT := 28741
const SAVE := "user://campaign_coop.dat"
const COLORS := ["ffca73","83efc7","85cbff","ff96aa"]
@onready var world := get_parent()
@onready var c := $"../Combat"
@onready var playing_host := OS.get_cmdline_user_args().has("--host")
@onready var host := playing_host or OS.get_cmdline_user_args().has("--dedicated")
const InvitePeer = preload("res://scripts/invite_peer.gd")
var relay: InvitePeer
var invite := ""
var peer = ENetMultiplayerPeer.new()
var relay_lost := false

func open_relay(endpoint: String,key: String) -> Error:
	get_tree().paused = true
	status = "Connecting to relay • First start may take a minute"
	relay.hosted.connect(func(value: String) -> void:
		invite = value
		get_tree().paused = false
		if dedicated:
			get_tree().paused = roster.is_empty()
			print("Invite ",invite)
		else:
			f.tell("Online • Press Esc to copy your invite"))
	relay.failed.connect(func(reason: String) -> void:
		invite = ""
		relay_lost = true
		status = rejected if rejected!="" else reason
		get_tree().paused = true)
	return relay.start(host,endpoint,key)

var roster := {}
var bodies := {}
@onready var journal := $"../Journal"
@onready var hero := $"../Player"
@onready var f := $"../Foraging"
@onready var garden := $"../Garden"
var pending := {}
var status := "Connecting…"
var hud := Control.new()
var code := ""
var frame := 0
var receiving := -1
var latest_part := -1
var chunks := {}
var ready_to_play := false
var checkpoint := {}
var revision := 0
var ping_ms := {}
var last_probe := 0

@rpc("any_peer","call_remote","unreliable")
func probe(stamp: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if ready_to_play and ((host and roster.has(sender)) or (not host and sender==1)):
		echo_probe.rpc_id(sender,stamp)

@rpc("any_peer","call_remote","unreliable")
func echo_probe(stamp: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if stamp==last_probe and ((host and roster.has(sender)) or (not host and sender==1)):
		ping_ms[sender] = Time.get_ticks_msec()-stamp

func ping_text() -> String:
	var readings := PackedStringArray()
	for id in ping_ms:
		if roster.has(id):
			readings.append((str(roster[id].username) if host else "Host")+" %d ms"%ping_ms[id])
	return "   ".join(readings)

var ghost_offset := Vector2.ZERO

func spectate(delta: float) -> void:
	var cam: Camera2D = hero.get_node("Camera")
	if c.survival.health>0:
		ghost_offset = Vector2.ZERO
	elif not menu.opened and not leaving:
		var direction: Vector2 = hero.get_node("Desktop").movement_input()
		var bounds := Atlas.BOUNDS
		if Atlas.in_cave(hero.position):
			bounds = Rect2(Atlas.CAVE-Vector2(620,560),Vector2(1240,1740))
		var point: Vector2 = hero.position+ghost_offset+direction*300.0*delta
		ghost_offset = point.clamp(bounds.position,bounds.end-Vector2.ONE)-hero.position
	cam.position = ghost_offset

func paint_ghost(at: Vector2) -> void:
	var t := Time.get_ticks_msec()*0.005
	draw_set_transform((at+Vector2(0,-28+sin(t)*3)).round())
	var pale := Color("bcfaffcf")
	draw_rect(Rect2(-6,-10,12,3),pale)
	draw_rect(Rect2(-9,-7,18,13),pale)
	for x in [-9,-3,3]:
		draw_rect(Rect2(x,6,5,3+roundf(sin(t+x)*2)),pale)
	for x in [-5,2]:
		draw_rect(Rect2(x,-4,3,5),Color("264059"))
	draw_set_transform(Vector2.ZERO)

@rpc("any_peer","call_remote","reliable")
func locate(kind: String,seconds := 0) -> void:
	var id := multiplayer.get_remote_sender_id()
	if host and roster.has(id) and (kind in Atlas.TRACKABLE or kind in Atlas.FLORA) and roster[id].hp>0:
		var point := preload("res://scripts/pack_ui.gd").nearest_target(c,kind,roster[id].pos)
		located.rpc_id(id,kind,point)
		if seconds>0:
			share_bloom(id,kind,point,mini(seconds,60))

@rpc("authority","call_remote","reliable")
func located(kind: String,point: Vector2) -> void:
	var ui := $"../Overlay/PackUI"
	if ui.remote_target==kind:
		ui.remote_point = point
		ui.compass_point = point

func share_bloom(id: int,kind: String,point: Vector2,seconds: int) -> void:
	if not ready_to_play or not roster.has(id):
		return
	for peer in roster:
		if peer==1:
			receive_bloom(revision,roster[id].username,kind,point,seconds)
		else:
			receive_bloom.rpc_id(peer,revision,roster[id].username,kind,point,seconds)

@rpc("authority","call_remote","reliable")
func receive_bloom(epoch: int,owner: String,kind: String,point: Vector2,seconds: int) -> void:
	if revision==epoch:
		$"../Overlay/Guide".bloom_ping(self,owner,kind,point,seconds)

var pings: Array[Dictionary] = []
var fire_origins := {}
var selected_buildings := {}
const WorldChunks = preload("res://scripts/world_chunks.gd")
var peer_regions := {}
var active_cells := {}

# The host runs the union once, even when several guests share a cell.
func refresh_regions() -> void:
	var dirty := peer_regions.size()!=roster.size()
	for id in roster:
		var region := WorldChunks.interest(roster[id].pos)
		if region!=peer_regions.get(id,Rect2i()):
			dirty = true
			break
	if not dirty:
		return
	peer_regions.clear()
	active_cells.clear()
	for id in roster:
		var region := WorldChunks.interest(roster[id].pos)
		peer_regions[id] = region
		for y in range(region.position.y,region.end.y):
			for x in range(region.position.x,region.end.x):
				active_cells[Vector2i(x,y)] = true

func active_at(p: Vector2) -> bool:
	return active_cells.is_empty() or active_cells.has(WorldChunks.cell(p))

var companions := {}

var dedicated := false

const Profiles = preload("res://scripts/room_profiles.gd")
var profiles := Profiles.new()
var username := ""
var rejected := ""
var leaving := false
var leave_to_menu := false
var identifying := {}
var waiting_for := {}
var room_slot := 1
var menu := preload("res://scripts/room_menu.gd").new()

func save_world(background := false) -> bool:
	if not host or not ready_to_play:
		return false
	var resume: Dictionary = journal.snapshot()
	if resume.life.day>checkpoint.life.day and not resume.life.night:
		profiles.morning()
		checkpoint = resume.duplicate(true)
		checkpoint.life.health = maxf(1,checkpoint.life.health)
	if resume.life.health<=0:
		# A local host needs a living character when starting alone again.
		resume.life.health = 1.0
		resume.life.cause = ""
	resume.room_code = code
	resume.host_name = username if playing_host else ""
	profiles.store_in(resume)
	if background:
		resume.guests = resume.guests.duplicate(true)
		resume.guest_dawn = resume.guest_dawn.duplicate(true)
		return journal.rooms.autosave(room_slot,checkpoint,resume)
	return journal.rooms.commit(room_slot,checkpoint,resume)

func leave(to_menu: bool) -> void:
	if leaving:
		return
	flush_box(true)
	if playing_host and ready_to_play and not relay_lost and roster.size()>1:
		leaving = true
		get_tree().paused = true
		menu.notice = "Saving characters…"
		for id in roster:
			if id!=1:
				waiting_for[id] = true
				request_final.rpc_id(id,revision)
		var until := Time.get_ticks_msec()+2500
		while not waiting_for.is_empty() and Time.get_ticks_msec()<until:
			await get_tree().process_frame
		leaving = false
		get_tree().paused = false
		if not waiting_for.is_empty():
			waiting_for.clear()
			if not menu.opened:
				menu.toggle()
			menu.notice = "Guest sync timed out • Retry or quit without saving"
			menu.failed = true
			return
	if not host and ready_to_play and not relay_lost:
		leaving = true
		leave_to_menu = to_menu
		get_tree().paused = true
		menu.notice = "Saving character…"
		submit.rpc_id(1,revision,Profiles.capture(self),true)
		await get_tree().create_timer(5.0).timeout
		if leaving:
			saved(false)
		return
	finish_leave(to_menu)

func finish_leave(to_menu: bool) -> void:
	if playing_host and ready_to_play and not menu.discard and not save_world():
		if not menu.opened:
			menu.toggle()
		menu.notice = "Save failed • Retry or exit without saving"
		menu.failed = true
		return
	if to_menu:
		var args := PackedStringArray(["--","--rooms"])
		if OS.has_feature("editor"):
			args = PackedStringArray(["--path",ProjectSettings.globalize_path("res://")])+args
		OS.set_restart_on_exit(true,args)
	# Let the mixer release the looping track before the audio driver closes.
	leaving = true
	$"../Score".set_process(false)
	$"../Score".music.stop()
	await get_tree().create_timer(0.09,true,false,true).timeout
	get_tree().quit()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready() and not dedicated:
		leave(false)

func start_host() -> bool:
	if dedicated:
		journal.rooms.folder = "user://dedicated"+preload("res://scripts/world_layout.gd").SLOT_SUFFIX
	var data: Dictionary = journal.rooms.load_slot(room_slot)
	if not journal.rooms.error.is_empty():
		status = "Cannot load this world • "+journal.rooms.error
		return false
	if not data.is_empty():
		profiles.load_from(data.resume)
		if playing_host and data.resume.get("host_name","")!="":
			username = data.resume.host_name
		checkpoint = data.dawn
		journal.restore(data.resume)
		migrate_boxes()
	elif dedicated and preload("res://scripts/world_layout.gd").SLOT_SUFFIX=="" and FileAccess.file_exists(SAVE):
		# Preserve the old shared dawn file for standalone dedicated servers.
		var legacy := FileAccess.open(SAVE,FileAccess.READ)
		if legacy:
			var record = legacy.get_var(false)
			if journal.check.valid(record):
				checkpoint = record
				journal.restore(record)
	ready_to_play = true
	if (data.is_empty() or not data.resume.has("world_id") or data.resume.get("room_code")!=code) and not save_world():
		status = "Cannot create world • "+journal.rooms.error
		ready_to_play = false
		return false
	return true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	dedicated = host and not playing_host
	c.coop = self
	c.trials.network = self
	if host:
		c.barrage.changed.connect(send_bullets)
	journal.process_mode = Node.PROCESS_MODE_DISABLED
	checkpoint = journal.snapshot()
	if not host:
		c.wild.set_physics_process(false)
		$"../Waves".set_physics_process(false)
		get_tree().paused = true
	if dedicated:
		hero.hide()
		hero.get_node("Desktop").process_mode = Node.PROCESS_MODE_DISABLED
		hero.get_node("Body").disabled = true
		get_tree().paused = true
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.layer = 12
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 12
	hud.draw.connect(display)
	menu.net = self
	layer.add_child(menu)
	if not dedicated:
		get_tree().auto_accept_quit = false
	var args := OS.get_cmdline_user_args()
	username = "Host" if host else Profiles.last_name()
	if not host and username=="" and not args.has("--username"):
		username = "Guest_"+Crypto.new().generate_random_bytes(3).hex_encode()
		Profiles.remember(username)
	if args.has("--username"):
		username = args[args.find("--username")+1].strip_edges() if args.find("--username")+1<args.size() else ""
	if not Profiles.valid_name(username):
		status = "Use 1–16 letters, digits or _ for your name"
		get_tree().paused = true
		return
	if args.has("--room-slot") and args.find("--room-slot")+1<args.size():
		room_slot = clampi(args[args.find("--room-slot")+1].to_int(),1,3)
	if args.has("--code") and args.find("--code")+1<args.size():
		code = args[args.find("--code")+1]
	if code.length()<6:
		status = "A room code of at least six characters is required"
		set_physics_process(false)
		return
	var err: int
	if args.has("--relay"):
		relay = InvitePeer.new()
		peer = relay
	if host:
		multiplayer.peer_connected.connect(func(id: int) -> void: pending[id] = Time.get_ticks_msec())
		multiplayer.peer_disconnected.connect(left)
		if relay:
			var cfg := InvitePeer.settings()
			var service: String = cfg.get_value("online","service","")
			var key: String = cfg.get_value("online","key","")
			if OS.has_feature("editor") and args.has("--local-relay"):
				service = "localhost"
				key = OS.get_environment("HOST_KEY")
			err = open_relay(service,key)
		else:
			err = peer.create_server(PORT,8)
		if err!=OK:
			get_tree().paused = true
			status = "Check relay settings" if relay else "Cannot host • Check whether UDP 28741 is in use"
			set_physics_process(false)
			return
		if not start_host():
			peer.close()
			get_tree().paused = true
			return
		if relay or dedicated:
			get_tree().paused = true
	else:
		multiplayer.connected_to_server.connect(func() -> void: enter.rpc_id(1,code))
		multiplayer.connection_failed.connect(func() -> void:
			if not relay:
				status = "Connection failed • Check server address and UDP port")
		multiplayer.server_disconnected.connect(func() -> void:
			for id in roster.keys():
				left(id)
			ready_to_play = false
			get_tree().paused = true
			if rejected!="":
				status = rejected
			elif not relay:
				status = "Disconnected • Check room code and server capacity")
		var i := args.find("--join")+1
		err = open_relay(args[i],code) if relay else peer.create_client(args[i] if i<args.size() else "127.0.0.1",PORT)
	if err!=OK:
		status = "Network error "+error_string(err)
		push_error(status)
		set_physics_process(false)
		return
	multiplayer.multiplayer_peer = peer
	if host:
		if not relay:
			print("Expedition ready on UDP ",PORT)
		if playing_host:
			add_survivor(1,username)

@rpc("any_peer","call_remote","reliable")
func enter(pin: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not host or not pending.has(id) or leaving:
		return
	if pin!=(relay.token if relay else code) or roster.size()>=4:
		peer.disconnect_peer(id)
		return
	identifying[id] = true
	identify.rpc_id(id,profiles.world_id)

@rpc("authority","call_remote","reliable")
func identify(server: String) -> void:
	if not host and not ready_to_play:
		register_name.rpc_id(1,username,Profiles.ticket(server,username))

@rpc("authority","call_remote","reliable")
func deny(reason: String) -> void:
	rejected = reason
	status = reason
	peer.close()

@rpc("any_peer","call_remote","reliable")
func register_name(value: String,ticket: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not host or leaving or not pending.has(id) or not identifying.erase(id):
		return
	if not Profiles.valid_name(value) or ticket.length()!=64 or not ticket.is_valid_hex_number(false):
		deny.rpc_id(id,"Cannot save username • Check local files")
		return
	if roster.size()>=4:
		deny.rpc_id(id,"World is full")
		return
	var key := value.to_lower()
	for player in roster.values():
		if player.username.to_lower()==key:
			deny.rpc_id(id,"Name in use • Esc to choose another")
			return
	if profiles.accounts.has(key):
		if profiles.accounts[key].owner!=ticket.sha256_text():
			deny.rpc_id(id,"Name reserved • Use your original profile")
			return
	else:
		profiles.accounts[key] = {"owner":ticket.sha256_text(),"name":value,"state":{}}
	pending.erase(id)
	var account: Dictionary = profiles.accounts[key]
	add_survivor(id,account.name)
	den_cache.clear()

	var data: Dictionary = journal.snapshot()
	var base: Dictionary = journal.check.initial
	data.field.read_items = {}
	for field in Profiles.FIELD:
		data.field[field] = base.field[field]
	for stat in Profiles.LIFE:
		data.life[stat] = base.life[stat]
	for trial in Profiles.TRIALS:
		data.trials[trial] = base.trials[trial]
	data.map_cover = base.map_cover
	data.has_dashed = false
	data.hero = base.hero.duplicate(true)
	if data.fire_present and data.campfire!=base.campfire:
		data.hero.position = data.campfire
	data.combat.shots = []
	data.combat.recovery = 0.0
	var packed := var_to_bytes(data)
	bootstrap.rpc_id(id,packed.compress(FileAccess.COMPRESSION_ZSTD),packed.size(),revision,roster[id].color,account.state,profiles.dawn.get(key,{}))
	get_tree().paused = false

func add_survivor(id: int,value: String) -> void:
	var slot := 0
	var taken := roster.values().map(func(a): return a.color)
	while slot in taken:
		slot += 1
	roster[id] = {"username":value,"tick":-1,"pos":hero.position,"hp":100.0,"color":slot,"aim":Vector2.RIGHT,"help":false,"held":"","swing":0.0,"gear":false,"revive":0.0,"pets":[]}
	if id==1:
		bodies[id] = hero
	else:
		make_body(id)

func make_body(id: int) -> void:
	var body = Hero.instantiate()
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	body.position = roster[id].pos
	body.get_node("Desktop").process_mode = Node.PROCESS_MODE_DISABLED
	body.get_node("Camera").enabled = false
	body.get_node("Body").disabled = true
	body.get_node("Avatar").peer_state = roster[id]
	world.add_child.call_deferred(body,true)
	bodies[id] = body

func left(id: int) -> void:
	ping_ms.erase(id)
	for key in editors.keys():
		if editors[key]==id:
			editors.erase(key)
	fire_origins.erase(id)
	selected_buildings.erase(id)
	waiting_for.erase(id)
	identifying.erase(id)
	if host and roster.has(id) and ready_to_play and not save_world():
		push_warning("Could not save departing guest")
	pending.erase(id)
	roster.erase(id)
	for pet in companions.get(id,[]):
		pet.queue_free()
	companions.erase(id)
	if bodies.has(id):
		bodies[id].queue_free()
		bodies.erase(id)
	if dedicated and roster.is_empty():
		get_tree().paused = true

func reset_local() -> void:
	ghost_offset = Vector2.ZERO
	hero.get_node("Camera").position = Vector2.ZERO
	editors.clear()
	known_boxes.clear()
	den_cache.clear()
	editing_key = ""
	pending_menu = ""
	pings.clear()
	$"../Overlay/Guide".queue_redraw()
	fire_origins.clear()
	selected_buildings.clear()
	chunks.clear()
	latest_part = -1
	for body in bodies.values():
		if body!=hero:
			var avatar = body.get_node("Avatar")
			avatar.motion.reset()
			avatar.position = Vector2.ZERO
			avatar.last_tick = -1
	$"../Overlay/Guide".show_page(0)
	journal.restore(checkpoint)
	if host:
		# Pre-shared-storage dawn profiles may still contain private stacks.
		migrate_boxes()
	c.player = hero
	c.halls.rollback(c)
	hero.stun_time = 0
	c.survival.cause = ""
	f.tell("Team down   •   Back at dawn")

@rpc("authority","call_remote","reliable")
func bootstrap(packet: PackedByteArray,length: int,epoch: int,slot: int,state: Dictionary,morning: Dictionary) -> void:
	if host or length<=0 or length>16777216:
		return
	var data: Variant = bytes_to_var(packet.decompress(length,FileAccess.COMPRESSION_ZSTD))
	if not data is Dictionary or not journal.check.valid(data):
		status = "Could not load the shared forest"
		return
	revision = epoch
	data.hero.position += [Vector2.ZERO,Vector2(0,42),Vector2(-40,42),Vector2(40,42)][slot]
	checkpoint = data.duplicate(true)
	if not morning.is_empty():
		Profiles.apply(checkpoint,morning)
	if not state.is_empty():
		Profiles.apply(data,state)
	journal.restore(data)
	ready_to_play = true
	status = ""
	print("Campaign connected")

@rpc("any_peer","call_remote","reliable")
func submit(epoch: int,state: Dictionary,final_save: bool,reply := false) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not host or not roster.has(id):
		return
	if epoch!=revision or var_to_bytes(state).size()>131072 or not Profiles.acceptable(state,journal.check):
		if final_save:
			saved.rpc_id(id,false)
		return
	var key: String = roster[id].username.to_lower()
	profiles.accounts[key].state = state
	f.crafting.gourmet.observe(state.field.discovery)
	if reply:
		waiting_for.erase(id)
	if final_save:
		saved.rpc_id(id,save_world())

@rpc("authority","call_remote","reliable")
func request_final(epoch: int) -> void:
	if not host and ready_to_play and revision==epoch:
		flush_box(true)
		submit.rpc_id(1,revision,Profiles.capture(self),false,true)

@rpc("authority","call_remote","reliable")
func saved(success: bool) -> void:
	if not leaving:
		return
	leaving = false
	if success:
		finish_leave(leave_to_menu)
		return
	get_tree().paused = not ready_to_play or relay_lost
	if not menu.opened:
		menu.toggle()
	menu.notice = "Save unconfirmed • Retry or quit without saving"
	menu.failed = true

func local_state() -> Dictionary:
	var shots := PackedVector2Array()
	for shot in c.spores:
		shots.append(shot.point)
	var pets := []
	for pet in garden.allies:
		pets.append([pet.kind,pet.position,pet.facing,pet.remaining,pet.mark,pet.flash,pet.tracer,pet.goal,pet.bolts,pet.hp,pet.maximum])
	var effects := Vector3(hero.shield_time,hero.grass_time,c.implants.roll_left)
	return {"suns":c.sun_targets(),"view":hero.position+ghost_offset,"passive":garden.order==2,"charge":c.charge/c.CHARGE_TIME,"flame":c.flame_left,"riding":hero.riding,"tick":frame,"pos":hero.position,"aim":hero.aim,"hp":c.survival.health,"held":f.bag.slots[f.selected].get("id",""),"help":hero.get_node("Desktop").interacting() and not f.opened and not menu.opened,"gear":f.armor>0,"swing":maxf(c.slash,c.attack_time),"pets":pets,"shots":shots,"effects":effects}

@rpc("any_peer","call_remote","unreliable_ordered",1)
func update_player(epoch: int,data: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not host or epoch!=revision or not roster.has(id):
		return
	if not data.get("tick") is int or data.tick<=roster[id].tick:
		return
	if not data.get("pos") is Vector2 or not data.pos.is_finite() or not Atlas.playable(data.pos) or not data.get("aim") is Vector2 or not data.aim.is_finite():
		return
	if not data.get("hp") is float or not is_finite(data.hp) or not data.get("help") is bool or not data.get("gear") is bool or not data.get("swing") is float:
		return
	if not is_finite(data.swing) or not data.get("held") is String or (data.held!="" and not Pack.CATALOG.has(data.held)):
		return
	if not data.get("shots") is PackedVector2Array or data.shots.size()>100:
		return
	if not data.get("pets") is Array or data.pets.size()>32:
		return
	for pet in data.pets:
		if not pet is Array or pet.size()!=11 or not pet[1] is Vector2 or not pet[0] is String or not Atlas.ROLES.has(pet[0]) or not pet[1].is_finite():
			return
		for i in [2,3,5,6,9,10]:
			if not pet[i] is float or not is_finite(pet[i]):
				return
		if not pet[4] is Vector2 or not pet[4].is_finite() or not pet[7] is Vector2 or not pet[7].is_finite():
			return
		if not pet[8] is PackedVector2Array or pet[8].size()>4 or pet[9]<0 or pet[10]<=0:
			return
	var effects: Variant = data.get("effects",Vector3.ZERO)
	if not effects is Vector3 or not effects.is_finite():
		return
	var suns: Variant = data.get("suns",{})
	if not suns is Dictionary or suns.size()>128:
		return
	var deadlines := {}
	for key in suns:
		if key is String and suns[key] is float and is_finite(suns[key]):
			deadlines[key] = Time.get_ticks_msec()+roundi(clampf(suns[key],0,2)*1000)
	roster[id].sun_until = deadlines
	roster[id].passive = data.get("passive",false)==true
	roster[id].effects = effects.clamp(Vector3.ZERO,Vector3(5,2,7))
	roster[id].riding = data.get("riding",false)==true
	roster[id].charge = clampf(data.charge,0,1) if data.get("charge") is float and is_finite(data.charge) else 0.0
	roster[id].flame = clampf(data.flame,0,0.51) if data.get("flame") is float else 0.0
	for k in ["tick","pos","hp","aim","held","help","gear","swing","pets","shots"]:
		roster[id][k] = data[k]
	var view: Variant = data.get("view",data.pos)
	roster[id].view = view if data.hp<=0 and view is Vector2 and view.is_finite() and Atlas.playable(view) else data.pos
	bodies[id].position = data.pos

func live_players() -> Array:
	var result := []
	for id in roster:
		if roster[id].hp>0 and bodies.has(id) and bodies[id].is_inside_tree():
			result.append(bodies[id])
	return result

# Launches and ray removals use the same ordered stream as wounds and
# bootstrap, so even a short-lived shot cannot disappear between snapshots.
func send_bullets() -> void:
	for id in roster:
		if id!=1:
			show_bullets.rpc_id(id,revision,c.barrage.fans)

@rpc("authority","call_remote","reliable")
func show_bullets(epoch: int,fans: Array) -> void:
	if not host and ready_to_play and epoch==revision:
		c.barrage.fans.assign(fans)
		queue_redraw()

func nearest(p: Vector2,boss: Node2D = null) -> CharacterBody2D:
	var best := INF
	var target = hero
	for id in roster:
		if roster[id].hp<=0 or not bodies.has(id):
			continue
		var d := p.distance_squared_to(roster[id].pos)
		if boss!=null and not Atlas.inside(boss,roster[id].pos):
			d += 1.0e10
		if d<best:
			best = d
			target = bodies[id]
	return target

func damage(body: Node,amount: float,source: Vector2,attacker: String,knockback: bool,effect := "") -> void:
	var id = bodies.find_key(body)
	if id!=null and id!=1:
		wound.rpc_id(id,amount,source,attacker,knockback,effect)

@rpc("authority","call_remote","reliable")
func wound(amount: float,source: Vector2,attacker: String,knockback: bool,effect := "") -> void:
	if effect!="":
		c.boss_hit(hero,amount,source,attacker,effect)
	elif hero.shield_time<=0 and hero.dash_left<=0:
		c.hurt_player(amount,source,attacker,knockback)
		if attacker=="frost_maw" and hero.shield_time<=0:
			hero.slow_time = 3.0

func helping() -> bool:
	for a in roster.values():
		if a.hp<=0 and hero.position.distance_to(a.pos)<74:
			return true
	return false

func team(delta: float) -> void:
	var alive := false
	for id in roster:
		var a: Dictionary = roster[id]
		if a.hp>0:
			alive = true
			continue
		var assisting := false
		for other in roster.values():
			if other.hp>0 and other.help and a.pos.distance_to(other.pos)<74:
				assisting = true
		a.revive = a.revive+delta if assisting else 0.0
		if a.revive>=2:
			a.revive = 0.0
			a.hp = 20.0
			if id==1:
				raise_player()
			else:
				raise_player.rpc_id(id)
	if not alive and not roster.is_empty():
		revision += 1
		profiles.rollback()
		reset_local()
		if not save_world():
			f.tell("World save failed")
		peer_regions.clear()
		active_cells.clear()
		previous_plants.clear()
		previous_drops.clear()
		for id in roster:
			var member: Dictionary = roster[id]
			member.revive = 0.0
			member.help = false
			if id==1:
				member.hp = c.survival.health
			else:
				var saved_state: Dictionary = profiles.accounts[member.username.to_lower()].state
				member.hp = saved_state.get("life",journal.check.initial.life).health
				rewind.rpc_id(id,revision,checkpoint.field.garden,checkpoint.field.drops,checkpoint.field.get("containers",{}),member.hp)
		send_bullets()

@rpc("authority","call_remote","reliable")
func raise_player() -> void:
	c.survival.health = 20
	spectate(0.0)
	hero.shield_time = 2.0
	c.survival.cause = ""
	c.survival.exposure = 0.0

@rpc("authority","call_remote","reliable")
func rewind(epoch: int,plants: Array,drops: Dictionary,boxes: Dictionary,restored_health: float) -> void:
	checkpoint.life.health = restored_health
	checkpoint.field.garden = plants
	checkpoint.field.drops = drops
	checkpoint.field.containers = boxes
	revision = epoch
	receiving = -1
	reset_local()

func _physics_process(delta: float) -> void:
	hud.queue_redraw()
	menu.queue_redraw()
	if host:
		for id in pending.keys():
			if Time.get_ticks_msec()-pending[id]>8000:
				pending.erase(id)
				peer.disconnect_peer(id)
	if not ready_to_play or relay_lost or (relay and host and invite.is_empty()):
		return
	if leaving:
		return
	frame += 1
	if frame%60==1:
		last_probe = Time.get_ticks_msec()
		if not host:
			probe.rpc_id(1,last_probe)
		else:
			for id in roster:
				if id==1:
					continue
				probe.rpc_id(id,last_probe)
	spectate(delta)
	if editing_key!="":
		flush_box(not f.opened or not box_near(editing_key,hero.position))
	journal.exploration.visit(hero.position)
	if not host and (frame==1 or frame%60==0):
		submit.rpc_id(1,revision,Profiles.capture(self),false)
	if c.survival.health<=0:
		if f.opened:
			f._menu("")
		if $"../Overlay/Guide".page!=0:
			$"../Overlay/Guide".show_page(0)
	if host:
		if roster.is_empty():
			return
		if playing_host:
			roster[1].merge(local_state(),true)
		elif dedicated:
			hero.position = nearest(hero.position).position
			c.survival.health = 100
			c.survival.hunger = 100
		refresh_regions()
		team(delta)
		if journal.rooms.writer!=null and not journal.rooms.writer.is_alive() and not journal.rooms.finish_write():
			f.tell("World save failed")
		if c.survival.day>checkpoint.life.day:
			if not save_world(true):
				f.tell("World save failed")
			for id in roster:
				if id!=1:
					dawn.rpc_id(id,c.survival.day,profiles.dawn.get(roster[id].username.to_lower(),{}))
		elif frame%1800==0 and not save_world(true):
			push_warning("Multiplayer autosave failed")
		if roster.size()>int(playing_host):
			# Keep player poses independent of the larger enemy snapshots.
			if frame%2==0:
				if $"../Overlay/Guide".page==1:
					$"../Overlay/Guide".queue_redraw()
				for id in roster:
					if id!=1:
						var others := roster.duplicate()
						others[id] = {"username":roster[id].username,"color":roster[id].color,"revive":roster[id].revive}
						team_pose.rpc_id(id,revision,others)
			if frame%3==0:
				publish()
	elif frame%2==0:
		update_player.rpc_id(1,revision,local_state())
	draw_team()

@rpc("authority","call_remote","reliable")
func dawn(day: int,morning: Dictionary) -> void:
	checkpoint = journal.snapshot()
	if not morning.is_empty():
		Profiles.apply(checkpoint,morning)
	checkpoint.life.day = day
	checkpoint.life.night = false
	checkpoint.life.elapsed = 0.0

@rpc("authority","call_remote","unreliable_ordered",3)
func team_pose(epoch: int,players: Dictionary) -> void:
	if not host and ready_to_play and epoch==revision:
		roster = players
		var local := local_state()
		local.merge(players[multiplayer.get_unique_id()])
		roster[multiplayer.get_unique_id()] = local
		if $"../Overlay/Guide".page==1:
			$"../Overlay/Guide".queue_redraw()
		if roster.has(multiplayer.get_unique_id()):
			username = roster[multiplayer.get_unique_id()].username

func draw_team() -> void:
	var me := multiplayer.get_unique_id()
	for id in bodies.keys():
		if not roster.has(id):
			left(id)
	for id in roster:
		if id==me:
			continue
		if not bodies.has(id):
			make_body(id)
		var body = bodies[id]
		var a: Dictionary = roster[id]
		body.position = a.pos
		body.get_node("Avatar").receive_pose(a)
		var views: Array = companions.get(id,[])
		while views.size()>a.pets.size():
			views.pop_back().queue_free()
		for i in a.pets.size():
			var record: Array = a.pets[i]
			if views.size()<=i or views[i].kind!=record[0]:
				var pet = preload("res://scripts/companion.gd").new()
				pet.kind = record[0]
				pet.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
				pet.network_motion = preload("res://scripts/remote_motion.gd").new()
				pet.process_mode = Node.PROCESS_MODE_DISABLED
				garden.add_child(pet)
				if views.size()>i:
					views[i].queue_free()
					views[i] = pet
				else:
					views.append(pet)
			var view = views[i]
			view.network_motion.push(a.tick,record[1])
			for j in range(2,record.size()):
				view.set(["facing","remaining","mark","flash","tracer","goal","bolts","hp","maximum"][j-2],record[j])
		companions[id] = views
	queue_redraw()

# Isolate one-shot heavy weapon cues from pose traffic and routine footsteps.
# Only the fracture may originate away from a player's current location.
func weapon_cue(kind: String, point: Vector2, sender := 1) -> void:
	if not ready_to_play:
		return
	if not host:
		receive_weapon_cue.rpc_id(1,revision,kind,point)
		return
	for id in roster:
		if id!=1 and id!=sender and roster[id].pos.distance_to(point)<660:
			receive_weapon_cue.rpc_id(id,revision,kind,point)

@rpc("any_peer","call_remote","reliable",4)
func receive_weapon_cue(epoch: int,kind: String,point: Vector2) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if epoch!=revision or not point.is_finite() or kind not in $"../Effects".WEAPON_CUES:
		return
	if host:
		if not roster.has(sender) or point.distance_to(roster[sender].pos)>650:
			return
		if kind!="ice_break":
			point = roster[sender].pos
		weapon_cue(kind,point,sender)
	elif sender!=1:
		return
	if kind=="ice_break":
		$"../Effects".fracture(point)
	else:
		$"../Effects".world_sound(kind,point,false)

@rpc("any_peer","call_remote","unreliable")
func relay_player_sound(epoch: int,kind: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not host or epoch!=revision or not roster.has(id) or roster[id].hp<=0 or kind not in $"../Effects".PLAYER_CUES:
		return
	var point: Vector2 = roster[id].pos
	$"../Effects".world_sound(kind,point,false)
	send_world_sound(kind,point,id)

func send_world_sound(kind: String,point: Vector2,sender := 1) -> void:
	for id in roster:
		if id!=1 and id!=sender and roster[id].pos.distance_to(point)<660:
			play_world_sound.rpc_id(id,revision,kind,point)

@rpc("authority","call_remote","unreliable")
func play_world_sound(epoch: int,kind: String,point: Vector2) -> void:
	if epoch==revision:
		$"../Effects".world_sound(kind,point,false)

func send_silk_flash(point: Vector2,sender := 1) -> void:
	if host:
		for id in roster:
			if id!=1 and id!=sender:
				receive_silk_flash.rpc_id(id,revision,point)
	elif ready_to_play:
		receive_silk_flash.rpc_id(1,revision,point)

@rpc("any_peer","call_remote","reliable")
func receive_silk_flash(epoch: int,point: Vector2) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if epoch!=revision or not point.is_finite():
		return
	if host:
		if not roster.has(sender) or point.distance_to(roster[sender].pos)>650:
			return
		send_silk_flash(point,sender)
	elif sender!=1:
		return
	$"../Effects".silk_flash(point)

func companion_effect(cue: String,point: Vector2,tint: Color) -> void:
	if cue.begins_with("heal_") and $"../Effects".petal_wait>0:
		return
	show_companion_effect(revision,cue,point,tint)
	if host:
		send_companion_effect(1,cue,point,tint)
	elif ready_to_play:
		relay_companion_effect.rpc_id(1,revision,cue,point,tint)

func send_companion_effect(sender: int,cue: String,point: Vector2,tint: Color) -> void:
	for id in roster:
		if id!=1 and id!=sender:
			show_companion_effect.rpc_id(id,revision,cue,point,tint)

@rpc("any_peer","call_remote","unreliable")
func relay_companion_effect(epoch: int,cue: String,point: Vector2,tint: Color) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if epoch!=revision or not roster.has(sender) or not point.is_finite() or not Vector4(tint.r,tint.g,tint.b,tint.a).is_finite() or point.distance_to(roster[sender].pos)>650:
		return
	if cue not in ["witch_beam","hound_roll","coal_bite","sun_cast","shell_hit","entangle","thump","thunder","fire","seed_pop","burr_snap","bud_charge","grass_spell","heal_balm","heal_reed","bell_ghost"]:
		return
	show_companion_effect(epoch,cue,point,tint)
	send_companion_effect(sender,cue,point,tint)

@rpc("authority","call_remote","unreliable")
func show_companion_effect(epoch: int,cue: String,point: Vector2,tint: Color) -> void:
	if epoch!=revision:
		return
	if cue in ["heal_balm","heal_reed"]:
		$"../Effects".petals(point,cue.trim_prefix("heal_"))
	else:
		$"../Effects"._plant_effect(cue,point,tint)

func hit_remote_pet(pet: Node2D,amount: float) -> void:
	for id in companions:
		var slot: int = companions[id].find(pet)
		if slot>=0 and roster.get(id,{}).get("hp",0)>0:
			wound_pet.rpc_id(id,revision,slot,pet.kind,amount)
			return

@rpc("authority","call_remote","reliable")
func wound_pet(epoch: int,slot: int,kind: String,amount: float) -> void:
	if epoch==revision and slot>=0 and slot<garden.allies.size() and garden.allies[slot].kind==kind:
		garden.hit_ally(garden.allies[slot],amount)

func remote_pets() -> Array:
	var pets := []
	for views in companions.values():
		pets.append_array(views)
	return pets

func _process(delta: float) -> void:
	if not ready_to_play:
		return
	if not pings.is_empty():
		for i in range(pings.size()-1,-1,-1):
			pings[i].left -= delta
			if pings[i].left<=0:
				pings.remove_at(i)
		$"../Overlay/Guide".queue_redraw()
	for views in companions.values():
		for pet in views:
			pet.position = pet.network_motion.advance(delta)
			pet.velocity = pet.network_motion.velocity
			pet.clock += delta
			pet.queue_redraw()
	if not host:
		for fan in c.barrage.fans:
			var info: Array = c.barrage.PATTERNS[fan.kind]
			fan.distance = minf(info[3],fan.distance+delta*info[2])
	queue_redraw()

func _draw() -> void:
	c.barrage.paint(self)
	if ready_to_play and c.survival.health<=0 and not dedicated:
		paint_ghost(hero.position+ghost_offset)
	for id in roster:
		var a: Dictionary = roster[id]
		var tint := Color(COLORS[a.color])
		var p: Vector2 = a.pos
		if id!=multiplayer.get_unique_id() and bodies.has(id):
			p = bodies[id].get_node("Avatar").global_position
			if a.hp>0:
				preload("res://scripts/implants.gd").paint_roll(self,p,a.get("effects",Vector3.ZERO).z)
			Art.label(self,p+Vector2(0,-58),a.username,tint,13)
		if a.hp<=0:
			var nearby: bool = id!=multiplayer.get_unique_id() and hero.position.distance_to(p)<74
			var width := 134 if nearby else 90
			Art.panel(self,Rect2(p+Vector2(-width*0.5,10),Vector2(width,30)),9)
			Art.label(self,p+Vector2(0,23),"Hold F • Revive" if nearby else "Downed",tint,14)
			if a.revive>0:
				draw_rect(Rect2(p+Vector2(-36,33),Vector2(72,3)),Art.INK)
				draw_rect(Rect2(p+Vector2(-36,33),Vector2(36*a.revive,3)),tint)
		elif id!=multiplayer.get_unique_id():
			for point in a.get("shots",PackedVector2Array()):
				c.draw_shot(self,point,(point-p).normalized(),a.held)
			if a.get("charge",0.0)>0:
				c.draw_charge(self,p,a.aim,a.charge)
			if a.get("flame",0.0)>0:
				c.draw_fire(self,p,a.aim,a.flame)
			draw_colored_polygon(PackedVector2Array([p+Vector2(-5,-47),p+Vector2(5,-47),p+Vector2(0,-41)]),tint)

func display() -> void:
	var center := hud.size/2
	if not ready_to_play or relay_lost or (relay and host and invite.is_empty()):
		Art.panel(hud,Rect2(center-Vector2(235,29),Vector2(470,58)))
		Art.label(hud,center,status)
	elif c.survival.health<=0:
		Art.label(hud,center+Vector2(0,64),"WASD  •  Spectate     Teammates hold F at your grave to revive you")

func publish() -> void:
	if frame%12==0:
		sync_world()
	var s = c.survival
	var foes := {}
	for foe in c.enemies:
		foes[str(foe.name)] = [foe.species,foe.position,foe.velocity,foe.windup,foe.target,foe.swing,foe.life.current,foe.flash,foe.attack_facing,foe.boss.snapshot() if foe.boss else {},foe.origin,foe.giant,foe.life.maximum,foe.grass_time,foe.charge,foe.stunned,foe.attached,foe.home,foe.trait_mask]
		if not foe.special.is_empty():
			foes[str(foe.name)].append(foe.special)
	var casts := {}
	for plant in garden.plants:
		if plant.wild and plant.kind in ["melon","balm"] and (plant.warning>0 or plant.beam>0):
			casts[plant.position] = [plant.aim,plant.warning,plant.facing_left,plant.beam]
	# Keep guardians for atlas markers and arena effects. Ordinary actors and
	# windups are local. Bullet lifetimes remain on the reliable shared stream.
	var sent := {}
	for id in roster:
		if id==1:
			continue
		var region := WorldChunks.interest(roster[id].get("view",roster[id].pos))
		if not sent.has(region):
			var nearby := {}
			for key in foes:
				var row: Array = foes[key]
				if row[0] in Atlas.BOSSES or region.has_point(WorldChunks.cell(row[1])):
					nearby[key] = row
			var warnings := {}
			for point in casts:
				if region.has_point(WorldChunks.cell(point)):
					warnings[point] = casts[point]
			var full := var_to_bytes([frame,revision,s.day,s.elapsed,nearby,warnings,s.fuel,s.night])
			sent[region] = [full.size(),full.compress(FileAccess.COMPRESSION_FASTLZ)]
		var compressed: PackedByteArray = sent[region][1]
		var count := ceili(compressed.size()/1050.0)
		for i in count:
			receive.rpc_id(id,frame,i,count,sent[region][0],compressed.slice(i*1050,(i+1)*1050))

@rpc("authority","call_remote","unreliable",2)
func receive(seq: int,index: int,count: int,length: int,part: PackedByteArray) -> void:
	if host or not ready_to_play or seq<=receiving or seq<latest_part-9 or count<1 or count>256 or length>524288 or length<1 or index<0 or index>=count:
		return
	# Keep a few in-flight frames. A newer first fragment must not
	# discard an almost complete earlier frame on a reordered link.
	latest_part = maxi(latest_part,seq)
	for old in chunks.keys():
		if old<latest_part-9:
			chunks.erase(old)
	if not chunks.has(seq):
		chunks[seq] = {}
	var pieces: Dictionary = chunks[seq]
	pieces[index] = part
	if pieces.size()!=count:
		return
	var bytes := PackedByteArray()
	for i in count:
		bytes.append_array(pieces[i])
	var decoded = bytes_to_var(bytes.decompress(length,FileAccess.COMPRESSION_FASTLZ))
	if decoded is Array and decoded.size()==8 and decoded[1]==revision:
		receiving = seq
		chunks.erase(seq)
		state(decoded)


func state(packet: Array) -> void:
	if host or not ready_to_play or packet[1]!=revision:
		return
	var casts: Dictionary = packet[5]
	for plant in garden.plants:
		if not plant.wild or plant.kind not in ["melon","balm"]:
			continue
		if not casts.has(plant.position):
			plant.warning = 0.0
			plant.beam = 0.0
			continue
		var cast: Array = casts[plant.position]
		plant.aim = cast[0]
		plant.warning = cast[1]
		plant.facing_left = cast[2]
		plant.beam = cast[3]
	c.survival.day = packet[2]
	c.survival.elapsed = packet[3]
	c.survival.fuel = packet[6]
	c.survival.night = packet[7]
	var foes: Dictionary = packet[4]
	var creatures := {}
	for actor in c.enemies.duplicate():
		var key := str(actor.name)
		if not foes.has(key) or foes[key][0]!=actor.species:
			c.enemies.erase(actor)
			c.remove_child(actor)
			actor.queue_free()
		else:
			creatures[key] = actor
	for id in foes:
		var row: Array = foes[id]
		var known := creatures.has(id)
		if not known:
			creatures[id] = c._spawn(id,row[1],row[0])
			creatures[id].physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var foe = creatures[id]
		var view = foe.get_node("View")
		view.motion.push(packet[0],row[1])
		view.pose_age = 0.0
		foe.windup = row[3]
		foe.target = row[4]
		foe.swing = row[5]
		if row[11] and not foe.giant:
			foe.enlarge()
		if known and row[6]<foe.life.current:
			var contact: Vector2 = row[1]-Vector2(0,50 if foe.boss else 16)
			c.get_node("../Effects").impacts.burst(contact,-Vector2(row[2]).normalized(),foe.life.current-row[6],foe.get_instance_id())
		foe.life.current = row[6]
		foe.flash = row[7]
		foe.attack_facing = row[8]
		foe.home = row[17]
		if row.size()>19:
			foe.special = row[19]
		foe.trait_mask = row[18] if row.size()>18 else 0
		if foe.boss:
			foe.boss.restore(row[9],foe)
			foe.alerted = foe.boss.room.state.get("awake",false)
		foe.origin = row[10]
		foe.giant = row[11]
		foe.life.maximum = row[12]
		foe.grass_time = row[13]
		foe.charge = row[14]
		foe.stunned = row[15]
		foe.attached = row[16]
		foe.queue_redraw()

@onready var waters := $"../Waters"
var previous_plants := {}
var previous_drops := {}

func recipients() -> Array:
	var names := []
	for member in roster.values():
		names.append(member.username.to_lower())
	return names

func eligible(entry: Dictionary,who: String) -> bool:
	return not entry.has("remaining") or who.to_lower() in entry.remaining

func claim(entry: Dictionary,who: String) -> bool:
	if not entry.has("remaining"):
		return true
	entry.remaining.erase(who.to_lower())
	return entry.remaining.is_empty()

# The world owns the slots. Grant one editor at a time, including nearby crafting.
var editors := {}
var editing_key := ""
var last_slots := []
var pending_menu := ""
var known_boxes := {}
var den_cache := []

func box_near(key: String,point: Vector2) -> bool:
	for plant in garden.plants:
		if plant.kind in Atlas.CONTAINERS and plant.chest_id==key:
			return point.distance_to(plant.position)<=f.storage_reach+12
	return false

func open_storage(key: String,target: String) -> bool:
	if host:
		if editors.has(key) and target=="Chest":
			f.tell("Chest in use")
			return false
		return true
	if editing_key==key:
		return true
	if pending_menu=="":
		pending_menu = target
		ask_storage.rpc_id(1,revision,key)
	return false

@rpc("any_peer","call_remote","reliable")
func ask_storage(epoch: int,key: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not host or epoch!=revision or not roster.has(id):
		return
	var busy: bool = f.opened and (f.storing or f.crafting_open) and f.reserve()==f.storage.get(key)
	if busy or editors.has(key) or id in editors.values() or roster[id].hp<=0 or not f.storage.has(key) or not box_near(key,roster[id].pos):
		grant_storage.rpc_id(id,revision,key,[])
		return
	editors[key] = id
	grant_storage.rpc_id(id,revision,key,f.storage[key].snapshot())

@rpc("authority","call_remote","reliable")
func grant_storage(epoch: int,key: String,slots: Array) -> void:
	if epoch!=revision:
		return
	var target := pending_menu
	pending_menu = ""
	if slots.is_empty():
		f.tell("Chest in use or out of reach")
		if target!="" and target!="Chest":
			f._menu(target,true)
		return
	if target=="" or c.survival.health<=0 or not f.storage.has(key) or f.reserve(true,key if target=="Chest" else "")!=f.storage[key]:
		release_box.rpc_id(1,revision,key)
		return
	editing_key = key
	last_slots = slots
	f.storage[key].restore_slots(slots)
	f._menu(target,true,key)

func flush_box(close := false) -> void:
	if host or editing_key=="":
		return
	var slots: Array = f.storage[editing_key].slots if f.storage.has(editing_key) else []
	if slots!=last_slots and not slots.is_empty():
		last_slots = slots.duplicate(true)
		save_box.rpc_id(1,revision,editing_key,last_slots,Profiles.capture(self))
	if close:
		release_box.rpc_id(1,revision,editing_key)
		editing_key = ""
		last_slots = []

@rpc("any_peer","call_remote","reliable")
func release_box(epoch: int,key: String) -> void:
	if host and epoch==revision and editors.get(key)==multiplayer.get_remote_sender_id():
		editors.erase(key)

@rpc("any_peer","call_remote","reliable")
func save_box(epoch: int,key: String,slots: Array,state: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not host or epoch!=revision or editors.get(key)!=id or not roster.has(id) or not f.storage.has(key):
		return
	if slots.size()!=f.storage[key].slots.size() or not Profiles.acceptable(state,journal.check):
		return
	for slot in slots:
		if not slot is Dictionary or not f.storage[key].accepts(slot) or (slot!={} and not Profiles.Check.item(slot)):
			return
	f.storage[key].restore_slots(slots)
	profiles.accounts[roster[id].username.to_lower()].state = state

func sync_boxes() -> void:
	var changes := {}
	for key in f.storage:
		if f.storage[key].slots!=known_boxes.get(key):
			known_boxes[key] = f.storage[key].snapshot()
			changes[key] = known_boxes[key]
	for key in known_boxes.keys():
		if not f.storage.has(key):
			changes[key] = []
			known_boxes.erase(key)
	if not changes.is_empty():
		for id in roster:
			if id!=1:
				box_changes.rpc_id(id,revision,changes)

@rpc("authority","call_remote","reliable")
func box_changes(epoch: int,changes: Dictionary) -> void:
	if epoch!=revision:
		return
	for key in changes:
		if changes[key].is_empty():
			f.take_storage(key)
		elif key!=editing_key:
			f.register_storage(key)
			f.storage[key].restore_slots(changes[key])

func migrate_boxes() -> void:
	for account in profiles.accounts.values():
		var fields: Dictionary = account.state.get("field",{})
		for key in fields.get("containers",{}):
			if not f.storage.has(key):
				continue
			for stack in fields.containers[key]:
				if not stack.is_empty() and not f.storage[key].insert(stack):
					for plant in garden.plants:
						if plant.chest_id==key:
							f.spill([stack],plant.position)
							break
		fields.erase("containers")


func sync_world() -> void:
	sync_boxes()
	var sites := {}
	# Reliable changes keep off-screen harvests and relocated colliders coherent.
	for key in f.chunks.changed:
		sites[key] = f.sites[key]
	f.chunks.changed.clear()
	var plants := {}
	var changes := {}
	for plant in garden.plants:
		var site: Variant = plant.site_key()
		plants[site] = [plant.kind,plant.wild,plant.hp,ceili(plant.fuel)]
		if not plant.wild and plant.kind in Atlas.FLORA:
			plants[site].append(ceili(plant.production_left))
			plants[site].append(plant.decay_at)
		if garden.piece(plant.kind):
			plants[site].append(plant.angle!=0)
		if plant.kind=="post":
			plants[site].append(plant.post_on)
			if plant.wire_from.is_finite():
				plants[site].append(plant.wire_from)
		if plant.kind in Atlas.CONTAINERS:
			plants[site].append(plant.chest_id)
		if plants[site]!=previous_plants.get(site):
			changes[site] = plants[site]
	for p in previous_plants:
		if not plants.has(p):
			changes[p] = []
	previous_plants = plants
	var drops := {}
	for key in f.drops:
		if not previous_drops.has(key) or previous_drops[key]!=[f.drops[key].get("remaining",[]),f.drops[key].item.count]:
			drops[key] = f.drops[key]
	for key in previous_drops:
		if not f.drops.has(key):
			drops[key] = {}
	previous_drops.clear()
	for key in f.drops:
		previous_drops[key] = [f.drops[key].get("remaining",[]).duplicate(),f.drops[key].item.count]
	# Send only changed dens between full baselines on joins and rollbacks.
	var den_delta := {}
	if den_cache.size()!=c.wild.dens.size():
		den_cache.clear()
		den_cache.resize(c.wild.dens.size())
	for i in c.wild.dens.size():
		if den_cache[i]!=c.wild.dens[i]:
			den_cache[i] = c.wild.dens[i].duplicate(true)
			den_delta[i] = den_cache[i]
	var payload := var_to_bytes([sites,changes,drops,[den_cache.size(),den_delta],waters.opened,waters.trophies,$"../Waves".snapshot(),c.trials.drops,c.trials.route,c.trials.active,c.trials.cleared,c.trials.intensity,c.wild.awakened,c.wild.looted,c.trials.progress.state,f.session.fire.position,f.session.fire.visible,c.weather.cracks,c.weather.storm_left,garden.wilting,f.crafting.gourmet.snapshot()])
	var data := payload.compress(FileAccess.COMPRESSION_FASTLZ)
	for id in roster:
		if id!=1:
			apply_changes.rpc_id(id,revision,payload.size(),data)

@rpc("authority","call_remote","reliable")
func apply_changes(epoch: int,size: int,data: PackedByteArray) -> void:
	if not ready_to_play or epoch!=revision:
		return
	var rows = bytes_to_var(data.decompress(size,FileAccess.COMPRESSION_FASTLZ))
	for key in rows[0]:
		var old: Dictionary = f.sites[key]
		f.sites[key] = rows[0][key]
		if old.pos!=f.sites[key].pos or (old.wait>0)!=(f.sites[key].wait>0) or old.get("cleared",false)!=f.sites[key].get("cleared",false):
			f.site_changed.emit(key)
	var by_point := {}
	for plant in garden.plants:
		by_point[plant.site_key()] = plant
	for site in rows[1]:
		var p: Vector2 = Vector2(site.x,site.y)
		var info: Array = rows[1][site]
		var plant = by_point.get(site)
		if plant and (info.is_empty() or plant.kind!=info[0]):
			garden.remove(plant)
			plant = null
		if not info.is_empty():
			if not plant:
				plant = garden.spawn(info[0],p,info[1],info[4] if info[0] in Atlas.CONTAINERS else "")
			if plant.kind in Atlas.FLORA and not plant.wild and info[2]>plant.hp:
				garden.healed.emit(plant)
			plant.hp = info[2]
			plant.fuel = info[3]
			if plant.kind in Atlas.CONTAINERS:
				plant.chest_id = info[4]
				f.register_storage(plant.chest_id)
			elif info.size()>4 and garden.piece(plant.kind):
				plant.configure_piece(info[4],plant.fuel>0)
				garden.changed()
			elif info.size()>4 and plant.kind=="post":
				plant.post_on = info[4]
				plant.wire_from = info[5] if info.size()>5 else Vector2.INF
				garden.queue_redraw()
			elif info.size()>4:
				plant.production_left = info[4]
				if info.size()>5:
					plant.decay_at = info[5]
				plant.queue_redraw()
	for key in rows[2]:
		if rows[2][key].is_empty():
			f.drops.erase(key)
		else:
			f.drops[key] = rows[2][key]
			f.next_drop = maxi(f.next_drop,int(key)+1)
	if not rows[0].is_empty() or not rows[2].is_empty():
		f.queue_redraw()
	c.wild.dens.resize(rows[3][0])
	for i in rows[3][1]:
		c.wild.dens[i] = rows[3][1][i]
	c.wild.queue_redraw()
	if waters.opened!=rows[4] or waters.trophies!=rows[5]:
		waters.opened.assign(rows[4])
		for i in waters.trophies.size():
			if rows[5][i] and not waters.trophies[i]:
				c.trials.celebrate(c,"Congratulations!   •   "+c.trials.SITES[i]+" defeated")
		waters.trophies.assign(rows[5])
		waters.sync()
	$"../Waves".restore(rows[6])
	c.trials.drops.assign(rows[7])
	c.trials.route.assign(rows[8])
	c.trials.active = rows[9]
	c.trials.cleared = rows[10]
	c.trials.intensity = rows[11]
	c.wild.awakened.assign(rows[12])
	c.wild.looted.assign(rows[13])
	c.trials.progress.state = rows[14]
	garden.set_fire_position(rows[15])
	f.session.fire.visible = rows[16]
	c.weather.cracks = rows[17]
	if rows.size()>18:
		c.weather.storm_left = rows[18]
	if rows.size()>19:
		if not garden.wilting.is_empty() or not rows[19].is_empty():
			garden.queue_redraw()
		garden.wilting = rows[19]
	if rows.size()>20:
		if rows[20].found:
			f.unlock_cookbook()
		var changed_menu: bool = f.crafting.gourmet.known!=rows[20].known
		f.crafting.gourmet.sync(rows[20])
		if changed_menu and $"../Overlay/Guide".page==7:
			$"../Overlay/Guide".queue_redraw()
	c.wild.queue_redraw()

func ping(point: Vector2) -> void:
	if not ready_to_play or menu.opened or c.survival.health<=0:
		return
	if host:
		share_ping(1,point)
	else:
		request("ping","",point)

func share_ping(id: int,point: Vector2) -> void:
	if not roster.has(id) or not Atlas.playable(point):
		return
	var sender: Dictionary = roster[id]
	for peer in roster:
		if peer==1:
			receive_ping(revision,point,sender.username,sender.color)
		else:
			receive_ping.rpc_id(peer,revision,point,sender.username,sender.color)

@rpc("authority","call_remote","reliable")
func receive_ping(epoch: int,point: Vector2,sender: String,slot: int) -> void:
	if epoch!=revision:
		return
	if pings.size()>=32:
		pings.pop_front()
	pings.append({"point":point,"sender":sender,"tint":Color(COLORS[slot]),"left":Atlas.PING_SECONDS})

func share_ally_hit(sender: int,point: Vector2,loss: float) -> void:
	for id in roster:
		if id==sender or roster[id].hp<=0:
			continue
		for pet in roster[id].pets:
			if pet[0]=="ghost" and point.distance_to(pet[1])<450:
				if id==1:
					ally_hit(revision,point,loss)
				else:
					ally_hit.rpc_id(id,revision,point,loss)
				break

@rpc("authority","call_remote","reliable")
func ally_hit(epoch: int,point: Vector2,loss: float) -> void:
	if epoch==revision and ready_to_play:
		garden.ally_hurt.emit(loss,point)

func request_hex() -> void:
	# Submit the current equipment before the cast on the same reliable channel.
	submit.rpc_id(1,revision,Profiles.capture(self),false)
	request("hex")

func request(action: String,key := "",point := Vector2.ZERO,amount := 0.0,stack := {}) -> void:
	command.rpc_id(1,revision,action,key,point,float(amount),stack)

func request_lure() -> void:
	var state: Dictionary = Profiles.capture(self)
	if f.bag.spend("raid_lure",1):
		request("raid_lure","",hero.position,0.0,state)

func request_wire(a: Vector2,b: Vector2) -> void:
	var state: Dictionary = Profiles.capture(self)
	if f.bag.spend("light_wire",garden.wires.cost(a,b)):
		request("wire","",b,0.0,{"from":a,"state":state})

func wire_request(id: int,b: Vector2,data: Dictionary) -> void:
	if not data.get("from") is Vector2 or not Atlas.BOUNDS.has_point(data.from) or not Atlas.BOUNDS.has_point(b) or not data.get("state") is Dictionary or not Profiles.acceptable(data.state,journal.check):
		return
	var bag := Pack.new()
	bag.restore_slots(data.state.life.items)
	var count: int = garden.wires.cost(data.from,b)
	if count<=0 or bag.total("light_wire")<count:
		return
	if roster[id].hp>0 and roster[id].pos.distance_to(b)<=230 and garden.wires.link(garden,data.from,b,bag):
		data.state.life.items = bag.snapshot()
		profiles.accounts[roster[id].username.to_lower()].state = data.state
		sync_world()
		vault_notice.rpc_id(id,"Light Wire placed")
	else:
		# Another builder may have connected or moved the endpoint first.
		vault_notice.rpc_id(id,"Connection failed • Wire returned")
		while count>0:
			var amount := mini(count,Pack.CATALOG.light_wire.stack_limit)
			grant.rpc_id(id,Pack.make("light_wire",amount))
			count -= amount

func cook_request(id: int,action: String,payment: Dictionary) -> void:
	var pot = f.crafting.gourmet
	var accepted: bool = roster[id].hp>0 and pot.quest_distance(roster[id].pos)<=f.station_reach+12
	if action=="deliver":
		accepted = accepted and pot.asked and pot.simmer<0 and Profiles.acceptable(payment,journal.check)
		if accepted:
			var bag := Pack.new()
			bag.restore_slots(payment.life.items)
			var price: Dictionary = pot.price_of_special()
			accepted = pot.can_pay(bag,price)
			if accepted:
				for ingredient in price:
					bag.spend(ingredient,price[ingredient])
				payment.life.items = bag.snapshot()
				profiles.accounts[roster[id].username.to_lower()].state = payment
	elif action=="collect":
		accepted = accepted and pot.simmer==0
	elif action!="talk":
		return
	if accepted:
		pot.respond(f,action,id)
	cook_reply.rpc_id(id,revision,action,accepted)

@rpc("authority","call_remote","reliable")
func cook_reply(epoch: int,action: String,accepted: bool) -> void:
	var pot = f.crafting.gourmet
	if epoch!=revision or pot.pending!=action:
		return
	pot.pending = ""
	if not accepted and action=="deliver":
		# A second delivery can arrive after another player starts the pot.
		var price: Dictionary = pot.price_of_special()
		for ingredient in price:
			grant(Pack.make(ingredient,price[ingredient]))
		f.tell("Order not taken • Ingredients returned")

@rpc("any_peer","call_remote","reliable")
func command(epoch: int,action: String,key: String,p: Vector2,amount: float,stack: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not host or revision!=epoch or not roster.has(id) or not p.is_finite() or not is_finite(amount):
		return
	if action=="wire":
		wire_request(id,p,stack)
		return
	if action=="cookbook":
		cook_request(id,key,stack)
		return
	if roster[id].hp<=0:
		return
	var pos: Vector2 = roster[id].pos
	match action:
		"raid_lure":
			if not Profiles.acceptable(stack,journal.check):
				return
			var bag := Pack.new()
			bag.restore_slots(stack.life.items)
			if not bag.spend("raid_lure",1):
				return
			if not $"../Waves".can_lure(pos):
				grant.rpc_id(id,Pack.make("raid_lure",1))
				return
			stack.life.items = bag.snapshot()
			profiles.accounts[roster[id].username.to_lower()].state = stack
			$"../Waves".lure(pos)
			sync_world()
		"pet_hit":
			for pet in roster[id].pets:
				if p.distance_to(pet[1])<100 and amount>0 and amount<=pet[10]:
					share_ally_hit(id,p,amount)
					break
		"hex":
			var account: Dictionary = profiles.accounts[roster[id].username.to_lower()].state
			if account.is_empty():
				return
			var weapon: Dictionary = account.life.items[account.field.selected]
			if weapon.get("implant")=="sap" and weapon.get("implant_rest",0)<=0:
				c.implants.transform_enemies(c,pos,c.implants.scale(weapon,"Potency"))
				weapon.implant_rest = c.implants.ACTIVE.sap*c.implants.scale(weapon,"Cooldown")
		"ping":
			share_ping(id,p)
		"loot":
			if f.drops.has(key) and eligible(f.drops[key],roster[id].username) and pos.distance_to(f.drops[key].pos)<=f.reach+30:
				grant.rpc_id(id,f.drops[key].item)
				if claim(f.drops[key],roster[id].username):
					f.drops.erase(key)
				f.queue_redraw()
		"drop":
			if not stack.is_empty() and journal.check.item(stack):
				# Guest pets simulate on their owner's peer and can fall away from the hero.
				var pet_drop: bool = stack.has("pet_ready_at") and stack.id.begins_with("ally_")
				f.spawn_drop(stack,p if pet_drop and pos.distance_to(p)<=600 else pos)
		"cut_grass":
			if key==roster[id].held and key in Pack.SWORDS:
				f.sweep_grass(pos,p,key,id)
		"stump":
			if f.sites.has(key) and roster[id].held=="axe" and pos.distance_to(f.sites[key].pos)<=f.reach+30:
				f.clear_stump(key)
		"gather":
			if not f.sites.has(key):
				return
			var site: Dictionary = f.sites[key]
			if site.wait>0 or pos.distance_to(site.pos)>f.reach+30:
				return
			var item = Pack.CATALOG[site.id]
			if site.id=="vine":
				grant.rpc_id(id,f.take_grass(key))
				return
			var loose: bool = site.get("loose",false)
			if not loose and item.tool!="" and item.tool!=roster[id].held:
				return
			site.hits += 1
			f.chunks.changed[key] = true
			if not loose:
				f.struck.emit(key)
			if loose or site.hits>=item.strikes:
				site.hits = 0
				site.wait = (f.loose_regrow_days if loose else item.regrow_days)*c.survival.tuning.cycle_seconds
				if loose:
					grant.rpc_id(id,Pack.make(site.id))
				else:
					f.spawn_drop(Pack.make(site.id,item.yield_count),site.pos+site.pos.direction_to(pos)*30)
				f.site_changed.emit(key)
			f.queue_redraw()
		"select_fire":
			if pos.distance_to(f.session.fire.position)<=230:
				fire_origins[id] = f.session.fire.position
		"move_fire":
			if f.session.fire.visible and fire_origins.get(id)==f.session.fire.position and pos.distance_to(p)<=230 and pos.distance_to(p)>=30 and garden.valid(p,"fire_kit"):
				fire_origins.clear()
				garden.set_fire_position(p)
				sync_world()
		"door":
			if garden.panels.has(p) and pos.distance_to(garden.panels[p].footprint())<=f.station_reach+12:
				garden.toggle_door(p,id)
		"unplug":
			if pos.distance_to(p)<=230:
				garden.wires.unplug(garden,p)
				sync_world()
		"select_building":
			selected_buildings.erase(id)
			if pos.distance_to(p)<=235:
				for plant in garden.plants:
					if plant.position==p and plant.kind==key and not plant.wild:
						selected_buildings[id] = plant
						break
		"shift_hearth":
			var selected = selected_buildings.get(id)
			selected_buildings.erase(id)
			if not stack.get("from") is Vector2 or pos.distance_to(p)>230 or not garden.valid(p,key):
				return
			for plant in garden.plants:
				if plant.position!=stack.from or plant.wild or (key!="" and key!=plant.kind):
					continue
				if pos.distance_to(stack.from)>235 and selected!=plant:
					continue
				if garden.breakable(plant) or ((plant.kind in Atlas.KITS or plant.kind=="post") and not Atlas.flooded(p)):
					if garden.piece(plant.kind):
						plant.configure_piece(amount!=0,plant.fuel>0)
					garden.wires.detach(garden,plant.position)
					plant.position = p
					garden.changed()
					sync_world()
					break
		"dismantle":
			if p==f.session.fire.position and pos.distance_to(p)<=230:
				f.session.dismantle()
				fire_origins.clear()
				sync_world()
		"fire":
			if pos.distance_to(p)>c.survival.tuning.reach+30:
				return
			if p!=f.session.fire.position or not f.session.fire.visible:
				for plant in garden.plants:
					if plant.kind=="fire_kit" and plant.position==p:
						plant.fuel = minf(c.survival.tuning.capacity,plant.fuel+c.survival.tuning.wood_seconds)
						break
			else:
				c.survival.fuel = minf(c.survival.tuning.capacity,c.survival.fuel+c.survival.tuning.wood_seconds)
		"bud":
			if pos.distance_to(p)<800:
				c.night_garden.cut(c,p)
		"hit","bell_hit":
			for actor in c.enemies:
				if str(actor.name)==key and pos.distance_to(actor.position)<1200:
					var pet: Node2D = null
					if stack.has("slot"):
						if not stack.slot is int or stack.slot<0 or stack.slot>=companions.get(id,[]).size():
							return
						pet = companions[id][stack.slot]
						if pet.kind!=stack.get("kind","") or pet.hp<=0:
							return
					var bell_hit: bool = action=="bell_hit" and pet!=null and pet.kind=="ghost" and pet.position.distance_to(actor.position)<=450
					c.player = bodies[id]
					c.strike(actor,clampf(amount,0,1000),pet==null,pet.position if pet else pos,true,bell_hit,pet)
					c.player = hero
					break
		"volcano":
			if pos.distance_to(p)<1000:
				c.hit_volcano(p,clampf(amount,0,1000),pos)
		"den":
			for i in c.wild.dens.size():
				if c.wild.dens[i].pos==p and pos.distance_to(p)<1000:
					c.wild.Den.damage(c.wild,i,clampf(amount,0,1000))
					break
		"plant","remove","repair","fuel","toggle_post":
			for plant in garden.plants:
				if plant.position==p and pos.distance_to(p)<1000 and (plant.kind==key if key!="" else plant.kind not in Atlas.FLOORS):
					if action=="plant" and plant.wild:
						garden.damage(plant,clampf(amount,0,1000),false)
					elif not plant.wild and pos.distance_to(p)<250:
						if action=="remove":
							if plant.kind in Atlas.KITS or plant.kind=="post":
								garden.dismantle(plant)
							else:
								garden.remove(plant)
						elif action=="repair":
							garden.heal_ally(plant,40)
						elif action=="toggle_post" and plant.kind=="post":
							plant.post_on = not plant.post_on
						elif action=="fuel" and plant.kind=="post" and plant.fuel<=60:
							plant.fuel += 60
					break
		"place":
			if key in garden.TYPES and pos.distance_to(p)<250:
				if not stack.is_empty() and (not journal.check.item(stack) or stack.id!=key or stack.count!=1):
					return
				if garden.valid(p,key) and (key in Atlas.FLORA or not Atlas.flooded(p)):
					var placed = garden.spawn(key,p,false)
					if garden.piece(key):
						placed.configure_piece(amount!=0)
						if key in Atlas.PANELS:
							garden.fit_panel(placed)
					if key in Atlas.FLORA:
						garden.restore_ally(placed,stack)
					else:
						garden.restore_building(placed,stack)
				else:
					placement_failed.rpc_id(id,key,p,stack)
		"camp":
			c.trials.progress.search(c,pos)
		"augment":
			var entry: Dictionary = c.trials.take_drop(pos,roster[id].username)
			if not entry.is_empty():
				receive_augment.rpc_id(id,entry.cards)
		"vault":
			var i: int = c.wild.vault_at(pos,f.reach)
			if i>=0 and c.wild.check_vault(i).is_empty():
				c.wild.looted[i] = true
				for prize in c.wild.PRIZES[i]:
					grant.rpc_id(id,Pack.make(prize,c.wild.PRIZES[i][prize]))
				c.wild.queue_redraw()
			elif i>=0:
				vault_notice.rpc_id(id,c.wild.check_vault(i))

@rpc("authority","call_remote","reliable")
func vault_notice(message: String) -> void:
	f.tell(message)

@rpc("authority","call_remote","reliable")
func receive_augment(cards: Array) -> void:
	c.trials.accept_cards(cards)
	f.processed.emit("discover")
	f.tell("Augment collected   •   Press Y")

@rpc("authority","call_remote","reliable")
func placement_failed(key: String,p: Vector2,stack: Dictionary) -> void:
	for plant in garden.plants:
		if not plant.wild and plant.position==p and plant.kind==key:
			garden.remove(plant)
			break
	grant(stack if not stack.is_empty() else Pack.make(key))
	f.tell("Area occupied • Item returned")

@rpc("authority","call_remote","reliable")
func grant(stack: Dictionary) -> void:
	if not f.collect(stack):
		request("drop","",hero.position,0.0,stack)
