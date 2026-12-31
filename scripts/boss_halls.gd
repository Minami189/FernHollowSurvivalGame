extends Node2D

const Atlas = preload("res://scripts/atlas.gd")
const View = preload("res://scripts/arena_view.gd")
const INTRO := 1.6
const COUNT := 88
const GATE := Vector2(0,Atlas.ICE_GATE)
var petals := PackedVector2Array()
var outline := PackedVector2Array()
var flowers: StaticBody2D
var door: StaticBody2D
var caldera: StaticBody2D
var fissure := PackedVector2Array()
var heat := 0.0
var growth := 0.0
var ice := 0.0
var sealing := false
var focus: CharacterBody2D
var underground := false

func wall(points: PackedVector2Array,enabled := true) -> StaticBody2D:
	var segments := PackedVector2Array()
	for i in range(1,points.size()):
		segments.append(points[i-1])
		segments.append(points[i])
	var shape := ConcavePolygonShape2D.new()
	shape.segments = segments
	var collider := CollisionShape2D.new()
	collider.shape = shape
	var body := StaticBody2D.new()
	body.collision_layer = 1 if enabled else 0
	body.add_child(collider)
	add_child(body)
	return body

func _ready() -> void:
	z_index = -1
	for i in COUNT+1:
		var a := TAU*i/COUNT
		petals.append(Atlas.LAIRS[0]+Vector2.RIGHT.rotated(a)*Atlas.rim("stag",a))
	flowers = wall(petals,false)
	for i in 161:
		var a := TAU*i/160
		fissure.append(Atlas.LAIRS[2]+Vector2.RIGHT.rotated(a)*Atlas.rim("maw",a))
	caldera = wall(fissure,false)
	for i in 97:
		var a := PI/2+0.21+(TAU-0.42)*i/96
		outline.append(Atlas.CAVE+Vector2.RIGHT.rotated(a)*Atlas.rim("queen",a))
	var side := outline[-1].x-Atlas.CAVE.x
	outline.append(Atlas.CAVE+Vector2(side,1160))
	outline.append(Atlas.CAVE+Vector2(-side,1160))
	outline.append(outline[0])
	wall(outline)
	door = wall(PackedVector2Array([Atlas.CAVE+GATE-Vector2(270,0),Atlas.CAVE+GATE+Vector2(270,0)]),false)

func wake(actor: CharacterBody2D,c: Node2D) -> void:
	var state: Dictionary = actor.boss.room.state
	if state.get("awake",false) or actor.life.current<=0:
		return
	state.awake = true
	state.intro = INTRO
	actor.alerted = true
	c.get_node("../Effects").world_sound("growl",actor.position)

func sleep_again(actor: CharacterBody2D,c: Node2D) -> void:
	var b = actor.boss
	b.room.clear(actor,c)
	actor.boss = preload("res://scripts/guardian.gd").new()
	actor.boss.enraged = b.enraged
	actor.position = Atlas.resting_point(actor.name,actor.home)
	actor.velocity = Vector2.ZERO
	actor.collision_layer = 4
	actor.route.clear()
	actor.alerted = false
	actor.rest = 0
	actor.swing = 0
	actor.flash = 0

# A dawn checkpoint may itself have been captured mid-fight.
func rollback(c: Node2D) -> void:
	for id in Atlas.BOSSES:
		var actor = c.get_node_or_null(id)
		if actor and actor.boss.room.state.get("awake",false):
			if Atlas.inside(actor,c.player.position):
				c.player.position = Atlas.RETURN_LADDER if id=="queen" else actor.home+Vector2.DOWN*310
				c.player.reset_physics_interpolation()
				c.player.get_node("Camera").reset_smoothing()
			sleep_again(actor,c)
	sync(c)

func fighting(actor: CharacterBody2D,c: Node2D,delta: float) -> bool:
	var b = actor.boss
	var state: Dictionary = b.room.state
	var inside: Array = b.Events.players(c,actor) if c.coop!=null or c.survival.health>0 else []
	if inside.is_empty():
		if state.get("awake",false) or not b.move.is_empty():
			sleep_again(actor,c)
		actor.boss.recover(actor,delta)
		actor.alerted = false
		return false
	if not state.get("awake",false):
		var reach: int = {"stag":165,"queen":178,"maw":275}[actor.species]
		if not inside.any(func(body: Node2D) -> bool: return body.position.distance_to(actor.position)<=reach):
			actor.alerted = false
			return false
		wake(actor,c)
	if state.get("intro",0.0)>0:
		state.intro = maxf(0,state.intro-delta)
		actor.flash = maxf(0,actor.flash-delta)
		if state.intro==0:
			c.get_node("../Effects").world_sound({"queen":"ice_hit","maw":"stone","stag":"boil"}[actor.species],actor.home)
		return false
	return true

func sync(c: Node2D) -> void:
	var p: Vector2 = c.player.position
	var was_below := underground
	underground = Atlas.in_cave(p)
	# The cave floor must render below the pickup layer, even on a late join.
	z_index = -2 if underground else -1
	if underground!=was_below:
		var camera: Camera2D = c.player.get_node("Camera")
		camera.limit_top = -13000 if underground else -8000
		camera.reset_smoothing()
		camera.force_update_scroll()
	var bloom := 0.0
	var seal := 0.0
	var fire := 0.0
	focus = null
	sealing = false
	for id in Atlas.BOSSES:
		var actor = c.get_node_or_null(id)
		if not actor or actor.is_queued_for_deletion() or actor.life.current<=0:
			continue
		var state: Dictionary = actor.boss.room.state
		if not state.get("awake",false):
			continue
		var amount := 1.0-float(state.get("intro",0.0))/INTRO
		if Atlas.inside(actor,p):
			focus = actor
		if id=="maw":
			fire = maxf(0.01,amount)
		if id=="stag":
			bloom = maxf(0.01,amount)
		if id=="queen":
			seal = maxf(0.01,amount)
			sealing = underground and amount<1.0
	flowers.collision_layer = 1 if bloom>0 else 0
	door.collision_layer = 1 if seal>0 else 0
	caldera.collision_layer = 1 if fire>0 else 0
	if heat!=fire or growth!=bloom or ice!=seal or was_below!=underground:
		heat = fire
		growth = bloom
		ice = seal
		queue_redraw()

func prompt(p: Vector2) -> String:
	if p.distance_to(Atlas.RETURN_LADDER)<84:
		return "F   Climb to the surface"
	if p.distance_to(Atlas.LAIRS[1])<84:
		return "Sealed by ice" if ice>0 else "F   Descend into the ice cave"
	return ""

func travel(c: Node2D) -> bool:
	var hero: CharacterBody2D = c.player
	if prompt(hero.position)=="":
		return false
	if sealing or hero.stun_time>0 or (ice>0 and not Atlas.in_cave(hero.position)):
		return true
	hero.position = Atlas.LAIRS[1]+Vector2.UP*36 if Atlas.in_cave(hero.position) else Atlas.RETURN_LADDER-Vector2.DOWN*48
	hero.reset_physics_interpolation()
	hero.dash_left = 0
	hero.recoil = Vector2.ZERO
	c.field.cancel_use()
	for pet in c.garden.allies:
		if c.garden.order!=1:
			pet.position = hero.position
			pet.reset_physics_interpolation()
			pet.focus = ""
			pet.route.clear()
			pet.repath = 0
	sync(c)
	return true

func ladder(p: Vector2,down: bool) -> void:
	draw_set_transform(p)
	var depth := Color("192649")
	for step in (16 if down else 7):
		var y := 12+step*12 if down else -54+step*12
		var fade := smoothstep(43,187,y) if down else 0.0
		var edge := Color("412738").lerp(depth,fade)
		var wood := Color("bd7243").lerp(depth,fade)
		var light := Color("ffcb7a").lerp(depth,fade)
		for side in [-1,1]:
			var x: int = 18*side
			draw_rect(Rect2(x+2,y+4,10,12),Color("0b1435",0.4*(1-fade)))
			draw_rect(Rect2(x-4,y,8,12),edge)
			draw_rect(Rect2(x-2,y,4,12),wood)
			draw_rect(Rect2(x-2,y,2,10),light)
			if step==0:
				draw_rect(Rect2(x-6,y-12,12,14),edge)
				draw_rect(Rect2(x-4,y-10,8,10),wood)
				draw_rect(Rect2(x-4,y-12,8,4),Color("e4faff"))
		draw_rect(Rect2(-22,y+2,44,8),edge)
		draw_rect(Rect2(-20,y+4,40,4),wood)
		draw_rect(Rect2(-20,y+4,40,2),light)
		for side in [-1,1]:
			draw_rect(Rect2(18*side-2,y+4,2,2),edge)
	if down:
		draw_rect(Rect2(66,-40,10,48),Color("442937"))
		draw_rect(Rect2(68,-40,4,46),Color("b47349"))
		draw_rect(Rect2(24,-56,92,30),Color("512936"))
		draw_rect(Rect2(26,-54,88,26),Color("983e34"))
		draw_rect(Rect2(28,-56,60,4),Color("e5ffff"))
		draw_rect(Rect2(86,-54,6,6),Color("c4e9fc"))
		for x in [30,110]:
			draw_rect(Rect2(x,-42,4,4),Color("f6b472"))
		draw_string(ThemeDB.fallback_font,Vector2(25,-35),"DANGER",HORIZONTAL_ALIGNMENT_CENTER,92,15,Color("ffdf92"))
	draw_set_transform(Vector2.ZERO)

# Staggered rafts of pads grow over the continuous collision contour.
var pad_textures := {}

func pad(point: Vector2,s: float,index: int) -> void:
	var radius := maxi(2,roundi(11*s))
	var key := Vector2i(radius,index%5)
	if not pad_textures.has(key):
		pad_textures[key] = lily_texture(radius,index%5)
	var texture: Texture2D = pad_textures[key]
	var origin := (point/2).round()*2-texture.get_size()
	draw_texture_rect(texture,Rect2(origin,texture.get_size()*2),false)

# Match the shore art's two-unit pixels, scalloped rim and radial veins.
func lily_texture(radius: int,variant: int) -> Texture2D:
	var height := maxi(2,roundi(radius*0.71))
	var image := Image.create(2*radius+3,2*height+5,false,Image.FORMAT_RGBA8)
	var notch := variant*2.4+0.51
	for y in range(-height,height+1):
		for x in range(-radius,radius+1):
			var p := Vector2(x,y*float(radius)/height)
			var a := p.angle()
			var d := p.length()
			var edge := radius+0.45*cos(9*a+variant)-d
			if edge<0 or (d>1 and absf(angle_difference(a,notch))<0.16):
				continue
			var color := Color("83a647")
			if radius>=8:
				if edge<1:
					color = Color("293f37")
				elif edge<2:
					color = Color("c7df6f")
				elif absf(sin(5*(a-notch)))*d<0.52:
					color = Color("b5d966")
				elif edge<radius*0.27+sin(a*10):
					color = Color("619446")
			elif y==-roundi(height*0.5) and abs(x)<radius*0.6:
				color = Color("dae388")
			image.set_pixel(x+radius+1,y+height+3,Color("254a42"))
			image.set_pixel(x+radius+1,y+height+1,color)
	return ImageTexture.create_from_image(image)

func draw_swamp_pads() -> void:
	for i in COUNT:
		var offset: Vector2 = petals[i]-Atlas.LAIRS[0]
		var normal := offset.normalized()
		var tangent := normal.orthogonal()
		var drift := sin(i*1.36)*12+sin(i*0.39)*9
		var point := petals[i]+normal*drift+tangent*5*sin(i*7.9)
		var spring := smoothstep(0.12+0.11*cos(i*3.7),0.81+0.18*sin(i*2.7),growth)
		var size := 0.45+0.14*cos(i*5.3)
		if sin(i*0.76)+cos(i*2.51)<=-0.45:
			size *= 0.55
		if i%5 in [1,2]:
			var side := point-normal*(29+12*sin(i*5.1))+tangent*13
			pad(side,lerpf(0.53,1.02,spring),i+3)
		# Smaller pads fill the gaps as the ring closes.
		var between := petals[i].lerp(petals[i+1],0.5)-normal*drift*0.24
		pad(between,lerpf(0.18+0.08*cos(i*9.1),1.13,spring),i+1)
		pad(point,lerpf(size,1.37+0.24*sin(i*3.8),spring),i)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if underground:
		draw_rect(Rect2(Atlas.CAVE-Vector2(3000,2500),Vector2(6000,4700)),Color("0d162e"))
		draw_texture_rect(preload("res://assets/rime_floor.png"),Rect2(Atlas.CAVE-Vector2(640,640),Vector2(1280,1820)),false)
		draw_polyline(outline,Color("20385a"),22)
		draw_polyline(outline,Color("83bada"),4)
		if ice>0:
			View.gate(self,Atlas.CAVE+GATE,ice)
		ladder(Atlas.RETURN_LADDER,false)
		return
	ladder(Atlas.LAIRS[1],true)
	draw_swamp_pads()
	if heat>0:
		draw_fissure()

func draw_fissure() -> void:
	# Sample the interior of the existing Cinder Vale pit at (7480,2690).
	var tile := preload("res://assets/land_2_3.png")
	var span := smoothstep(0,1,heat)
	for band in 4:
		var line := PackedVector2Array()
		for i in fissure.size():
			var ray: Vector2 = Atlas.LAIRS[2].direction_to(fissure[i])
			var width := (11+4*cos(i*2.8)+4*sin(i*0.63))*span
			line.append((fissure[i]+ray*(band*4-width)).round())
		draw_polyline(line,[Color("37212a"),Color("bd6233"),Color("622b30"),Color("291827")][band],6)
	for i in fissure.size()-1:
		var at := fissure[i]
		var ray: Vector2 = Atlas.LAIRS[2].direction_to(at)
		var depth := 8+span*(18+6*sin(i*2.3))
		draw_set_transform(at+ray*(depth*0.5+5),ray.angle())
		draw_texture_rect_region(tile,Rect2(-depth/2,-16,depth,32),Rect2(270+i%9*8,1734+i%7*3,16,16))
		if i%3==0:
			draw_rect(Rect2(-depth/2,-8,4,10),Color("ed5927"))
			draw_rect(Rect2(-depth/2,-6,2,4),Color("ffc05a"))
	draw_set_transform(Vector2.ZERO)
