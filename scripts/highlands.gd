extends RefCounted

const Atlas = preload("res://scripts/atlas.gd")
const ROCKS := [
	[preload("res://assets/crag0_0.png"),preload("res://assets/crag0_1.png"),preload("res://assets/crag0_2.png")],
	[preload("res://assets/crag1_0.png"),preload("res://assets/crag1_1.png"),preload("res://assets/crag1_2.png")],
	[preload("res://assets/crag2_0.png"),preload("res://assets/crag2_1.png"),preload("res://assets/crag2_2.png")],
	[preload("res://assets/crag3_0.png"),preload("res://assets/crag3_1.png"),preload("res://assets/crag3_2.png")],
]
const RIDGES := [
	[Vector2(-90,-2840),Vector2(30,-2700),Vector2(0,-2450)],
	[Vector2(2040,-3020),Vector2(2060,-2500),Vector2(1910,-2120),Vector2(2050,-1820)],
	[Vector2(230,-2150),Vector2(330,-1740),Vector2(270,-1550)],
	[Vector2(1080,-930),Vector2(1370,-780),Vector2(1470,-550)],
	[Vector2(680,1200),Vector2(1020,1010),Vector2(1340,1170)],
	[Vector2(2550,210),Vector2(2960,320),Vector2(3200,620),Vector2(3270,980)],
	[Vector2(2700,-980),Vector2(3090,-1130),Vector2(3350,-990)],
	[Vector2(3310,-3080),Vector2(3520,-3010),Vector2(3770,-3140)],
	[Vector2(4030,-1560),Vector2(4200,-1780),Vector2(4380,-1890)],
	[Vector2(5250,-2720),Vector2(5080,-2780),Vector2(5260,-2900)],
	[Vector2(6470,-2970),Vector2(6320,-2660),Vector2(6440,-2360)],
	[Vector2(5000,90),Vector2(5360,-320),Vector2(5350,-750)],
	[Vector2(6420,-80),Vector2(6280,460),Vector2(6540,750)],
	[Vector2(6880,-1800),Vector2(7110,-2010),Vector2(7600,-2110)],
	[Vector2(8650,-1650),Vector2(8770,-2090),Vector2(9010,-2260)],
	[Vector2(8900,-970),Vector2(9090,-740),Vector2(8820,-490)],
	[Vector2(8190,840),Vector2(7820,690),Vector2(7820,300)],
	[Vector2(9730,-30),Vector2(9510,170),Vector2(9330,170)],
	[Vector2(2320,1400),Vector2(3450,1390),Vector2(3870,1530)],
	[Vector2(4550,280),Vector2(4190,370),Vector2(3870,210)]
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
const GATES := [[1.76,2.75,-0.48],[3.12,1.18],[2.90,2.08]]
var rocks: Array[Vector2] = []
var buckets := {}
var cliffs: Array[Sprite2D] = []
var ruin := Vector2.ZERO

func build(world: Node2D,body: StaticBody2D) -> void:
	ruin = world.get_node("Foraging").ruin_position
	for i in Atlas.LAIRS.size():
		var scale := Atlas.arena_scale(Atlas.BOSSES[i])
		var count := roundi(36*scale)
		for step in count:
			var angle := TAU*step/count
			if GATES[i].any(func(gate: float) -> bool: return absf(angle_difference(angle,gate))<(0.23 if i==1 else 0.31)):
				continue
			var radius := Atlas.rim(Atlas.BOSSES[i],angle)
			var point: Vector2 = Atlas.LAIRS[i]+Vector2.RIGHT.rotated(angle)*radius
			if Atlas.trail_distance(point)>80:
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
				if Atlas.LAIRS.any(func(center: Vector2) -> bool: return center.distance_to(p)<713):
					continue
				if not world.get_node("Waters").reserved(p,42) and Atlas.trail_distance(p)>91:
					var region := Atlas.region(p)
					if region==0 and p.x>Atlas.bank(0,p.y):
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

func reserved_for_layout(p: Vector2) -> bool:
	return reserved(p,80)

func reserved(p: Vector2,margin := 35.0) -> bool:
	if p.distance_to(ruin)<135:
		return true
	for vault in Atlas.VAULTS:
		if p.distance_to(vault)<275:
			return true
	for i in Atlas.LAIRS.size():
		if p.distance_to(Atlas.LAIRS[i])<Atlas.rim(Atlas.BOSSES[i],Atlas.LAIRS[i].angle_to_point(p))+98:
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
