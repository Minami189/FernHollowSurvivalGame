extends RefCounted

const Guardian = preload("res://scripts/guardian.gd")
const Art = preload("res://scripts/botanical_art.gd")
const Atlas = preload("res://scripts/atlas.gd")
const WARN := Color("f5423455")
const EDGE := Color("ffe1a1")
const SNOW := Color("d5faff")
const FIRE := Color("ff7c35")

static func projectiles(v: Node2D,actor: CharacterBody2D) -> void:
	for wave in actor.boss.volleys:
		var origin: Vector2 = wave.origin-actor.position
		var info: Dictionary = Guardian.SHOTS[wave.kind]
		var speed: float = info.speed if wave.kind=="snow" else info.speed*Guardian.attack_rate(actor.species)
		var distance := minf(760.0 if wave.get("long",false) else info.reach,wave.distance+v.pose_age*speed)
		for ray in wave.rays:
			var p: Vector2 = (origin+ray*distance).round()
			match wave.kind:
				"bubble","gurgle":
					var angle: float = ray.angle()
					v.draw_arc(origin,maxf(1,distance-9),angle-0.16,angle+0.16,8,Color("b1ffdf99"),2)
					v.draw_circle(p,9,Color("144954"))
					v.draw_circle(p,8,Color("77e8e8"))
					v.draw_circle(p,6,Color("339daa"))
					v.draw_rect(Rect2(p-Vector2(5,5),Vector2(5,3)),Color.WHITE)
					v.draw_rect(Rect2(p+Vector2(2,2),Vector2(2,2)),SNOW)
				"snow":
					v.draw_line(p-ray*22,p,Color("61bbe7ad"),5)
					v.draw_line(p-ray*13,p,Color.WHITE,3)
					v.draw_circle(p,11,Color("365892"))
					v.draw_circle(p,9,Color("77d9fe"))
					v.draw_circle(p-Vector2(1,1),7,Color.WHITE)
					v.draw_rect(Rect2(p-ray*17+ray.orthogonal()*5,Vector2(3,3)),SNOW)
				"fireball":
					v.draw_rect(Rect2(p-ray*15,Vector2(3,3)),Color("ffd087"))
					v.draw_rect(Rect2(p-ray*9-Vector2(2,2),Vector2(5,5)),Color("e18a37"))
					v.draw_circle(p,10,Color("b23924"))
					v.draw_circle(p,7,Color("ff912d"))
					v.draw_rect(Rect2(p-Vector2(3,4),Vector2(5,4)),Color("fff4a1"))

static func label_shift(actor: CharacterBody2D) -> float:
	if actor.species=="stag":
		return 14.0 if Atlas.wading(actor.position) else 25.0
	return 50.0

static var hit_masks := {}

static func highlight(v: Node2D,id: String,body: Rect2,source: Rect2,opacity: float) -> void:
	if opacity<=0:
		return
	if not hit_masks.has(id):
		var pixels := Art.sprite(id).get_image()
		for y in pixels.get_height():
			for x in pixels.get_width():
				pixels.set_pixel(x,y,Color(Color.WHITE,pixels.get_pixel(x,y).a))
		hit_masks[id] = ImageTexture.create_from_image(pixels)
	v.draw_texture_rect_region(hit_masks[id],body,source,Color(Color.WHITE,opacity))

static func wading_puppy(v: Node2D,scale_y: float,clock: float,opacity: float) -> void:
	var texture := Art.sprite("stag")
	var size := texture.get_size()
	var width := size.x*2
	var above := size.y-7
	var surface := roundf(2*sin(clock*3))
	var body := Rect2(-width/2,surface-roundf(above*scale_y),width,roundf(above*scale_y))
	var source := Rect2(0,0,size.x,above)
	v.draw_texture_rect_region(texture,body,source)
	highlight(v,"stag",body,source,opacity)
	# Refract the submerged rows and fade them into the pool.
	for i in 7:
		var shift := roundf(2*sin(clock*4+i*1.8))
		var strip := Rect2(-width/2+shift,surface+i*1.5,width,1.5)
		v.draw_texture_rect_region(texture,strip,Rect2(0,above+i,size.x,1),Color(0.38,0.81,0.79,0.54-i*0.07))
	for i in 7:
		var x := -width/2+12*i+roundf(2*sin(clock*2+i))
		var y := surface+roundf(sin(clock*3+i*2))
		v.draw_rect(Rect2(x,y,10,1.5),Color("c4e6a5"))
		v.draw_rect(Rect2(x+4,y+4+i%2,6,1),Color("87c9a1"))
	for side in [-1,1]:
		var drift := fposmod(clock*7,12)
		v.draw_rect(Rect2(side*(width/2+drift)-4,2,9,1.5),Color(0.77,0.9,0.68,1-drift/12))

static func red_eye(v: Node2D,point: Vector2) -> void:
	v.draw_circle(point,7,Color("ff162946"))
	v.draw_rect(Rect2(point-Vector2(4,3),Vector2(8,6)),Color("69102c"))
	v.draw_rect(Rect2(point-Vector2(3,2),Vector2(6,4)),Color("ff1026"))
	v.draw_rect(Rect2(point-Vector2(1,1),Vector2(2,2)),Color("ffdaa2"))

static func aura(v: Node2D,id: String,clock: float,burst: float) -> void:
	for i in (33 if burst>0 else 13):
		var age := fposmod(clock*0.83+i*0.38197,1.0)
		var p := Vector2(61*sin(i*27.4)+8*sin(clock*3+i),-age*103)
		if i>=13:
			age = 1.0-burst
			p = Vector2(0,-34)+Vector2.RIGHT.rotated(i*2.4)*(28+age*(68+i%5*10))
		p = p.round()
		var alpha := 0.94*sin(PI*age)
		match id:
			"stag":
				v.draw_arc(p,3+i%4,0,TAU,10,Color(0.5,1,0.65,alpha),2)
				v.draw_rect(Rect2(p-Vector2(2,2),Vector2(2,2)),Color(1,1,0.82,alpha))
			"queen":
				for d in [Vector2.RIGHT,Vector2.DOWN]:
					v.draw_line(p-d*4,p+d*4,Color(0.55,0.94,1,alpha),2)
				v.draw_rect(Rect2(p-Vector2(1,1),Vector2(3,3)),Color(1,1,1,alpha))
			"maw":
				v.draw_rect(Rect2(p,Vector2(4,8)),Color(1,0.22,0.04,alpha))
				v.draw_rect(Rect2(p,Vector2(3,4)),Color(1,0.9,0.2,alpha))

static func paint(v: Node2D,actor: CharacterBody2D,clock: float) -> void:
	preload("res://scripts/arena_view.gd").paint(v,actor,clock)
	if actor.species=="stag" and actor.boss.double_ready and actor.stunned<=0:
		var glow := 0.6+0.35*sin(clock*15)
		for ring in 2:
			v.draw_arc(Vector2(0,-30),66+ring*7,0,TAU,48,Color("ffdc64",glow),3)
			var x := -14+ring*17
			v.draw_polyline(PackedVector2Array([Vector2(x,-109),Vector2(x+7,-117),Vector2(x+14,-109)]),Color("ffdb6a"),4)
	for cast in actor.boss.extras:
		paint_cast(v,actor,cast,clock)
	paint_cast(v,actor,actor.boss,clock)

# Keep the orbit above the actual pose, including a leap or a submerged body.
static func stun_stars(v: Node2D,center: Vector2,clock: float,left: float) -> void:
	var fade := smoothstep(0,0.12,left)
	var ink := Color("542b32",fade)
	var gold := Color("ffbf3d",fade)
	var shine := Color("fff6ad",fade)
	var orbit := Vector2(33,8)
	for i in 3:
		var angle := clock*6.2+i*TAU/3
		for j in range(1,6):
			var trail := (center+Vector2.RIGHT.rotated(angle-j*0.21)*orbit).round()
			v.draw_rect(Rect2(trail-Vector2.ONE,Vector2(3,2)),Color(gold,fade*(1-j*0.14)))
		var p := (center+Vector2.RIGHT.rotated(angle)*orbit).round()
		var scale := 2 if sin(angle)>-0.55 else 1
		for border in [true,false]:
			for y in 7:
				var width: int = [1,1,3,7,3,1,1][y]
				var row := Rect2(p+Vector2(-width*scale/2.0,(y-3.5)*scale),Vector2(width*scale,scale))
				v.draw_rect(row.grow(1) if border else row,ink if border else gold)
		v.draw_rect(Rect2(p-Vector2.ONE*scale,Vector2.ONE*2*scale),shine)

static func paint_cast(v: Node2D,actor: CharacterBody2D,b: Guardian,clock: float) -> void:
	var move := b.move
	var t := b.elapsed
	if v.pose_age>0 and move!="" and actor.stunned<=0:
		t += v.pose_age*b.cast_rate(actor.species)
		if b.elapsed<0:
			t = minf(t,-0.0001)
	var active := t>=0 and move!=""
	var target := b.aim-actor.position
	var radius := 760.0 if b.room.state.stream else b.radius()
	var frost: bool = actor.species=="queen"
	var tone := SNOW if frost else FIRE if actor.species=="maw" else Color("bdffbf")
	var fill := Color(tone,0.31) if active else WARN
	var edge := tone if active else Color("ff9961") if b.secondary else EDGE
	if not active and b.aim_locked(actor.species) and (not b.secondary or b.move in Guardian.TRACKED_MOVES):
		edge = Color("ffe28c")
	var progress := 0.0 if move=="" else clampf(1+t/b.windup(),0,1)
	var spin := b.direction.angle()
	if active and move=="gurgle":
		# The individual bubbles carry damage after the cone warning ends.
		pass
	elif move=="snow_fan":
		if not active:
			for i in Guardian.SHOTS.snow.count:
				var ray := Vector2.RIGHT.rotated(b.snow_angle(i))
				var end := ray*minf(Guardian.SHOTS.snow.reach,Atlas.ice_ray(actor,ray))
				v.draw_dashed_line(Vector2.ZERO,end,Color(SNOW,0.7),2,8)
				v.draw_line(Vector2.ZERO,end*progress,edge,3)
	elif move=="ravage":
		if not active:
			for i in 3:
				var age := fposmod(progress*3+i/3.0,1)
				v.draw_arc(Vector2(0,-40),42+age*85,0,TAU,48,Color(SNOW,1-age),3)
	elif move=="claw":
		var center := target-b.direction*Guardian.ARC_RADIUS
		var start := spin-Guardian.ARC_HALF
		var stop := spin+Guardian.ARC_HALF
		v.draw_arc(center,Guardian.ARC_RADIUS,start,stop,36,fill,Guardian.ARC_WIDTH*2)
		for r in [Guardian.ARC_RADIUS-Guardian.ARC_WIDTH,Guardian.ARC_RADIUS+Guardian.ARC_WIDTH]:
			v.draw_arc(center,r,start,stop,36,edge,2)
		for a in [start,stop]:
			var d := Vector2.RIGHT.rotated(a)
			v.draw_line(center+d*(Guardian.ARC_RADIUS-Guardian.ARC_WIDTH),center+d*(Guardian.ARC_RADIUS+Guardian.ARC_WIDTH),edge,2)
		for i in 3:
			v.draw_arc(center,Guardian.ARC_RADIUS+14*(i-1),start,lerpf(start,stop,progress),28,SNOW,5 if active else 1)
	elif move in ["screech","gurgle"]:
		var half := b.half_angle()
		var fan := PackedVector2Array([Vector2.ZERO])
		for i in 41:
			var ray := Vector2.RIGHT.rotated(spin-half+2*half*i/40.0)
			var length := Atlas.ice_ray(actor,ray) if move=="screech" else radius
			fan.append(ray*maxf(1,length))
		fan.append(Vector2.ZERO)
		v.draw_colored_polygon(fan,fill)
		v.draw_polyline(fan,edge,2)
		for i in 3:
			var wave := fposmod(t*2+i/3.0,1) if active else progress
			if move=="screech":
				var front := fan.slice(1,fan.size()-1)
				for j in front.size():
					front[j] *= maxf(0.001,wave)
				v.draw_polyline(front,Color(tone,0.8),3)
			else:
				v.draw_arc(Vector2.ZERO,maxf(1,radius*wave),spin-half,spin+half,28,Color(tone,0.8),3)
			if not active:
				break
	elif move=="bite":
		var length := 196
		var width := 32
		v.draw_set_transform(Vector2.ZERO,spin)
		v.draw_rect(Rect2(0,-width,length,2*width),fill)
		v.draw_rect(Rect2(0,-width,length,2*width),edge,false,2)
		v.draw_line(Vector2.ZERO,Vector2(length*progress,0),edge,2)
		v.draw_set_transform(Vector2.ZERO)
	elif move=="tusk":
		v.draw_set_transform(Vector2.ZERO,spin)
		for box in [Guardian.TUSK_BAR,Guardian.TUSK_STEM]:
			v.draw_rect(box,fill)
			v.draw_rect(box,edge,false,2)
		for side in [-1,1]:
			var tip := Vector2(Guardian.TUSK_STEM.end.x*progress,side*36)
			v.draw_polyline(PackedVector2Array([Vector2(37,side*152*progress),Vector2(37,side*23),tip]),Color("fff1bd") if active else FIRE,8 if active else 3)
		v.draw_set_transform(Vector2.ZERO)
	elif move=="charge":
		if not active:
			var length := target.length()
			v.draw_set_transform(Vector2.ZERO,spin)
			v.draw_rect(Rect2(0,-radius,length,2*radius),fill)
			for side in [-1,1]:
				v.draw_line(Vector2(0,side*radius),Vector2(length,side*radius),edge,2)
			for j in floori(length/56):
				var p := Vector2(56*j+55*progress,0)
				v.draw_polyline(PackedVector2Array([p+Vector2(-13,-12),p,p+Vector2(-13,12)]),edge,4)
			v.draw_set_transform(Vector2.ZERO)
	elif move=="inferno_call":
		if not active:
			v.draw_dashed_line(Vector2.ZERO,target,edge,3,8)
			v.draw_arc(target,radius,0,TAU,32,edge,3)
		else:
			for flame in b.room.state.get("flames",{}).values():
				target = flame.pos-actor.position
				for i in flame.path.size():
					v.draw_circle(flame.path[i]-actor.position,21-i*2,Color("ff562042"))
				v.draw_circle(target,radius,Color("ff61239c"))
				v.draw_arc(target,radius,0,TAU,32,EDGE,2)
				for i in 5:
					preload("res://scripts/arena_view.gd").flame(v,target+Vector2.RIGHT.rotated(i*2.4)*i*6,clock+i)
	elif move in ["caldera_stomp","eruption"]:
		if not active:
			v.draw_arc(Vector2.ZERO,66,-PI/2,-PI/2+TAU*progress,42,EDGE,4)
			for j in 10:
				var ray := Vector2.RIGHT.rotated(j*TAU/10)
				v.draw_line(ray*67,ray*(74+progress*32),FIRE,4)
	elif move!="":
		var p := Vector2.ZERO if move in ["tail","furball"] else target
		v.draw_circle(p,radius,fill)
		v.draw_arc(p,radius,0,TAU,48,edge,2)
		v.draw_arc(p,radius,-PI/2,TAU*progress-PI/2,48,FIRE,4)
		if active:
			v.draw_arc(p,radius*minf(1,t*4),0,TAU,40,edge,5)
			if move=="tail":
				var swipe := spin+TAU*t/0.32
				for j in 5:
					v.draw_arc(p,radius-13-j*6,swipe-1.6,swipe,20,SNOW,5)
			if move=="smack":
				var paw := target.lerp(Vector2.ZERO,pow(t/0.28,3))
				v.draw_line(Vector2.ZERO,paw,Color("293938"),24)
				v.draw_line(Vector2.ZERO,paw,Color("748456"),18)
				for j in [-1,0,1]:
					v.draw_circle(paw+Vector2(j*10,4),7,Color("3e5546"))
					v.draw_circle(paw+Vector2(j*10,9),3,EDGE)
			for i in 17:
				var spark := p+Vector2.RIGHT.rotated(i*2.4)*radius*minf(1,t*4)
				spark.y -= sin(t*6)*float(7+i%5*5)
				v.draw_rect(Rect2(spark,Vector2(6,6)),tone)
	if b.secondary:
		if active and move=="bite":
			mouth(v,move,spin,t,b)
		return
	projectiles(v,actor)
	var sleeping: bool = actor.species in ["stag","queen"] and move=="" and not b.room.state.get("awake",false)
	var opening: bool = actor.species in ["stag","queen"] and b.room.state.get("intro",0.0)>0
	if b.enraged and not sleeping and not opening:
		aura(v,actor.species,clock,b.burst)
	var wet: bool = actor.species=="stag" and Atlas.wading(actor.position)
	v.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*Guardian.BODY_SCALE)
	var shadow := 43.0 if b.rolling() else 32.0
	if not Atlas.wading(actor.position):
		v.draw_circle(Vector2.ZERO,shadow,Color("20203938"))
	var opacity := 0.32*smoothstep(0.33,0.5,actor.flash)
	var stun_center := Vector2(0,-radius-17)
	var sway := 0.055*sin(clock*13)*smoothstep(0,0.16,actor.stunned)
	if move=="furball" and active:
		v.draw_set_transform(Vector2.ZERO,sway,Vector2.ONE*radius/42.0)
		v.draw_circle(Vector2.ZERO,36,Color("373853"))
		v.draw_circle(Vector2.ZERO,33,Color("afc7e0").lerp(Color.WHITE,opacity))
		for i in 7:
			var angle := t*8.0/Guardian.ICE_TEMPO+i*TAU/7
			var tip := Vector2.RIGHT.rotated(angle)*27
			v.draw_circle(tip,9,Color("f6faff"))
			v.draw_arc(tip*0.48,16,angle,angle+2.1,10,Color("64708f"),4)
	else:
		var pose := b.body_pose(actor,clock,t)
		var lunge := Vector2(pose.x,pose.y)
		var scale_y := pose.z
		var rising := b.wake_progress()
		var sprite: String = "maw_call" if move=="inferno_call" and active else actor.species
		if sleeping or opening:
			if rising<0.22:
				sprite = actor.species+"_asleep"
			elif rising<0.34:
				sprite = actor.species+"_blink"
		elif actor.species=="maw" and move=="" and rising<1:
			if rising>0:
				aura(v,actor.species,clock,1.0-rising)
			for k in 3:
				var f := fposmod(clock*0.48+k/3.0,1)
				v.draw_set_transform(Vector2.ZERO,0,Vector2(1,0.46))
				v.draw_arc(Vector2.ZERO,48+f*(42+100*rising),0,TAU,40,Color(tone,1-f),3)
		if actor.stunned>0:
			var height := (Art.sprite(sprite).get_height()-(7 if wet else 0))*scale_y
			var top_edge := (0.0 if wet else 7.0)-height
			stun_center = -lunge+Vector2(0,top_edge*Guardian.BODY_SCALE-17).rotated(sway)
		v.draw_set_transform(-lunge,sway,Vector2(-b.facing,1)*Guardian.BODY_SCALE)
		if wet:
			wading_puppy(v,scale_y,clock,opacity)
		else:
			Art.draw(v,sprite,Vector2(0,7),Vector2(2,scale_y))
			if opacity>0:
				var extent := Art.sprite(sprite).get_size()
				var scaled := (extent*Vector2(2,scale_y)).round()
				highlight(v,sprite,Rect2(Vector2(-scaled.x/2,7-scaled.y).round(),scaled),Rect2(Vector2.ZERO,extent),opacity)
		if b.enraged and not sleeping and not opening:
			var size := Art.sprite(actor.species).get_size()
			var foot := roundf(2*sin(clock*3)) if wet else 7.0
			var top := foot-roundf((size.y-(7 if wet else 0))*scale_y)
			match actor.species:
				"stag": red_eye(v,Vector2(24-size.x,top+16*scale_y))
				"queen": red_eye(v,Vector2(29-size.x,top+8.5*scale_y))
				"maw":
					red_eye(v,Vector2(39-size.x,top+17.5*scale_y))
	v.draw_set_transform(Vector2.ZERO)
	if active and move=="inferno_call":
		var trunk := Vector2(67*b.facing,-72)
		for flame in b.room.state.get("flames",{}).values():
			target = flame.pos-actor.position
			for j in 12:
				var u := fposmod(t*2+j/12.0,1)
				var ember := trunk.lerp(target,u)+b.direction.orthogonal()*sin(j*32+t*13)*9
				v.draw_rect(Rect2(ember.round(),Vector2(5,5)),FIRE if j%2 else EDGE)
	if active and move in ["gurgle","bite"]:
		mouth(v,move,spin,t,b)
	if actor.stunned>0:
		v.draw_set_transform(Vector2.ZERO)
		stun_stars(v,stun_center,clock,actor.stunned)
	if not b.room.state.get("awake",false) and move=="":
		if actor.species!="maw":
			for i in 3:
				var age := fposmod(clock*0.45+i/3.0,1.0)
				v.draw_string(ThemeDB.fallback_font,Vector2(29+age*28,(-86 if sleeping else -49)-age*48),"Z",HORIZONTAL_ALIGNMENT_LEFT,-1,12+int(age*10),Color("feffff",1-age))
		return

static func mouth(v: Node2D,move: String,spin: float,t: float,b: Guardian) -> void:
	v.draw_set_transform(Vector2.ZERO,spin)
	if move=="gurgle":
		for i in 7:
			var distance := 37+fposmod(t*115+i*7.1,20)
			var angle := b.half_angle()*0.91*sin(i*i*0.719+i*1.37+t*0.8)
			var p := Vector2.RIGHT.rotated(angle)*distance
			var size := 2+i%3
			v.draw_circle(p,size,Color("55bfbac0"))
			v.draw_arc(p,size,0,TAU,12,Color("c3ffeb"),2)
			v.draw_rect(Rect2(p-Vector2(4,4),Vector2(3,3)),Color.WHITE)
	else:
		for side in [-1,1]:
			for i in 10:
				var root := Vector2(38+i*15,side*30)
				v.draw_colored_polygon(PackedVector2Array([root,root+Vector2(14,0),root+Vector2(7,-side*27)]),EDGE)
	v.draw_set_transform(Vector2.ZERO)
