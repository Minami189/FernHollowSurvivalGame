extends StaticBody2D

const Atlas = preload("res://scripts/atlas.gd")
static var HP := {"wall_kit":80.0,"stone_wall":150.0,"door_kit":60.0,"wood_floor":40.0,"stone_floor":80.0,"kitchen_kit":100.0,"fire_kit":100.0,"bench_kit":100.0,"lab_kit":100.0,"plant_box":100.0,"chest_kit":100.0,"post":60.0}
var traits: Dictionary = {}

static func _static_init() -> void:
	for id in Atlas.FLORA:
		HP[id] = float(Atlas.TRAITS.get(id,{}).get("hp",40))

var kind: String
var wild := false
var maximum: float
var hp: float
var fuel := 0.0
var chest_id := ""
var post_on := true
const PRODUCTION_INTERVAL := 120.0
var combat_left := 0.0
var production_left := PRODUCTION_INTERVAL
var decay_at := 0.0
var cooldown := 0.0
var warning := 0.0
var motion := 0.0
var phase := 0.0
var aim := Vector2.ZERO
var facing_left := false
var beam := 0.0
var flash := 0.0
const Art = preload("res://scripts/botanical_art.gd")
var heat := {"left":0.0,"pulse":0.0,"rest":0.0,"radius":0.0,"heading":0.0}
var angle := 0.0
var boosted := false
var powered := false

func setup(id: String, hostile: bool) -> void:
	kind = id
	if kind=="fire_kit":
		fuel = 120.0
	traits = Atlas.TRAITS.get(id,{})
	wild = hostile
	hp = HP[id]
	maximum = hp
	var collider := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(36,36) if id=="pumpkin" else Vector2(28,28)
	collider.shape = box
	add_child(collider)
	if id in Atlas.FLOORS or id in Atlas.PANELS:
		configure_piece(false)

var panel_shift := Vector2.ZERO

# Floors have their own network layer so opening or removing a building
# never overwrites the floor underneath it.
func site_key() -> Variant:
	if kind in Atlas.FLOORS:
		return Vector3(position.x,position.y,1)
	return position

func footprint() -> Vector2:
	return position+panel_shift

func align_edge(offset: Vector2) -> void:
	if offset==panel_shift:
		return
	for shape in get_children():
		shape.position += offset-panel_shift
	panel_shift = offset
	queue_redraw()

var branches := 0
var bend := 0 # -1 runs north from the corner post, +1 runs south.

func size_panel(vertical: bool) -> void:
	var body := get_child(0) as CollisionShape2D
	body.position = panel_shift+Vector2(0,bend*6 if vertical else 0)
	body.shape.size = Vector2(16,28 if bend else 40) if vertical else Vector2(40,16)

func configure_piece(vertical: bool,opened := false) -> void:
	angle = PI/2 if vertical and kind in Atlas.PANELS else 0.0
	fuel = 1.0 if opened and kind=="door_kit" else 0.0
	if kind in Atlas.FLOORS:
		z_index = -1
		collision_layer = 0
	elif kind in Atlas.PANELS:
		size_panel(vertical)
		collision_layer = 0 if fuel>0 else 1
	queue_redraw()

# Vertical posts carry short horizontal rails at corners and T junctions.
# Each rail ends at the cell boundary, including when the next cell is a door.
func snap_panel(mask: int,ghost := false) -> void:
	var vertical := (mask & 12)!=0 if mask!=0 else angle!=0
	var sides := (mask & 3) if vertical else 0
	if vertical!=(angle!=0):
		configure_piece(vertical,fuel>0)
	if ghost:
		collision_layer = 0
	var turn := 0
	if sides:
		turn = -1 if (mask & 12)==4 else 1 if (mask & 12)==8 else 0
	if sides==branches and turn==bend:
		return
	branches = sides
	bend = turn
	size_panel(vertical)
	if not ghost:
		if get_child_count()==1:
			var arm := CollisionShape2D.new()
			arm.shape = RectangleShape2D.new()
			add_child(arm)
		var rail := get_child(1) as CollisionShape2D
		rail.disabled = sides==0
		rail.position = panel_shift+Vector2(-10 if sides==1 else 10 if sides==2 else 0,0)
		rail.shape.size = Vector2(40 if sides==3 else 20,16)
	queue_redraw()

func windup() -> float:
	if kind=="burr":
		return 0.14
	if wild:
		return 0.62
	return 0.36 if kind in ["bell","hazel"] else 0.23

func animate(delta: float) -> void:
	motion = fmod(motion+delta,TAU*100.0)

func draw_flower(wet: bool) -> void:
	var texture := Art.sprite(kind)
	var size := texture.get_size()*2
	var progress := 1.0-warning/windup() if warning>0 else 0.0
	var wave := sin(motion*2.1+phase)
	var low := kind in ["pumpkin","coal","burr"]
	var lean := wave*(0.5 if low else 2.0)
	var squeeze := roundi(wave*0.95+progress*5.0-beam*14.0)
	var tint := Color.WHITE.lerp(Color(1.6,1.4,1.1),progress)
	if warning>0:
		lean += sin(motion*46)*progress*2.0
		if wild and not low:
			lean += 6*position.direction_to(aim).x
	elif beam>0:
		lean += signf(aim.x-position.x)*beam*18
	if kind=="melon" and (facing_left if wild else aim!=Vector2.ZERO and aim.x<position.x):
		draw_set_transform(Vector2.ZERO,0,Vector2(-1,1))
		lean = -lean
	# Anchor the roots while the upper stem bends in pixel steps.
	var lift := roundi(32*sin(progress*PI)) if kind=="pumpkin" else 0
	var height := int(size.y)-squeeze
	var x := roundi(-size.x/2)
	var start := 0
	while start<height:
		var shift := roundi(lean*(1.0-float(start)/height))
		var end := start+1
		while end<height and roundi(lean*(1.0-float(end)/height))==shift:
			end += 1
		var source := Rect2(0,start*texture.get_height()/float(height),texture.get_width(),(end-start)*texture.get_height()/float(height))
		var rect := Rect2(x+shift,6-height+start-lift,size.x,end-start)
		var shade := Color(32,32,32) if flash>0 else tint
		if wet:
			Atlas.wet_sprite(self,texture,rect,source,shade)
		else:
			draw_texture_rect_region(texture,rect,source,shade)
		start = end
	draw_set_transform(Vector2.ZERO)

func charge_particles() -> void:
	var progress := 1.0-warning/windup()
	var hue := Color(Atlas.FLORA[kind][5]).lightened(0.32)
	var center := Vector2(0,-12 if kind=="burr" else -22)
	for i in 9:
		var direction := Vector2.RIGHT.rotated(phase+i*TAU/9+progress*1.7)
		var radius := lerpf(32.0,6.0,progress)+(i%3)*3
		var point := (center+direction*radius).round()
		draw_rect(Rect2(point,Vector2(3,3)),Color("fffac9") if i%3==0 else hue)
		if kind=="bell":
			draw_line(point,point+direction*5,hue,2)
	var target := aim-position
	var color := Color("ffe28c" if aim_locked() else "ff765b") if wild else hue
	if kind=="hazel" and not wild:
		target = Vector2.ZERO
		draw_arc(target,traits.hex,0,TAU,48,Color(hue,0.36),1.5)
	elif wild and kind in ["melon","balm"]:
		if not in_flight():
			preload("res://scripts/barrage.gd").warn(self,kind,target.angle(),maxf(65,target.length()),false)
	elif kind!="burr":
		draw_arc(target,86 if kind=="pumpkin" else 24,0,TAU,28,Color(color,0.55),2)
		draw_arc(target,86 if kind=="pumpkin" else 24,-PI/2,TAU*progress-PI/2,28,color,3)
	if kind=="bell":
		preload("res://scripts/storm_strike.gd").sparks(self,target,progress)

func burr_offset(index: int) -> Vector2:
	return (Vector2.RIGHT.rotated(angle+index*PI/2)*46).round()

func lightning() -> void:
	preload("res://scripts/storm_strike.gd").bolt(self,aim-position,beam)

const FLIGHT_FRACTION := 0.74

func aim_locked() -> bool:
	if not wild or warning<=0 or kind in ["burr","pumpkin"]:
		return false
	return in_flight() if kind in ["melon","balm"] else warning<=Atlas.AIM_LOCK_SECONDS+0.000001

func in_flight() -> bool:
	return kind in ["melon","balm"] and warning>0 and warning<=windup()*FLIGHT_FRACTION+0.000001

func volley() -> void:
	var t := clampf(1.0-warning/(windup()*FLIGHT_FRACTION),0,1)
	if t<=0:
		return
	var origin := Vector2(0,-24)
	var side := origin.direction_to(aim-position).orthogonal()
	var petals := kind=="balm"
	var count := 11 if petals else 3
	for i in count:
		var travel := clampf(t*1.38-float(i)/count*0.38,0,1)
		if travel<=0:
			continue
		var point := origin.lerp(aim-position,travel)
		point += side*sin(i*2.3+travel*(4 if petals else 0)) * travel * (24 if petals else 12)
		point.y -= 14*sin(travel*PI)
		if beam>0:
			point += Vector2.RIGHT.rotated(i*2.4)*18*(1-beam/0.13)
		draw_set_transform(point.round(),travel*6+i if petals else side.angle())
		if petals:
			draw_rect(Rect2(-4,-3,8,6),Color("a72a49"))
			draw_rect(Rect2(-3,-4,5,6),Color("ff577b"))
			draw_rect(Rect2(-3,-4,3,2),Color("ffd3d1"))
		else:
			draw_rect(Rect2(-3,-3,6,6),Color("120f1b"))
			draw_rect(Rect2(-2,-5,4,10),Color("120f1b"))
			draw_rect(Rect2(-2,-3,2,3),Color("90919e"))
	draw_set_transform(Vector2.ZERO)

func shockwave() -> void:
	var t := 1.0-beam/0.32
	for ring in [0.0,0.17]:
		if t>ring:
			draw_arc(Vector2.ZERO,86*sqrt(t-ring),0,TAU,40,Color(1,0.83,0.49,1-t),4)
	for i in 18:
		var p := Vector2.RIGHT.rotated(i*TAU/18)*(46+40*t)
		p.y -= sin(t*PI)*(10+i%4*6)
		draw_rect(Rect2(p.round(),Vector2(7,5)),Color(0.71,0.43,0.23,1-t))

func production_meter() -> void:
	var center := Vector2(0,-maxf(48,Art.sprite(kind).get_height()*2+11))
	var fraction := clampf(production_left/PRODUCTION_INTERVAL,0,1)
	var ink := Color("392729")
	draw_circle(center,13,ink)
	draw_arc(center,10.5,0,TAU,40,Color("775540"),3)
	if fraction>0:
		draw_arc(center,10.5,-PI/2,TAU*fraction-PI/2,40,Color("ffcf75") if production_left<=10 else Color("b9df82"),3)
	draw_set_transform(center,0,Vector2.ONE*0.5)
	preload("res://scripts/icons.gd").paint(self,Atlas.FLORA[kind][1])
	draw_set_transform(Vector2.ZERO)
	var seconds := ceili(production_left)
	preload("res://scripts/hud_art.gd").label(self,center+Vector2.UP*22,"%d:%02d"%[floori(seconds/60.0),seconds%60],Color("ffefbd"),13)

func _draw() -> void:
	if kind in Atlas.FLOORS or kind in Atlas.PANELS:
		draw_set_transform(panel_shift)
		preload("res://scripts/homestead.gd").paint(self,kind,angle!=0,fuel>0)
		if hp<maximum:
			draw_rect(Rect2(-16,10,32,4),Color("392622"))
			draw_rect(Rect2(-16,10,32*hp/maximum,2),Color("cde67c"))
		return
	if kind=="fire_kit":
		preload("res://scripts/fire.gd").paint(self,fuel,motion)
		return
	if heat.left>0:
		preload("res://scripts/fire_flora.gd").paint(self)
	var ink := Color("763e31") if wild else Color("374931")
	var wet := Atlas.wading(global_position)
	if not wet:
		draw_rect(Rect2(-17,3,34,7),Color("44332756"))
	match kind:
		_ when kind in Atlas.FLORA:
			if kind=="burr":
				for i in 4:
					var tip := burr_offset(i)
					draw_line(Vector2(0,-9),tip-Vector2(0,8),Color("713f2c"),3)
					Art.draw(self,"burr",tip+Vector2(0,3),Vector2(1.5,1.5),Color(32,32,32) if flash>0 else Color.WHITE)
			draw_flower(wet)
			if wet:
				Atlas.waterline(self,16)
			if boosted:
				draw_rect(Rect2(14,-34,8,2),Color("cbff75"))
				draw_rect(Rect2(17,-37,2,8),Color("cbff75"))
			if kind=="bell":
				for side in [-1,1]:
					var spark := Vector2(side*20,-28+roundf(sin(motion*7+side)*3))
					draw_polyline(PackedVector2Array([spark,spark+Vector2(4,-5),spark+Vector2(5,-2),spark+Vector2(9,-7)]),Color("bcffff"),2)
		"plant_box":
			draw_set_transform(Vector2(0,-12),0,Vector2.ONE*1.5)
			preload("res://scripts/icons.gd").paint(self,kind)
			draw_set_transform(Vector2.ZERO)
		"kitchen_kit":
			draw_set_transform(Vector2(1,-8),0,Vector2(1.25,1.25))
			preload("res://scripts/icons.gd").paint(self,"kitchen_kit")
			draw_set_transform(Vector2.ZERO)
			for i in 3:
				var t := fposmod(motion*0.65+i/3.0,1.0)
				draw_rect(Rect2(-7+5*i+sin(t*6)*2,-20-t*13,3,3),Color(1,0.95,0.8,0.6*(1-t)))
		"bench_kit","lab_kit","chest_kit":
			var lab := kind=="lab_kit"
			var chest := kind=="chest_kit"
			var tone := Color("52847b" if lab else "bc7542")
			draw_rect(Rect2(-18,-21,36,24),Color("643929"))
			draw_rect(Rect2(-16,-19,32,18),tone)
			draw_rect(Rect2(-19,-14,38,3),ink)
			draw_rect(Rect2(-15,-19,30,3),tone.lightened(0.35))
			for x in [-14,10]:
				draw_rect(Rect2(x,-10,4,15),Color("774632"))
			if lab:
				draw_rect(Rect2(-5,-32,10,13),Color("acf2b9"))
				draw_rect(Rect2(-3,-36,6,5),ink)
			elif chest:
				draw_rect(Rect2(-3,-15,6,7),Color("ffcf69"))
			else:
				draw_rect(Rect2(-15,-27,5,7),ink)
				draw_rect(Rect2(-16,-29,18,5),Color("dba967"))
		"post":
			draw_rect(Rect2(-4,-34,8,38),ink)
			draw_rect(Rect2(-2,-32,4,34),Color("aa7949"))
			draw_rect(Rect2(-12,-42,24,6),ink)
			draw_rect(Rect2(-9,-45,18,5),ink)
			draw_rect(Rect2(-7,-43,14,3),Color("c69460"))
			draw_rect(Rect2(-11,-19,22,4),Color("ad7544"))
			draw_rect(Rect2(-10,-36,20,19),ink)
			draw_rect(Rect2(-8,-34,16,15),Color("ffd968" if powered else "9c8061"))
			draw_rect(Rect2(-5,-32,8,8),Color("fffbc7" if powered else "d39c58"))
	if wild:
		draw_colored_polygon(PackedVector2Array([Vector2(-5,-51),Vector2(5,-51),Vector2(0,-45)]),Color("e55242"))
	if hp < maximum:
		draw_rect(Rect2(-16,10,32,4),ink)
		draw_rect(Rect2(-16,10,32*hp/maximum,3),Color("ff8869" if wild else "adec94"))
	if warning>0:
		charge_particles()
	if not wild and kind in ["balm","melon"] and (warning>0 or beam>0):
		volley()
	elif kind=="pumpkin" and beam>0:
		shockwave()
	elif beam>0 and kind=="bell":
		lightning()
	elif beam>0 and kind not in ["burr","hazel","loom","melon","balm"]:
		draw_line(Vector2(0,-18),aim-position,Color("ff9770" if wild else "e2ff93"),3)
	if flash>0:
		draw_arc(Vector2(0,-10),18,0,TAU,20,Color.WHITE,2)
	if not wild and kind in Atlas.FLORA and hp>0 and collision_layer!=0:
		var height := maxf(48,Art.sprite(kind).get_height()*2+11)
		if Rect2(-24,-height-14,48,height+26).has_point(get_local_mouse_position()):
			production_meter()
