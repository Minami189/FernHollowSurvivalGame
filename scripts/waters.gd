extends StaticBody2D

const Atlas = preload("res://scripts/atlas.gd")
const NAMES := ["Willow Ford","Vault Steps"]
static var SPANS: Array = preload("res://scripts/world_layout.gd").data["SPANS"]
# Short stream reaches are independent of the climate curves. Each has a dry
# way around either end, even when its ford is moved in Map Studio.
const CHANNELS := [
	[Vector2(1310,-1560),Vector2(1500,-1430),Vector2(1440,-1260),Vector2(1370,-1080),Vector2(1260,-1000)],
	[Vector2(2350,-2670),Vector2(2180,-2420),Vector2(2287,-2112),Vector2(2200,-1970),Vector2(1960,-1830)]
]
static var FALLS: Array = preload("res://scripts/world_layout.gd").data["FALLS"]
static var POOLS: Array = preload("res://scripts/world_layout.gd").data["POOLS"]
var fords: Array[Vector2] = []
# Legacy saves store visited regions in the former repair flags.
var opened := [false,false,false]
var trophies := [false,false,false]
var shapes: Array[CollisionShape2D] = []
var banks: Array[Rect2] = []
var tones := PackedInt32Array()
var buckets := {}
var slots: Array[int] = []
@onready var arena := get_node_or_null("../Combat")
@onready var field := get_node_or_null("../Foraging")
@onready var hero := get_node_or_null("../Player")

static func axis(i: int,t: float) -> float:
	return Atlas.bank(i,t)

static func at(i: int,t: float) -> Vector2:
	var path: Array = CHANNELS[i]
	for j in range(1,path.size()):
		var a: Vector2 = path[j-1]
		var b: Vector2 = path[j]
		if t<=b.y:
			var u := clampf((t-a.y)/(b.y-a.y),0,1)
			var prior: Vector2 = path[maxi(0,j-2)]
			var following: Vector2 = path[mini(path.size()-1,j+1)]
			return Vector2(a.cubic_interpolate(b,prior,following,u).x,t)
	return path.back()

func reserved(p: Vector2, margin := 40.0) -> bool:
	for dock in fords:
		if p.distance_to(dock)<180:
			return true
	return touches_water(p,margin+8)

func touches_water(p: Vector2,margin := 0.0) -> bool:
	var cell := Vector2i((p/128).floor())
	for box in buckets.get(cell,[]):
		if box.grow(margin).has_point(p):
			return true
	return false

var preview := false

func _ready() -> void:
	build_banks()

func build_banks() -> void:
	Atlas.shallows.clear()
	Atlas.build_flood()
	var brush := preload("res://scripts/water_brush.gd").new(preload("res://scripts/world_layout.gd").data.PAINT)
	for i in CHANNELS.size():
		var ford := at(i,SPANS[i][0])
		fords.append(ford)
		var start := int(CHANNELS[i][0].y)
		var end := int(CHANNELS[i][-1].y)
		for y in range(floori(start/12.0)*12,end,12):
			var t := y+6
			var gap := absf(t-ford.y)
			var slot := i if gap<(78 if i==0 else 54) else -1
			var slope := absf(at(i,t+12).x-at(i,t-12).x)/24.0
			var radius := (65+12*cos(t/72.0)+9*sin(t/31.0))*sqrt(1+slope*slope)
			radius = minf(radius,126+0.35*gap)
			radius *= sqrt(smoothstep(0,92,minf(end-t,t-start)))
			if radius<1:
				continue
			brush.cut(self,Rect2(at(i,t)-Vector2(radius,6),Vector2(radius*2,12)),slot,3)
	for pool in POOLS:
		var center := Vector2(pool[0],pool[1])
		var r := Vector2(pool[2],pool[3])
		for dx in range(-int(r.x),int(r.x),12):
			var x := center.x+dx+6
			var extent := r.y*sqrt(maxf(0,1-pow((dx+6)/r.x,2)))
			var h := extent*(1+0.11*sin(x/38)+0.055*cos(x/15))
			var y := center.y+19*sin(x/48)+0.19*dx+5*sin(x/14)
			if h>1:
				brush.cut(self,Rect2(x-6,y-h,12,h*2),-1,3 if center.x<Atlas.bank(0,center.y)+360 else Atlas.region(center))

	# The northern shelf follows the lair marker when moving it in Map Studio.
	for x in range(-408,324,12):
		var u := (x+48.0)/366.0
		var span := sqrt(maxf(0,1-u*u))
		var ledge := smoothstep(24,140,absf(x))
		var cut := 18*sin(x*0.037)+8*sin(x*0.093)+36*sin(x*0.014)
		var back := 24+(1-span)*133+ledge*(cut-0.07*x)
		var height := span*(302+25*sin(x*0.021)-0.18*x+12*sin(x*0.061))
		brush.cut(self,Rect2(Atlas.LAIRS[1]+Vector2(x-6,back),Vector2(12,height)),-1,1)
	brush.apply(self)

var glints := {}

func strip(rect: Rect2,slot: int,tone: int) -> void:
	if slot>=0:
		Atlas.shallows[floori(rect.position.y/12)] = rect
	if not preview:
		var body := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = rect.size
		body.shape = box
		body.position = rect.get_center()
		body.disabled = slot>=0
		add_child(body)
		shapes.append(body)
	if banks.size()%4==0:
		var bucket := Vector2i((rect.get_center()/384).floor())
		if not glints.has(bucket):
			glints[bucket] = []
		glints[bucket].append(banks.size())
	banks.append(rect)
	tones.append(tone)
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

func mark_grid(grid: AStarGrid2D,blocks: Array[Rect2i]) -> void:
	for i in banks.size():
		if shapes[i].disabled:
			continue
		var box := banks[i].grow(14)
		var start := Vector2i((box.position/20).floor())
		var stop := Vector2i((box.end/20).ceil())
		blocks.append(Rect2i(start,stop-start).intersection(grid.region))
		grid.fill_solid_region(blocks[-1],true)

func sync() -> void:
	$"../Garden".changed()
	queue_redraw()

# A journey can have been saved on a removed deck. Move only stranded
# characters, keeping them on the side of the divide they had reached.
func blocked_by_site(p: Vector2) -> bool:
	for key in field.local_sites(p,75):
		var site: Dictionary = field.sites[key]
		var radius: float = field.site_radius(site)
		if radius>0 and site.wait<=0 and p.distance_to(site.pos)<radius+14:
			return true
	return false

func relocate_legacy(character: Dictionary) -> void:
	if not character.get("position") is Vector2:
		return
	var p: Vector2 = character.position
	if (not touches_water(p,10) or (Atlas.wading(p) and not Atlas.flooded(p))) and not blocked_by_site(p):
		return
	var side := Atlas.region(p)
	var mire := p.x<axis(0,p.y)
	for i in range(1,36):
		for j in 24:
			var q := p+Vector2.RIGHT.rotated(TAU*j/24)*20*i
			if not Atlas.BOUNDS.grow(-20).has_point(q) or Atlas.region(q)!=side or (q.x<axis(0,q.y))!=mire:
				continue
			if touches_water(q,24) or get_parent().highlands.reserved(q,20):
				continue
			if not blocked_by_site(q):
				character.position = q
				return

func discover(p: Vector2) -> void:
	var zone := Atlas.region(p)
	if zone!=0 or p.x<axis(0,p.y):
		opened[zone] = true

func objective() -> String:
	if not field.bench_position.is_finite() and not field.learned.has("lab_kit"):
		return "C   Craft a workbench with 2 sticks, 1 cord and 1 flint"
	if not field.core_taken:
		return "Follow the flask signs northeast to recover the lab core"
	for i in 3:
		if not trophies[i]:
			return "Explore "+Atlas.REGIONS[i]+"  •  Hunt the "+Atlas.FAUNA[Atlas.BOSSES[i]][0]
	return "All three guardians defeated"

var shimmer := 0.0
var tick := 0.0

func _process(delta: float) -> void:
	tick += delta
	if tick>=0.16:
		if arena.coop==null or arena.coop.host:
			discover(hero.position)
			if arena.coop!=null:
				for peer in arena.coop.roster.values():
					discover(peer.pos)
		shimmer += tick
		tick = 0
		queue_redraw()

func _draw() -> void:
	var region := (get_canvas_transform().affine_inverse()*get_viewport_rect()).grow(54)
	var start := Vector2i((region.position/384).floor())
	var end := Vector2i((region.end/384).floor())
	for x in range(start.x,end.x+1):
		for y in range(start.y,end.y+1):
			ripples(glints.get(Vector2i(x,y),[]),region)
			# Sample only visible shallow marsh tiles, independent of world size.
			for n in 14:
				var seed_id := x*83+y*277+n*47
				var pt := Vector2(x*384+posmod(seed_id*53,384),y*384+posmod(seed_id*97,384))
				if region.has_point(pt) and Atlas.flooded(pt):
					wavelet(pt,seed_id)
	for fall in FALLS:
		if region.has_point(fall):
			waterfall(fall,fall.x<Atlas.bank(0,fall.y))

func wavelet(at_point: Vector2,index: int) -> void:
	var t := fposmod(shimmer*0.41+index*0.618,1.0)
	var fade := sin(t*PI)
	var width := 4*roundf(1+fade*3)
	var p := (at_point+Vector2(t*14,4*sin(t*PI))).snapped(Vector2.ONE*2)
	draw_rect(Rect2(p,Vector2(width,2)),Color(0.84,0.98,0.80,fade*0.42))
	draw_rect(Rect2(p+Vector2(-6,4),Vector2(width*0.5,2)),Color(0.69,0.94,0.81,fade*0.32))
	draw_rect(Rect2(p+Vector2(4,6),Vector2(width,2)),Color(0.09,0.20,0.22,fade*0.24))

func ripples(indices: Array,region: Rect2) -> void:
	for i: int in indices:
		var p := banks[i].get_center()
		if not region.has_point(p):
			continue
		if tones[i]==0:
			wavelet(p,i)
			continue
		if slots[i]>=0:
			continue
		var phase := fposmod(shimmer*0.48+i*0.783,1.0)
		if phase>0.68:
			continue
		var sparkle := sin(phase*PI/0.68)
		var offset := Vector2(13*sin(i*2.1)+phase*8,9*cos(i)+phase*6)
		if tones[i]==2:
			draw_rect(Rect2((p+offset-Vector2(0,phase*36)).round(),Vector2(3,5)),Color(1,0.46,0.12,sparkle))
			continue
		if tones[i]==1:
			var flake := (p+offset-Vector2(0,phase*35)).round()
			draw_rect(Rect2(flake,Vector2(3,3)),Color(0.8,0.97,1,sparkle*0.84))
			continue

func waterfall(p: Vector2,mire: bool) -> void:
	var foam := Color("ecffca") if mire else Color("e2ffff")
	var stream := Color("8fbd77") if mire else Color("72cbca")
	for j in range(-1,2):
		var cliff := preload("res://scripts/highlands.gd").ROCKS[0 if mire else 3][absi(j)%3] as Texture2D
		var top := p+Vector2(j*71-63,-47+8*sin(j*4.9))
		draw_texture_rect(cliff,Rect2(top,Vector2(126,132)),false,Color("bfc3a1"))
	for i in range(-19,20):
		var lip := p+Vector2(i*6,roundf(8*cos(i*0.25)+4*sin(i)))
		var drop := 82+roundi(7*sin(i*0.44))-absi(i)/2
		draw_rect(Rect2(lip-Vector2(0,8),Vector2(7,drop+10)),Color("394347"))
		draw_rect(Rect2(lip-Vector2(0,9),Vector2(7,7)),Color("717761"))
		if abs(i)>16 or i in [-11,9]:
			draw_rect(Rect2(lip,Vector2(4,drop*0.65)),Color("50584d"))
			continue
		draw_rect(Rect2(lip,Vector2(7,drop)),stream.darkened(0.12*(i&3)))
		draw_rect(Rect2(lip,Vector2(6,5)),foam)
		var t := fposmod(shimmer*1.5+0.27*sin(i*1.1),1)
		draw_rect(Rect2(lip+Vector2(0,roundf(t*(drop-21))),Vector2(3,10+absi(i)%8)),Color(foam,0.56))
		var foot := lip+Vector2(0,drop)
		draw_rect(Rect2(foot-Vector2(6,5),Vector2(13,9+t*6)),stream)
		draw_rect(Rect2(foot-Vector2(5,7+t*7),Vector2(12,10+t*6)),foam)
		draw_rect(Rect2(foot-Vector2(4,17+t*10),Vector2(3,3)),foam)
		draw_rect(Rect2(foot+Vector2(2,14+20*t),Vector2(8,2)),Color(foam,1-t))
