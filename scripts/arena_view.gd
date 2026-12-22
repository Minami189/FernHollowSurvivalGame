extends RefCounted

const Atlas = preload("res://scripts/atlas.gd")
const Events = preload("res://scripts/arena_events.gd")
const ICE := Color("b2faff")
const DANGER := Color("ff654e")
const GOLD := Color("ffdd82")

static func crystal(v: Node2D,p: Vector2,length: float,wide: float) -> void:
	var top := p-Vector2(0,length)
	var a := top+Vector2(-wide,0)
	var b := top+Vector2(wide,-3)
	var side := p+Vector2(wide*0.6,-length*0.45)
	v.draw_colored_polygon(PackedVector2Array([a,b,side,p]),Color("315984"))
	v.draw_colored_polygon(PackedVector2Array([a+Vector2(3,1),top,p-Vector2(0,5)]),Color("e1ffff"))
	v.draw_colored_polygon(PackedVector2Array([top,b-Vector2(2,-3),side-Vector2(2,0),p-Vector2(0,5)]),Color("70c9ee"))
	v.draw_line(top,p-Vector2(0,6),ICE,2)

static func cave_floor(v: Node2D) -> void:
	var center: Vector2 = Atlas.LAIRS[1]
	for i in 72:
		var a := TAU*i/72
		if sin(a)>0.15:
			continue
		var p := center+Vector2.RIGHT.rotated(a)*(Atlas.rim("queen",a)-58)
		if Atlas.trail_distance(p)<94:
			continue
		for j in 3:
			crystal(v,p+Vector2(12*j,8*sin(i+j)),32+17*cos(i*3+j),9)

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
	v.draw_circle(p,r,Color("79296066") if left>0 else Color("edffffbb"))
	v.draw_arc(p,r,0,TAU,28,Color("612b50"),3)
	v.draw_arc(p,r,-PI/2,-PI/2+TAU*k,28,ICE,3)
	for i in 6:
		var ray := Vector2.RIGHT.rotated(i*TAU/6)
		v.draw_line(p+ray*6,p+ray*22,ICE,2)
	if left<0.52:
		var y := 190*(1-pow(1-clampf(left/0.52,0,1),2))
		crystal(v,p-Vector2(0,y),58,14)
	if left<=0:
		for i in 7:
			v.draw_rect(Rect2(p+Vector2.RIGHT.rotated(i*2.4)*(-left*97),Vector2(5,6)),Color.WHITE)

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
	if actor.species=="stag":
		for point in Atlas.VENTS:
			var remaining := 0.0
			for h in state.hazards:
				if h.kind=="vent" and h.points[0]==actor.home+point:
					remaining = h.left
			vent(v,offset+point,remaining,clock)
		if state.seeking or state.stream:
			v.draw_arc(offset+Atlas.LILY,76+4*sin(clock*6),0,TAU,64,Color("ffeb8c"),3)
	for h in state.hazards:
		if h.left>h.duration:
			continue
		if h.kind=="lava":
			lava(v,offset,h,h.left)
		elif h.kind=="ice":
			for point in h.points:
				frost(v,point-actor.position,h.left)
	if state.flight>0:
		var point: Vector2 = state.landing-actor.position
		v.draw_arc(point,39,0,TAU,32,ICE,3)
		v.draw_arc(point,39,-PI/2,-PI/2+TAU*maxf(0.001,1-state.flight/Events.AIR_TIME),32,GOLD,4)
