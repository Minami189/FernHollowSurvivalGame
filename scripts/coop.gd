extends Node2D

const Hero = preload("res://scenes/player.tscn")
const Coat = preload("res://scripts/avatar.gd")
const Art = preload("res://scripts/hud_art.gd")
const Plants = preload("res://scripts/botanical_art.gd")
const Icons = preload("res://scripts/icons.gd")
const PORT := 28741
const SAVE := "user://expedition.dat"
const COLORS := ["ffca73","83efc7","85cbff","ff96aa"]
@onready var world := get_parent()
@onready var c := $"../Combat"
@onready var playing_host := OS.get_cmdline_user_args().has("--host")
@onready var host := playing_host or OS.get_cmdline_user_args().has("--dedicated")
var peer := ENetMultiplayerPeer.new()
var roster := {}
var bodies := {}
var commands := {}
var creatures := {}
var pending := {}
var serial := 0
var timer := 0.0
var clock := 0.0
var wave := 0
var stock := {"wood":0,"pulp":0,"husk":0,"berries":0}
var supplies := []
var gardens := []
var dawn := {}
var status := "Connecting…"
var notice := 0.0
var hud := Control.new()
var keys := 0
var code := ""
var cycle := 600.0
var saved_positions := {}
var receiving := -1
var chunks := {}
var revive_targets := {}
var frame := 0

func _ready() -> void:
	for child in world.get_children():
		if child==self or child.name in ["Terrain","Waters","Campfire","Player","Combat"]:
			continue
		if child is CanvasLayer or child.name in ["Garden","Wilderness","Foraging"]:
			child.hide()
		if child is CanvasLayer or child.name in ["Session","Garden","Wilderness","Foraging","Waves","Score","Effects"]:
			child.process_mode = Node.PROCESS_MODE_DISABLED
	world.get_node("Player/Desktop").process_mode = Node.PROCESS_MODE_DISABLED
	world.get_node("Player/Avatar").hide()
	world.get_node("Player/Body").disabled = true
	c.coop = self
	c.set_physics_process(false)
	c.set_process_unhandled_input(false)
	for enemy in c.enemies:
		enemy.queue_free()
	c.enemies.clear()
	for plant in c.garden.plants:
		plant.process_mode = Node.PROCESS_MODE_DISABLED
	c.garden.plants.clear()
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.draw.connect(display)
	var args := OS.get_cmdline_user_args()
	if args.has("--code") and args.find("--code")+1<args.size():
		code = args[args.find("--code")+1]
	if code.length()<6:
		status = "A room code of at least six characters is required"
		set_physics_process(false)
		return
	var err: int
	if host:
		multiplayer.peer_connected.connect(func(id: int) -> void: pending[id] = Time.get_ticks_msec())
		multiplayer.peer_disconnected.connect(left)
		err = peer.create_server(PORT,8)
		if err!=OK:
			status = "Cannot host • Check whether UDP 28741 is in use"
			set_physics_process(false)
			return
		if FileAccess.file_exists(SAVE):
			var file := FileAccess.open(SAVE,FileAccess.READ)
			if file:
				var record = file.get_var(false)
				if record is Dictionary and record.has_all(["clock","fuel","stock","gardens","supplies"]):
					dawn = record
					reset_day()
		if dawn.is_empty():
			checkpoint()
	else:
		multiplayer.connected_to_server.connect(func() -> void: enter.rpc_id(1,code))
		multiplayer.connection_failed.connect(func() -> void: status = "Connection failed • Check server address and UDP port")
		multiplayer.server_disconnected.connect(func() -> void:
			roster.clear()
			status = "Disconnected • Check room code and server capacity")
		var i := args.find("--join")+1
		err = peer.create_client(args[i] if i<args.size() else "127.0.0.1",PORT)
	if err!=OK:
		status = "Network error "+error_string(err)
		push_error(status)
		set_physics_process(false)
		return
	multiplayer.multiplayer_peer = peer
	if host:
		print("Expedition ready on UDP ",PORT)
		if playing_host:
			add_survivor(1)

func checkpoint() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 323+int(clock/cycle)
	supplies.clear()
	for i in 36:
		var p: Vector2 = c.garden.find_space(c.field.session.fire.position,365,rng)
		if p.is_finite():
			supplies.append([p,["wood","wood","berries","pulp"][i%4]])
	dawn = {"clock":clock,"stock":stock,"supplies":supplies,"gardens":gardens,"fuel":c.survival.fuel}.duplicate(true)
	var file := FileAccess.open(SAVE+".tmp",FileAccess.WRITE)
	if file:
		file.store_var(dawn)
		file.close()
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE+".tmp"),ProjectSettings.globalize_path(SAVE))!=OK:
			push_error("Cannot save co-op dawn")

func reset_day() -> void:
	var record := dawn.duplicate(true)
	clock = record.clock
	c.survival.fuel = record.fuel
	stock = record.stock
	gardens = record.gardens
	supplies = record.supplies
	wave = 0
	for foe in c.enemies:
		foe.queue_free()
	c.enemies.clear()
	saved_positions.clear()
	for id in roster:
		var a: Dictionary = roster[id]
		a.hp = 100.0
		a.revive = 0.0
		a.pos = Vector2(800,480)+Vector2.DOWN*a.color*22
		bodies[id].position = a.pos
		bodies[id].dash_left = 0
		bodies[id].cooldown_left = 0
		commands.erase(id)
	notice = 4.0
	print("Team returned to dawn")

@rpc("any_peer","call_remote","reliable")
func enter(pin: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not host or not pending.has(id):
		return
	pending.erase(id)
	if pin!=code or roster.size()>=4:
		peer.disconnect_peer(id)
		return
	add_survivor(id)

func add_survivor(id: int) -> void:
	var slot := 0
	while roster.values().any(func(a): return a.color==slot):
		slot += 1
	var p: Vector2 = Vector2(800,480)+Vector2.DOWN*slot*22
	var a: Dictionary = saved_positions.get(slot,{"pos":p,"hp":100.0,"color":slot,"rest":0.0,"revive":0.0,"aim":Vector2.RIGHT,"flash":0.0})
	roster[id] = a
	var body := Hero.instantiate()
	body.position = a.pos
	body.get_node("Desktop").process_mode = Node.PROCESS_MODE_DISABLED
	body.get_node("Camera").enabled = false
	body.hide()
	world.add_child.call_deferred(body,true)
	bodies[id] = body
	print("Expedition joined ",id)

func left(id: int) -> void:
	pending.erase(id)
	if not roster.has(id):
		return
	saved_positions[roster[id].color] = roster[id]
	roster.erase(id)
	commands.erase(id)
	bodies[id].queue_free()
	bodies.erase(id)

@rpc("any_peer","call_remote","unreliable_ordered",1)
func controls(move: Vector2,aim: Vector2,flags: int) -> void:
	record_input(multiplayer.get_remote_sender_id(),move,aim,flags)

func record_input(id: int,move: Vector2,aim: Vector2,flags: int) -> void:
	if not host or not roster.has(id) or not move.is_finite() or not aim.is_finite():
		return
	var old: int = commands[id][2] if commands.has(id) else 0
	commands[id] = [move.limit_length(),aim.normalized(),flags|old,Time.get_ticks_msec()]

func damage(body: Node,amount: float) -> void:
	var id = bodies.find_key(body)
	if id==null:
		return
	var a: Dictionary = roster[id]
	if a.flash<=0 and a.hp>0 and body.dash_left<=0:
		a.hp = maxf(0,a.hp-amount)
		a.flash = 0.45
		a.revive = 0.0

func strike(foe: Node,amount: float) -> void:
	if foe not in c.enemies:
		return
	c.strike(foe,amount)
	if foe not in c.enemies:
		stock.husk += 1
		c.field.drops.clear()

func run_player(id: int,delta: float) -> void:
	var a: Dictionary = roster[id]
	var body = bodies[id]
	a.flash = maxf(0,a.flash-delta)
	a.rest = maxf(0,a.rest-delta)
	if a.hp<=0 or not commands.has(id):
		return
	var cmd: Array = commands[id]
	if Time.get_ticks_msec()-cmd[3]>350:
		return
	var flags: int = cmd[2]
	cmd[2] = 0
	a.aim = cmd[1]
	body.advance(delta,cmd[0],a.aim,flags&2!=0)
	body.position = body.position.clamp(Vector2(70,65),Vector2(1510,900))
	a.pos = body.position
	if flags&4:
		for friend in roster.values():
			if friend.hp<=0 and friend.pos.distance_to(a.pos)<74:
				revive_targets[friend.color] = true
				friend.revive += delta
				if friend.revive>=2:
					friend.hp = 50
					friend.revive = 0.0
					friend.flash = 2.0
					print("Revived")
				return
		for drop in supplies:
			if drop[0].distance_to(a.pos)<65:
				stock[drop[1]] += 1
				supplies.erase(drop)
				return
		if c.field.session.fire.position.distance_to(a.pos)<95 and stock.wood>0 and c.survival.fuel<900:
			stock.wood -= 1
			c.survival.fuel += 120
	if flags&8 and stock.berries>0 and a.hp<100:
		stock.berries -= 1
		a.hp = minf(100,a.hp+25)
	if flags&16 and stock.pulp>=2 and stock.husk>=1 and gardens.size()<8:
		var spot: Vector2 = (a.pos+a.aim*50).snapped(Vector2.ONE*40)
		if c.garden.valid(spot) and not gardens.any(func(g): return g[0].distance_to(spot)<42):
			stock.pulp -= 2
			stock.husk -= 1
			gardens.append([spot,0.0,Vector2.ZERO])
	if flags&1 and a.rest<=0:
		a.rest = 0.65
		for foe in c.enemies.duplicate():
			if a.pos.distance_to(foe.position)<102 and a.aim.dot(a.pos.direction_to(foe.position))>0.2 and c.clear_path(a.pos,foe.position):
				strike(foe,16)

func tick(delta: float) -> void:
	for id in pending.keys():
		if Time.get_ticks_msec()-pending[id]>8000:
			peer.disconnect_peer(id)
			pending.erase(id)
	if roster.is_empty():
		return
	clock += delta
	notice = maxf(0,notice-delta)
	var day := floori(clock/cycle)+1
	var elapsed := fmod(clock,cycle)
	var night: float = c.survival.tuning.night_seconds(day)
	c.survival.fuel = maxf(0,c.survival.fuel-delta)
	c.survival.night = elapsed>=cycle-night
	if day>floori(dawn.clock/cycle)+1:
		wave = 0
		checkpoint()
	revive_targets.clear()
	for id in roster:
		run_player(id,delta)
		if c.survival.night and (c.survival.fuel<=0 or bodies[id].position.distance_to(c.field.session.fire.position)>240):
			damage(bodies[id],1.0)
	for a in roster.values():
		if not revive_targets.has(a.color):
			a.revive = 0.0
	var alive := roster.keys().filter(func(id): return roster[id].hp>0)
	if alive.is_empty():
		reset_day()
		return
	var rules = world.get_node("Waves").rules
	var starts := [18.0,cycle-night+10,cycle-night*0.5]
	if wave<starts.size() and elapsed>=starts[wave]:
		var count: int = (2 if wave==0 else rules.strength(day,wave-1))+alive.size()-1
		for i in count:
			var spot: Vector2 = c.garden.find_space(Vector2(800,460)+Vector2.RIGHT.rotated(TAU*i/count+day)*390,100,c.field.scatter.rng)
			if not spot.is_finite():
				continue
			serial += 1
			var foe = c._spawn("Raid"+str(serial),spot,["briar","skipper","mottle"][(serial+day)%3])
			foe.origin = "wave"
			foe.alerted = true
		wave += 1
	var original = c.player
	for foe in c.enemies.duplicate():
		var best := INF
		for id in alive:
			var dist: float = foe.position.distance_to(bodies[id].position)
			if dist<best:
				best = dist
				c.player = bodies[id]
		foe.advance(delta,c)
	c.player = original
	for plant in gardens:
		plant[1] -= delta
		if plant[1]<=0:
			for foe in c.enemies:
				if plant[0].distance_to(foe.position)<195 and c.clear_path(plant[0],foe.position):
					plant[1] = 1.5
					plant[2] = foe.position
					strike(foe,10)
					break
	frame += 1
	if frame%3==0:
		var foes := {}
		for foe in c.enemies:
			foes[str(foe.name)] = [foe.species,foe.position,foe.velocity,foe.windup,foe.target,foe.swing,foe.life.current,foe.flash,foe.attack_facing]
		var full := var_to_bytes([roster,stock,supplies,gardens,foes,clock,c.survival.fuel,c.survival.night,notice,wave])
		var compressed := full.compress(FileAccess.COMPRESSION_FASTLZ)
		var count := ceili(compressed.size()/1050.0)
		for i in count:
			var part := compressed.slice(i*1050,(i+1)*1050)
			for id in roster:
				if id!=1:
					receive.rpc_id(id,frame,i,count,full.size(),part)

@rpc("authority","call_remote","unreliable",2)
func receive(seq: int,index: int,count: int,length: int,part: PackedByteArray) -> void:
	if host or seq<receiving or count<1 or count>64 or length>65536 or length<1 or index<0 or index>=count:
		return
	if seq>receiving:
		chunks.clear()
		receiving = seq
	chunks[index] = part
	if chunks.size()!=count:
		return
	var bytes := PackedByteArray()
	for i in count:
		bytes.append_array(chunks[i])
	var decoded = bytes_to_var(bytes.decompress(length,FileAccess.COMPRESSION_FASTLZ))
	if decoded is Array and decoded.size()==10:
		state(decoded)

func state(packet: Array) -> void:
	if host:
		return
	if roster.is_empty():
		print("Expedition connected")
	roster = packet[0]
	stock = packet[1]
	supplies = packet[2]
	gardens = packet[3]
	var foes: Dictionary = packet[4]
	clock = packet[5]
	c.survival.fuel = packet[6]
	c.survival.night = packet[7]
	notice = packet[8]
	wave = packet[9]
	for id in creatures.keys():
		if not foes.has(id):
			c.enemies.erase(creatures[id])
			creatures[id].queue_free()
			creatures.erase(id)
	for id in foes:
		var f: Array = foes[id]
		if not creatures.has(id):
			creatures[id] = c._spawn(id,f[1],f[0])
		var foe = creatures[id]
		foe.position = f[1]
		foe.velocity = f[2]
		foe.windup = f[3]
		foe.target = f[4]
		foe.swing = f[5]
		foe.life.current = f[6]
		foe.flash = f[7]
		foe.attack_facing = f[8]
	var me: int = multiplayer.get_unique_id()
	if roster.has(me):
		c.player.position = roster[me].pos
	queue_redraw()
	hud.queue_redraw()

func _physics_process(delta: float) -> void:
	if host:
		if playing_host:
			read_controls(delta)
		tick(delta)
		if playing_host:
			c.player.position = roster[1].pos
			queue_redraw()
			hud.queue_redraw()
		return
	read_controls(delta)

func read_controls(delta: float) -> void:
	hud.queue_redraw()
	if peer.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED:
		return
	var move := Input.get_vector("move_left","move_right","move_up","move_down")
	var aim: Vector2 = c.player.position.direction_to(get_global_mouse_position())
	if Input.is_action_just_pressed("dash"):
		keys |= 2
	if Input.is_key_pressed(KEY_X):
		keys |= 8
	if Input.is_key_pressed(KEY_C):
		keys |= 16
	timer += delta
	if timer>=0.032:
		timer = 0
		var flags := keys|int(Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))|(4 if Input.is_key_pressed(KEY_F) else 0)
		if playing_host:
			record_input(1,move,aim,flags)
		else:
			controls.rpc_id(1,move,aim,flags)
		keys = 0

func _draw() -> void:
	for drop in supplies:
		draw_set_transform(drop[0],0,Vector2.ONE*1.4)
		Icons.paint(self,drop[1])
	draw_set_transform(Vector2.ZERO)
	for plant in gardens:
		Plants.draw(self,"melon",plant[0])
		if plant[1]>1.29:
			draw_line(plant[0],plant[2],Color("bcfa7c"),3)
	for id in roster:
		var a: Dictionary = roster[id]
		var tint := Color(COLORS[a.color])
		var p: Vector2 = a.pos
		var down: bool = a.hp<=0
		if id==multiplayer.get_unique_id():
			draw_arc(p,17,0,TAU,20,tint,1.5)
		draw_set_transform(p,PI/2 if down else 0.0,Vector2(2,2))
		for y in Coat.COAT.size():
			for x in Coat.COAT[y].length():
				var key: String = Coat.COAT[y][x]
				if key!=".":
					var col: Color = tint if key in ["r","p"] else Coat.PALETTE[key]
					draw_rect(Rect2(x-6,y-15,1,1),Color.WHITE if a.flash>0 else col)
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(p+Vector2(-20,-41),Vector2(40,5)),Art.INK)
		draw_rect(Rect2(p+Vector2(-20,-41),Vector2(40*(a.revive/2 if down else a.hp/100),5)),tint)
		if down:
			draw_string(ThemeDB.fallback_font,p+Vector2(-35,-47),"F  Revive",HORIZONTAL_ALIGNMENT_CENTER,70,14,tint)
		elif a.rest>0.4:
			draw_arc(p,86,a.aim.angle()-1.3,a.aim.angle()+1.3,22,tint,3)

func display() -> void:
	var center := hud.size/2
	if roster.is_empty():
		Art.panel(hud,Rect2(center-Vector2(235,29),Vector2(470,58)))
		Art.label(hud,center,status)
		return
	if c.survival.night:
		hud.draw_rect(Rect2(Vector2.ZERO,hud.size),Color("12112f55"))
	Art.panel(hud,Rect2(center.x-355,10,710,38))
	Art.label(hud,Vector2(center.x,29),"%s %d    •    Fire %ds    •    Wood %d    Berries %d    Pulp %d    Husks %d    •    %d online"%["Night" if c.survival.night else "Day",floori(clock/cycle)+1,ceili(c.survival.fuel),stock.wood,stock.berries,stock.pulp,stock.husk,roster.size()],Art.CREAM,15)
	Art.panel(hud,Rect2(center.x-411,hud.size.y-49,822,37))
	Art.label(hud,Vector2(center.x,hud.size.y-30),"Click  Slash     Space  Dash     F  Gather / fuel / revive     X  Eat     C  Grow sentry (2 pulp + 1 husk)",Art.CREAM,15)
	if c.survival.night:
		var home: Vector2 = c.field.session.fire.get_global_transform_with_canvas().origin
		if c.survival.fuel>0:
			hud.draw_arc(home,240,0,TAU,64,Color("ffcf79aa"),2)
		if center.distance_to(home)>240 or c.survival.fuel<=0:
			Art.label(hud,Vector2(center.x,72),"Darkness hurts   •   Return to the fire and hold F",Color("ffcd87"),16)
	if notice>0:
		Art.label(hud,center,"Team down   •   Back at dawn",Art.CREAM,22)
