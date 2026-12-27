extends RefCounted

const Atlas = preload("res://scripts/atlas.gd")
const Events = preload("res://scripts/arena_events.gd")
const ICE := Color("b2faff")
const DANGER := Color("ff654e")
const GOLD := Color("ffdd82")

const Art = preload("res://scripts/botanical_art.gd")

static var seal: Texture2D

static func gate(v: Node2D,center: Vector2,progress: float) -> void:
	if not seal:
		var image := Image.create(270,36,false,Image.FORMAT_RGBA8)
		for x in 270:
			var top := roundi(7+3*sin(x*0.15)+2*cos(x*0.44)+sin(x*2.3))
			var bottom := roundi(30+2*cos(x*0.18)+2*sin(x*0.7))
			for y in range(top,bottom+1):
				var d := y-top
				var grain := sin((x+y*0.17)*0.64)+cos(x*0.28)+sin(x*0.08)
				var color := Color("294370")
				if d==0 or bottom==y:
					color = Color("1e3459")
				elif d<4:
					color = Color("edffff")
				elif d<7:
					color = Color("98daed")
				elif d<11+grain*2:
					color = Color("689fc4")
				elif d<16+grain*2:
					color = Color("486f9e")
				image.set_pixel(x,y,color)
		seal = ImageTexture.create_from_image(image)
	var width := 270*progress
	for side in [-1,1]:
		var left := 0.0 if side<0 else 540-width
		var dest := Rect2(center+Vector2(left-270,-42),Vector2(width,72))
		v.draw_texture_rect_region(seal,dest,Rect2(left/2,0,width/2,36))

static func vent(v: Node2D,p: Vector2,t: float,clock: float) -> void:
	v.draw_set_transform(p,0,Vector2(1,0.56))
	for i in 4:
		v.draw_circle(Vector2.ZERO,35-i*6,[Color("274634"),Color("83a659"),Color("325d4e"),Color("183a41")][i])
	for i in 2:
		var age := fposmod(clock*0.86+0.5*i,1)
		v.draw_arc(Vector2.ZERO,21+age*(51 if t>0 else 25),0,TAU,32,Color("c6ff96",1-age),2)
	v.draw_set_transform(Vector2.ZERO)
	if t<=0:
		return
	v.draw_arc(p,43,-PI/2,-PI/2+TAU*clampf(1-t/3,0.001,1),40,GOLD,4)
	for i in 15:
		var age := fposmod(clock*1.4+i*0.37,1)
		var pos := p+Vector2(sin(i*4.1+clock)*23,-age*(92-20*t))
		var r := 2+(i%5)*1.5
		v.draw_circle(pos,r,Color("94efa790"))
		v.draw_arc(pos,r,0,TAU,14,Color("d7ffc6"),1.5)
		v.draw_rect(Rect2(pos-Vector2(2,2),Vector2(3,2)),Color.WHITE)

static func frost(v: Node2D,p: Vector2,left: float) -> void:
	var k := clampf(1-left/1.05,0.001,1)
	var r := Events.SPIKE_RADIUS
	if left>0:
		v.draw_circle(p,r,Color("401f49a6"))
		v.draw_arc(p,r,0,TAU,32,Color("341c42"),5)
		v.draw_arc(p,r,-PI/2,-PI/2+TAU*k,32,GOLD,3)
		Art.draw(v,"flake",p+Vector2(0,11))
	else:
		v.draw_circle(p,r,Color("b5ffff",0.65*maxf(0,1+left/0.38)))
	if left<0.52:
		var y := roundf(190*(1-pow(1-clampf(left/0.52,0,1),2)))
		Art.draw(v,"icicle",(p-Vector2(0,y)).round(),Vector2(2,2),Color(1,1,1,smoothstep(-0.34,-0.1,left)))
	if left<=0:
		var age := -left/0.38
		for i in 12:
			var shard := Vector2.RIGHT.rotated(i*2.4)*age*(32+i%4*6)
			shard.y -= 24*sin(PI*age)
			v.draw_rect(Rect2((p+shard).round(),Vector2(4,6)),Color(ICE,1-age))

static func lava(v: Node2D,p: Vector2,h: Dictionary,left: float) -> void:
	var inner := maxf(2,h.radius-58)
	var outer: float = h.radius+58
	var start: float = h.angle+Events.GAP
	var end: float = h.angle+TAU-Events.GAP
	var heat := clampf(1-left/h.duration,0,1)
	var last := Vector2.RIGHT.rotated(start)
	for j in range(1,73):
		var ray := Vector2.RIGHT.rotated(lerpf(start,end,j/72.0))
		var shape := PackedVector2Array([p+inner*last,p+outer*last,p+outer*ray,p+inner*ray])
		v.draw_colored_polygon(shape,Color("ff6926aa") if left<=0 else Color(0.45,0.06,0.13,0.18+heat*0.42))
		if j%2==0:
			var pos: Vector2 = p+ray*(h.radius+sin(j*3.2)*28)
			v.draw_polyline(PackedVector2Array([pos-ray*16,pos+ray.orthogonal()*9,pos+ray*19]),GOLD if heat>0.75 else DANGER,3)
			if left<=0:
				var flame := Vector2(5*sin(j),-64*sin(-left*PI/0.38))
				v.draw_colored_polygon(PackedVector2Array([pos+Vector2(-9,2),pos+flame,pos+Vector2(9,3)]),Color("ff9244"))
				v.draw_line(pos,pos+flame*0.7,GOLD,4)
		last = ray
	for r in [inner,outer]:
		v.draw_arc(p,r,start,end,72,GOLD if heat>0.7 else DANGER,3)
	for a in [start,end]:
		var ray := Vector2.RIGHT.rotated(a)
		v.draw_line(p+ray*inner,p+ray*outer,Color("a4ffcf"),4)

static func paint(v: Node2D,actor: CharacterBody2D,clock: float) -> void:
	var state: Dictionary = actor.boss.room.state
	var offset: Vector2 = actor.home-actor.position
	for ghost in state.get("ancestors",[]):
		if ghost.hp<=0:
			continue
		for mark in ghost.get("fire",PackedVector3Array()):
			var at := Vector2(mark.x,mark.y)-actor.position
			var fade := clampf((mark.z-state.trail_clock)*1.5,0.1,1)
			var phase: float = clock*10+mark.x*0.17
			v.draw_circle(at,Events.FIRE_RADIUS,Color(0.6,0.13,0.05,0.65*fade))
			v.draw_circle(at,14,Color(1,0.32,0.04,0.65*fade))
			for side in [-1,1]:
				var tip := at+Vector2(side*6,5)
				var h := roundf(14+6*sin(phase+side*2))
				v.draw_rect(Rect2(tip-Vector2(5,h),Vector2(10,h)),Color(1,0.42,0.08,fade))
				v.draw_rect(Rect2(tip-Vector2(3,h*0.55),Vector2(6,h*0.55)),Color(1,0.89,0.34,fade))
	for i in state.get("ancestors",[]).size():
		var ghost: Dictionary = state.ancestors[i]
		if ghost.hp>0:
			ancestor(v,actor,ghost,i,clock,state.summoning if i>=state.ancestors.size()-2 else 0.0)
	if actor.species=="stag":
		for h in state.hazards:
			if h.kind=="vent":
				vent(v,h.points[0]-actor.position,h.left,clock)
		if state.seeking or state.stream:
			v.draw_arc(offset+Atlas.LILY,76+4*sin(clock*6),0,TAU,64,Color("ffeb8c"),3)
	for h in state.hazards:
		if h.left>h.duration:
			continue
		if h.kind=="lava":
			lava(v,offset,h,h.left)
		elif h.kind in ["fall","quake"]:
			var p: Vector2 = h.points[0]-actor.position
			var progress := clampf(1-h.left/h.duration,0,1)
			var r: float = h.radius
			v.draw_circle(p,r,Color("ff602366") if h.left>0 else Color("ffb943aa"))
			v.draw_arc(p,r,0,TAU,32,DANGER,3)
			v.draw_arc(p,r,-PI/2,-PI/2+TAU*progress,32,GOLD,3)
			if h.kind=="fall":
				flame(v,p-Vector2(0,160*(1-progress*progress)),clock)
			else:
				for i in 7:
					var ray := Vector2.RIGHT.rotated(i*TAU/7)
					var crack := PackedVector2Array([p,p+ray*r*0.42+ray.orthogonal()*10,p+ray*r*progress])
					v.draw_polyline(crack,Color("45202b"),6)
					v.draw_polyline(crack,GOLD,2)
					if h.left<=0:
						flame(v,p+ray*r*0.68,clock+i)
		elif h.kind=="swipe":
			var center: Vector2 = h.points[0]-actor.position-Vector2.RIGHT.rotated(h.angle)*Events.SWIPE_RADIUS
			var start: float = h.angle-Events.SWIPE_HALF
			var end: float = h.angle+Events.SWIPE_HALF
			var fill := Color("ec41495c") if h.left>0 else Color(0.5,0.92,1,0.78*(1+h.left/0.38))
			v.draw_arc(center,Events.SWIPE_RADIUS,start,end,30,fill,Events.SWIPE_WIDTH*2)
			for side in [-1,1]:
				v.draw_arc(center,Events.SWIPE_RADIUS+side*Events.SWIPE_WIDTH,start,end,30,GOLD if h.left>0 else ICE,2)
			v.draw_arc(center,Events.SWIPE_RADIUS,start,lerpf(start,end,clampf(1-h.left/h.duration,0,1)),30,ICE,2 if h.left>0 else 5)
		elif h.kind=="ice":
			for point in h.points:
				frost(v,point-actor.position,h.left)
			if h.has("maw") and h.left>0:
				var landing: Vector2 = h.maw-actor.position
				v.draw_arc(landing,Events.SPIKE_RADIUS+5,0,TAU,32,ICE,3)
				var drop := clampf(h.left/0.65,0,1)
				Art.draw(v,"frost_maw",(landing-Vector2(0,188*drop*drop)).round(),Vector2.ONE*2.0,Color(1,1,1,1-drop))
	if state.flight>0:
		var point: Vector2 = state.landing-actor.position
		v.draw_arc(point,39,0,TAU,32,ICE,3)
		v.draw_arc(point,39,-PI/2,-PI/2+TAU*maxf(0.001,1-state.flight/Events.AIR_TIME),32,GOLD,4)

static func flame(v: Node2D,p: Vector2,clock: float) -> void:
	for i in 6:
		var width := 10-i
		var q := (p+Vector2(0.9*i*sin(clock*17+i*0.6),-i*5)).round()
		v.draw_rect(Rect2(q-Vector2(width,4),Vector2(width*2,9)),Color("bf3526"))
		v.draw_rect(Rect2(q-Vector2(width-2,3),Vector2(width*2-4,7)),Color("ff7624"))
		if i<3:
			v.draw_rect(Rect2(q-Vector2(5-i,2),Vector2(10-2*i,7)),GOLD)

static func ancestor(v: Node2D,actor: CharacterBody2D,g: Dictionary,index: int,clock: float,casting: float) -> void:
	var base: Vector2 = g.base-actor.position
	var p: Vector2 = g.pos-actor.position
	var tint: Color = [Color("ffc049"),Color("ff6043"),Color("ff95bd"),Color("fff5aa")][index]
	Art.draw(v,"volcano",base+Vector2(0,16),Vector2.ONE*3)
	for j in 7:
		var u := fposmod(clock*0.85+j*0.37,1)
		var spark := base+Vector2(sin(j*23+u)*16,-41-25*u)
		v.draw_rect(Rect2(spark.round(),Vector2(3,4)),Color(tint,1-u))
	v.draw_rect(Rect2(base-Vector2(34,-18),Vector2(68,9)),Color("351f31"))
	v.draw_rect(Rect2(base-Vector2(32,-20),Vector2(64*g.hp/Events.VOLCANO_HP,5)),tint)
	if p!=base:
		v.draw_dashed_line(base,p,Color(tint,0.4),2,8)
	if casting>0 or g.wait>0:
		v.draw_dashed_line(p,p+g.dir*300,tint,3,10)
	if casting>0:
		return
	v.draw_circle(p,38,Color(tint,0.24))
	v.draw_set_transform(p,0,Vector2(-1 if g.dir.x>0 else 1,1))
	Art.draw(v,"maw",Vector2(0,8),Vector2.ONE*2,Color(2,0.74,0.38,0.68))
	for i in 3:
		flame(v,Vector2(i*14-10,-57),clock+i)
	v.draw_set_transform(Vector2.ZERO)
