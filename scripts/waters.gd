extends StaticBody2D

const Atlas = preload("res://scripts/atlas.gd")
const NAMES := ["Alder Ford","Reed Crossing","Ash Narrows"]
const SPANS := [[480,1600],[480,-800],[3480,2480]]
# Flooded bends and backwaters. Pools overlap to form bays and spits.
const POOLS := [
	# Split the approaches to the old ford, the laboratory and the east uplands.
	[-467,417,155,232],[-388,247,148,141],[-552,581,115,124],
	[842,-459,247,145],[1020,-382,198,121],[1136,-550,112,224],
	[39,-198,205,132],[-91,-327,96,167],
	[506,1470,358,181],[774,1550,195,144],[1040,1806,143,276],
	[-2537,182,175,419],[-2466,550,192,161],[-2222,628,164,121],
	[-2112,-420,233,166],[-2800,1785,259,172],[-2574,1910,180,149],
	[2670,315,200,151],[2812,222,176,170],[2572,68,128,229],
	[3234,-645,313,133],[3385,-525,148,164],
	[2910,1220,285,132],[2711,1379,139,165],[3480,1680,238,182],
	[3732,1570,193,130],
	[-1960,-1180,281,128],[-1770,-1100,173,98],[-2180,-1210,190,77],
	[-1300,-686,213,192],[-1510,-713,137,82],[-965,1050,167,122],
	[394,-945,138,252],[251,-762,151,145],[445,-1138,192,116],
	[1990,-132,251,160],[2190,-60,157,95],[1810,1520,238,239],[1975,1675,170,140],
	[4140,-520,142,245],[4005,-690,134,145],
	[4080,864,324,152],[4290,960,158,121],[3880,742,132,162],
	[3550,2130,249,95],[3770,2240,176,125]
]
var bridges: Array[Vector2] = []
var opened := [false,false,false,false,false,false]
var trophies := [false,false,false]
var shapes: Array[CollisionShape2D] = []
var banks: Array[Rect2] = []
var buckets := {}
var slots: Array[int] = []
@onready var arena := $"../Combat"
@onready var field := $"../Foraging"
@onready var hero := $"../Player"

static func axis(i: int,t: float) -> float:
	match i:
		0: return -1050+135*sin(t/401)+73*sin(t/165)
		1: return Atlas.east(t)
	return Atlas.south(t)

static func at(i: int,t: float) -> Vector2:
	return Vector2(t,axis(i,t)) if i==2 else Vector2(axis(i,t),t)

func reserved(p: Vector2, margin := 40.0) -> bool:
	for dock in bridges:
		if p.distance_to(dock)<180:
			return true
	return touches_water(p,margin+8)

func touches_water(p: Vector2,margin := 0.0) -> bool:
	var cell := Vector2i((p/128).floor())
	for box in buckets.get(cell,[]):
		if box.grow(margin).has_point(p):
			return true
	return false

func _ready() -> void:
	for i in 3:
		for t in SPANS[i]:
			bridges.append(at(i,t))
		for step in range(1980 if i==2 else -1440,4800 if i==2 else 2400,12):
			var t := step+6
			var slot := -1
			var nearest := INF
			for j in 2:
				var d := absf(t-SPANS[i][j])
				nearest = minf(nearest,d)
				if d<40:
					slot = i*2+j
			var bend := smoothstep(48.0,220.0,nearest)
			var drift := (24*sin(t/94.0+i)+15*sin(t/43.0)+6*sin(t/17.0))*bend
			var radius := 59+8*sin(t/83.0+i)+4*sin(t/28.0)
			radius += bend*(15+19*cos(t/124.0)+9*sin(t/36.0+i)+4*cos(t/12.0))
			# Keep both sides of the biome divide in the river.
			radius = maxf(radius,absf(drift)+32)
			var size := Vector2(12,radius*2) if i==2 else Vector2(radius*2,12)
			# Let the southern channel peel away below the east bridge landing.
			if i==2 and t<2340:
				var easing := 1.0-smoothstep(2160,2340,t)
				drift = lerpf(drift,28,easing)
			var normal := Vector2.DOWN if i==2 else Vector2.RIGHT
			strip(Rect2(at(i,t)+normal*drift-size/2,size),slot)
	for pool in POOLS:
		var center := Vector2(pool[0],pool[1])
		var r := Vector2(pool[2],pool[3])
		for dx in range(-int(r.x),int(r.x),12):
			var x := center.x+dx+6
			var extent := r.y*sqrt(maxf(0,1-pow((dx+6)/r.x,2)))
			var h := extent*(1+0.11*sin(x/38)+0.055*cos(x/15))
			var y := center.y+19*sin(x/48)+0.19*dx+5*sin(x/14)
			if h>1:
				strip(Rect2(x-6,y-h,12,h*2),-1)

func strip(rect: Rect2,slot: int) -> void:
	var body := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	body.shape = box
	body.position = rect.get_center()
	add_child(body)
	shapes.append(body)
	banks.append(rect)
	var zone := rect.grow(96)
	var start := Vector2i((zone.position/128).floor())
	var end := Vector2i((zone.end/128).floor())
	for x in range(start.x,end.x+1):
		for y in range(start.y,end.y+1):
			var key := Vector2i(x,y)
			if not buckets.has(key):
				buckets[key] = []
			buckets[key].append(rect)
	slots.append(slot)

func mark_grid(grid: AStarGrid2D) -> void:
	for i in banks.size():
		if shapes[i].disabled:
			continue
		var box := banks[i].grow(14)
		var start := Vector2i((box.position/20).floor())
		var stop := Vector2i((box.end/20).ceil())
		grid.fill_solid_region(Rect2i(start,stop-start).intersection(grid.region),true)

func sync() -> void:
	for i in slots.size():
		if slots[i]>=0:
			shapes[i].disabled = opened[slots[i]]
	$"../Garden".changed()
	queue_redraw()

func nearby() -> int:
	for i in bridges.size():
		if not opened[i] and hero.position.distance_to(bridges[i])<166:
			return i
	return -1

func far_bank(i: int) -> bool:
	var v: Vector2 = hero.position-bridges[i]
	return [v.x<0,v.x>0,v.y>0][i>>1]

func hint(i: int) -> String:
	var stage := i>>1
	if i%2:
		if not opened[i-1]:
			return "Repair "+NAMES[stage]+" first"
		return "F   Lower return bridge" if far_bank(i) else "Lower from the far bank"
	if stage>0 and not trophies[stage-1]:
		return "Defeat "+Atlas.FAUNA[Atlas.BOSSES[stage-1]][0]+" first"
	return "F   Repair • 4 wood + 2 cord"

func repair(i: int) -> bool:
	if i<0 or nearby()!=i or opened[i]:
		return false
	if i%2:
		if not opened[i-1] or not far_bank(i):
			return false
	else:
		if i>0 and not trophies[(i>>1)-1]:
			return false
		if field.bag.total("wood")<4 or field.bag.total("cord")<2:
			return false
		field.bag.spend("wood",4)
		field.bag.spend("cord",2)
	if field.guest():
		arena.coop.request("bridge",str(i))
	opened[i] = true
	sync()
	if DisplayServer.get_name()!="headless":
		$"../Effects"._sound("saw")
	return true

func objective() -> String:
	if not field.bench_position.is_finite() and not field.learned.has("lab_kit"):
		return "C   Craft a workbench with 2 sticks, 1 vine and 1 flint"
	if not field.core_taken and not opened[0]:
		return "Follow the flask signs north to recover the lab core"
	for i in 3:
		if i>0 and not trophies[i-1]:
			return "Hunt the "+Atlas.FAUNA[Atlas.BOSSES[i-1]][0]+"  •  red skull"
		if not opened[2*i]:
			return "Repair "+NAMES[i]+"  •  F with 4 wood and 2 Braided Cord"
	return "Hunt the Cinder Maw" if not trophies[2] else "All three guardians defeated"

static func terrain(p: Vector2) -> int:
	if p.x<=1420:
		return 0
	return 2 if p.y>Atlas.south(p.x)-140 else 1

var shimmer := 0.0
var tick := 0.0

func _process(delta: float) -> void:
	tick += delta
	if tick>=0.16:
		shimmer += tick
		tick = 0
		queue_redraw()

func _draw() -> void:
	var region := Rect2(hero.position-Vector2(760,500),Vector2(1520,1000))
	for i in range(0,banks.size(),4):
		var p := banks[i].get_center()
		if not region.has_point(p) or slots[i]>=0:
			continue
		var phase := fposmod(shimmer*0.48+i*0.783,1.0)
		if phase>0.68:
			continue
		var sparkle := sin(phase*PI/0.68)
		var offset := Vector2(13*sin(i*2.1)+phase*8,9*cos(i)+phase*6)
		if terrain(p)==2:
			draw_rect(Rect2((p+offset-Vector2(0,phase*36)).round(),Vector2(3,5)),Color(1,0.46,0.12,sparkle))
			continue
		if terrain(p)==1:
			var glint := (p+Vector2(13*sin(i),9*cos(i))).round()
			for dir in [Vector2.UP,Vector2.RIGHT]:
				draw_line(glint-dir*sparkle*5,glint+dir*sparkle*5,Color(1,1,1,sparkle),2)
			continue
		draw_rect(Rect2((p+offset).round(),Vector2(2+roundf(sparkle*11),2)),Color(0.89,1,0.86,sparkle*0.45))
	for i in bridges.size():
		draw_set_transform(bridges[i],PI/2 if i>=4 else 0.0)
		deck(i)

func deck(i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = i+138
	var timber := [Color("b87f4f"),Color("99744b"),Color("a66844")][i>>1] as Color
	var ink := Color("533928")
	for j in range(-10,10):
		var x := j*12
		var length := rng.randi_range(58,66)
		var tone := timber.lightened(rng.randf_range(0.0,0.24))
		if not opened[i] and j>=-6 and j<6:
			continue
		draw_rect(Rect2(x,-length/2.0+6,13,length),Color("392e28a8"))
		draw_rect(Rect2(x,-length/2.0,12,length),ink)
		draw_rect(Rect2(x+1,-length/2.0+2,10,length-5),tone)
		draw_rect(Rect2(x+1,-length/2.0+2,2,length-6),tone.lightened(0.21))
		draw_rect(Rect2(x+6,rng.randi_range(-21,1),2,rng.randi_range(9,25)),tone.darkened(0.16))
		for y in [-24,22]:
			draw_rect(Rect2(x+5,y,2,2),ink)
	for y in [-31,31]:
		if opened[i]:
			for j in range(-8,8):
				var a := Vector2(j*12,y-14+roundf(8*cos(j*PI/16)))
				var b := Vector2((j+1)*12,y-14+roundf(8*cos((j+1)*PI/16)))
				draw_line(a,b,ink,5)
				draw_line(a-Vector2(0,1),b-Vector2(0,1),Color("dfb578"),2)
		for side in [-1,1]:
			var x: int = side*96
			draw_rect(Rect2(x-6,y-20,12,27),ink)
			draw_rect(Rect2(x-4,y-17,7,21),Color("916038"))
			draw_rect(Rect2(x-5,y-19,10,6),Color("edc88e"))
			for k in 2:
				draw_rect(Rect2(x-6,y-12+k*4,12,2),Color("d9b87c"))
			if not opened[i]:
				draw_rect(Rect2(x-4,y-27,8,8),Color("854630"))
				draw_rect(Rect2(x-2,y-26,4,6),Color("ffe794"))
