extends RefCounted

const Atlas = preload("res://scripts/atlas.gd")
const ROCKS := [
	[preload("res://assets/crag0_0.png"),preload("res://assets/crag0_1.png"),preload("res://assets/crag0_2.png")],
	[preload("res://assets/crag1_0.png"),preload("res://assets/crag1_1.png"),preload("res://assets/crag1_2.png")],
	[preload("res://assets/crag2_0.png"),preload("res://assets/crag2_1.png"),preload("res://assets/crag2_2.png")],
	[preload("res://assets/crag3_0.png"),preload("res://assets/crag3_1.png"),preload("res://assets/crag3_2.png")],
]
const RIDGES := [
	[Vector2(-3000,-520),Vector2(-2780,-397),Vector2(-2710,-260),Vector2(-2790,-55)],
	[Vector2(-1620,910),Vector2(-1810,1150),Vector2(-2000,1180),Vector2(-2090,1430)],
	[Vector2(-535,1250),Vector2(-282,1130),Vector2(17,1210),Vector2(130,1500)],
	[Vector2(57,-1180),Vector2(-96,-866),Vector2(-356,-705),Vector2(-519,-775)],
	[Vector2(1506,1120),Vector2(1280,1260),Vector2(1240,1410)],
	[Vector2(2640,-1340),Vector2(2520,-876),Vector2(2800,-678)],
	[Vector2(4400,-236),Vector2(4180,28),Vector2(4330,360)],
	[Vector2(2310,1130),Vector2(2380,1360),Vector2(2260,1510)],
	[Vector2(2500,2180),Vector2(2790,1950),Vector2(3060,1960)],
	[Vector2(1470,-1240),Vector2(1200,-1310),Vector2(950,-1250),Vector2(834,-1100)]
]
const VAULT_LEDGES := [
	[[Vector2(-206,-109),Vector2(-60,-215),Vector2(157,-162),Vector2(213,59),Vector2(96,232)],
	[Vector2(-43,205),Vector2(-164,187),Vector2(-245,58)]],
	[[Vector2(-170,-181),Vector2(-221,41),Vector2(-125,183),Vector2(13,227)],
	[Vector2(74,-235),Vector2(184,-123),Vector2(220,114),Vector2(127,220)]],
	[[Vector2(264,-81),Vector2(114,-196),Vector2(-81,-166),Vector2(-221,-48),Vector2(-185,184),Vector2(61,218)],
	[Vector2(313,204),Vector2(180,134),Vector2(142,37)]]
]
const RADIUS := 43.0
const GATES := [[0.57,1.8],[2.79,1.02],[3.81,4.95]]
var rocks: Array[Vector2] = []
var buckets := {}
var cliffs: Array[Sprite2D] = []
var ruin := Vector2.ZERO

func build(world: Node2D,body: StaticBody2D) -> void:
	ruin = world.get_node("Foraging").ruin_position
	for i in Atlas.LAIRS.size():
		var scale := Atlas.arena_scale(Atlas.BOSSES[i])
		var count := roundi(30*scale)
		for step in count:
			var angle := TAU*step/count
			if absf(angle_difference(angle,GATES[i][0]))<0.41 or absf(angle_difference(angle,GATES[i][1]))<0.37:
				continue
			var radius := 306+23*sin(3*angle+i)+10*cos(7*angle)+10*sin(2*angle-i)
			if i==1:
				# Broader corners keep the northern and eastern faces inside the map.
				radius = 306*scale-18*cos(4*angle)+7*sin(3*angle)
			var point: Vector2 = Atlas.LAIRS[i]+Vector2.RIGHT.rotated(angle)*radius
			add_rock(world,body,point.round(),i)
	# A broken crescent, twin spurs and a hooked ravine. Coordinates relative to loot.
	for i in Atlas.VAULTS.size():
		var center: Vector2 = Atlas.VAULTS[i]
		for ledge in VAULT_LEDGES[i]:
			for step in range(1,ledge.size()):
				var a: Vector2 = center+ledge[step-1]
				var b: Vector2 = center+ledge[step]
				var count := ceili(a.distance_to(b)/65)
				for j in count:
					var point := a.lerp(b,float(j)/count).round()
					if Atlas.trail_distance(point)>90 and not world.get_node("Waters").reserved(point,44):
						add_rock(world,body,point,i)
	for ridge in RIDGES:
		for i in range(1,ridge.size()):
			var start: Vector2 = ridge[i-1]
			var end: Vector2 = ridge[i]
			var count := ceili(start.distance_to(end)/63)
			for j in count:
				var p := start.lerp(end,float(j)/count)
				p += start.direction_to(end).orthogonal()*sin(p.x*0.021+p.y*0.033)*12
				if not world.get_node("Waters").reserved(p,42) and Atlas.trail_distance(p)>91:
					var region := Atlas.region(p)
					if region==0 and p.x>-900:
						region = 3
					add_rock(world,body,p.round(),region)

func add_rock(world: Node2D,body: StaticBody2D,p: Vector2,region: int) -> void:
	var index := rocks.size()
	rocks.append(p)
	var cell := Vector2i((p/200).floor())
	if not buckets.has(cell):
		buckets[cell] = []
	buckets[cell].append(p)
	var shape := CircleShape2D.new()
	shape.radius = RADIUS
	world._add_shape(body,shape,p)
	var sprite := Sprite2D.new()
	sprite.texture = ROCKS[region][index%3]
	var height := 1.45+0.75*(0.5+0.5*sin(index*14.78))
	sprite.position = p+Vector2(0,23)
	sprite.offset = Vector2(0,-19-23/height)
	sprite.flip_h = index%5<2
	sprite.scale = Vector2(2.0+0.15*cos(index*8.1),height)
	sprite.modulate = Color.WHITE.darkened(0.09*(0.5+0.5*sin(index*3.7)))
	world.add_child(sprite)
	cliffs.append(sprite)

# The seeded outer-site sequence is part of the save format. Preserve its
# original sampling mask while the live collision grid uses the larger ring.
func reserved_for_layout(p: Vector2) -> bool:
	var delta: Vector2 = p-Atlas.LAIRS[1]
	if delta.length()>610:
		return reserved(p,80)
	if delta.length()<433:
		return true
	for step in 30:
		var angle := TAU*step/30
		if absf(angle_difference(angle,GATES[1][0]))<0.41 or absf(angle_difference(angle,GATES[1][1]))<0.37:
			continue
		var radius := 306+23*sin(3*angle+1)+10*cos(7*angle)+10*sin(2*angle-1)
		if delta.distance_to((Vector2.RIGHT.rotated(angle)*radius).round())<RADIUS+80:
			return true
	return false

func reserved(p: Vector2,margin := 35.0) -> bool:
	if p.distance_to(ruin)<135:
		return true
	for vault in Atlas.VAULTS:
		if p.distance_to(vault)<275:
			return true
	for i in Atlas.LAIRS.size():
		if p.distance_to(Atlas.LAIRS[i])<433*Atlas.arena_scale(Atlas.BOSSES[i]):
			return true
	var cell := Vector2i((p/200).floor())
	for x in range(cell.x-1,cell.x+2):
		for y in range(cell.y-1,cell.y+2):
			for rock in buckets.get(Vector2i(x,y),[]):
				if p.distance_to(rock)<RADIUS+margin:
					return true
	return false

func mark_grid(grid: AStarGrid2D) -> void:
	for rock in rocks:
		var center := Vector2i((rock/20).floor())
		for x in range(center.x-3,center.x+4):
			for y in range(center.y-3,center.y+4):
				var cell := Vector2i(x,y)
				if grid.is_in_boundsv(cell) and grid.get_point_position(cell).distance_to(rock)<RADIUS+16:
					grid.set_point_solid(cell)
	grid.fill_solid_region(Rect2i(Vector2i(((ruin-Vector2(70,55))/20).floor()),Vector2i(8,4)),true)


func reveal_player(p: Vector2) -> void:
	for i in rocks.size():
		var offset := rocks[i]-p
		if absf(offset.x)>78 or offset.y < -23 or offset.y>125:
			if cliffs[i].self_modulate.a<1.0:
				cliffs[i].self_modulate.a = 1.0
			continue
		var edge := maxf(absf(offset.x)/78.0,offset.y/(54*cliffs[i].scale.y))
		cliffs[i].self_modulate.a = lerpf(0.33,1.0,smoothstep(0.76,1.0,edge))
