extends RefCounted

const Atlas = preload("res://scripts/atlas.gd")
const VAULT := [preload("res://assets/vault_ice0.png"),preload("res://assets/vault_ice1.png"),preload("res://assets/vault_ice2.png")]
const ROCKS := [
	[preload("res://assets/crag0_0.png"),preload("res://assets/crag0_1.png"),preload("res://assets/crag0_2.png")],
	[preload("res://assets/crag1_0.png"),preload("res://assets/crag1_1.png"),preload("res://assets/crag1_2.png")],
	[preload("res://assets/crag2_0.png"),preload("res://assets/crag2_1.png"),preload("res://assets/crag2_2.png")],
	[preload("res://assets/crag3_0.png"),preload("res://assets/crag3_1.png"),preload("res://assets/crag3_2.png")],
]
const LEDGES := [
	[preload("res://assets/ledge0_0.png"),preload("res://assets/ledge0_1.png"),preload("res://assets/ledge0_2.png")],
	[preload("res://assets/ledge1_0.png"),preload("res://assets/ledge1_1.png"),preload("res://assets/ledge1_2.png")],
	[preload("res://assets/ledge2_0.png"),preload("res://assets/ledge2_1.png"),preload("res://assets/ledge2_2.png")],
	[preload("res://assets/ledge3_0.png"),preload("res://assets/ledge3_1.png"),preload("res://assets/ledge3_2.png")],
]
static var RIDGES: Array = preload("res://scripts/world_layout.gd").data["RIDGES"]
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
var cliff_heights := PackedFloat32Array()
var rock_index := {}
var last_cell := Vector2i.MAX
var last_player := Vector2.INF
var local_cliffs: Array[int] = []
var ruin := Vector2.ZERO

func build(world: Node2D,body: StaticBody2D) -> void:
	ruin = world.get_node("Foraging").ruin_position
	populate(world.get_node("Waters"),world,body)

func populate(water: StaticBody2D,world: Node2D = null,body: StaticBody2D = null) -> void:
	for prop in preload("res://scripts/world_layout.gd").data.OBJECTS:
		if prop[0]=="crag":
			add_rock(world,body,prop[1],Atlas.region(prop[1]))
	for i in [2]:
		var scale := Atlas.arena_scale(Atlas.BOSSES[i])
		var count := roundi(36*scale)
		for step in count:
			var angle := TAU*step/count
			if GATES[i].any(func(gate: float) -> bool: return absf(angle_difference(angle,gate))<(0.23 if i==1 else 0.31)):
				continue
			var radius := Atlas.rim(Atlas.BOSSES[i],angle)
			var point: Vector2 = Atlas.LAIRS[i]+Vector2.RIGHT.rotated(angle)*radius
			if Atlas.trail_distance(point)>80 and not water.touches_water(point,48):
				add_rock(world,body,point.round(),i,i==1)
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
					if Atlas.trail_distance(point)>90 and not water.reserved(point,78) and not crowded(point,60):
						add_rock(world,body,point,i)
	for ridge in RIDGES:
		for i in range(1,ridge.size()):
			var start: Vector2 = ridge[i-1]
			var end: Vector2 = ridge[i]
			var count := ceili(start.distance_to(end)/104)
			for j in count:
				var p := start.lerp(end,float(j)/count)
				p += start.direction_to(end).orthogonal()*sin(p.x*0.021+p.y*0.033)*44
				if cos(p.y/125+p.x/79)>0.65:
					continue
				if Atlas.LAIRS.any(func(center: Vector2) -> bool: return center.distance_to(p)<713):
					continue
				if not water.reserved(p,80) and not crowded(p,70) and Atlas.trail_distance(p)>91:
					var region := Atlas.region(p)
					if region==0 and p.x>Atlas.bank(0,p.y):
						region = 3
					add_rock(world,body,p.round(),region,false,true)

func crowded(p: Vector2,gap: float) -> bool:
	var cell := Vector2i((p/200).floor())
	for x in range(cell.x-1,cell.x+2):
		for y in range(cell.y-1,cell.y+2):
			for q in buckets.get(Vector2i(x,y),[]):
				if p.distance_squared_to(q)<gap*gap:
					return true
	return false

func add_rock(world: Node2D,body: StaticBody2D,p: Vector2,region: int,vault := false,low := false) -> void:
	var index := rocks.size()
	rock_index[p] = index
	rocks.append(p)
	if world==null:
		return
	var cell := Vector2i((p/200).floor())
	if not buckets.has(cell):
		buckets[cell] = []
	buckets[cell].append(p)
	var shape := CircleShape2D.new()
	shape.radius = RADIUS
	world._add_shape(body,shape,p)
	var sprite := Sprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.material = world.still_art
	sprite.texture = VAULT[index%3] if vault else (LEDGES if low else ROCKS)[region][index%3]
	sprite.position = p+Vector2(0,23)
	sprite.offset = Vector2(0,-29.5 if vault else -30.5)
	sprite.flip_h = index%5<2
	sprite.scale = Vector2.ONE*2
	sprite.modulate = Color.WHITE.darkened(0.09*(0.5+0.5*sin(index*3.7)))
	world.add_child(sprite)
	cliffs.append(sprite)
	cliff_heights.append(76.0 if low else 108.0)

func reserved_for_layout(p: Vector2) -> bool:
	for boss in Atlas.LAIRS:
		if p.distance_to(boss)<700:
			return true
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

func mark_grid(grid: AStarGrid2D,blocks: Array[Rect2i]) -> void:
	for rock in rocks:
		var center := Vector2i((rock/20).floor())
		for x in range(center.x-3,center.x+4):
			for y in range(center.y-3,center.y+4):
				var cell := Vector2i(x,y)
				if grid.is_in_boundsv(cell) and grid.get_point_position(cell).distance_to(rock)<RADIUS+16:
					grid.set_point_solid(cell)
					blocks.append(Rect2i(cell,Vector2i.ONE))
	blocks.append(Rect2i(Vector2i(((ruin-Vector2(70,55))/20).floor()),Vector2i(8,4)))
	grid.fill_solid_region(blocks[-1],true)


func reveal_player(p: Vector2) -> void:
	if last_player==p:
		return
	last_player = p
	var cell := Vector2i((p/200).floor())
	if cell!=last_cell:
		for i in local_cliffs:
			cliffs[i].self_modulate.a = 1.0
		local_cliffs.clear()
		for x in range(cell.x-1,cell.x+2):
			for y in range(cell.y-1,cell.y+2):
				for rock in buckets.get(Vector2i(x,y),[]):
					local_cliffs.append(rock_index[rock])
		last_cell = cell
	for i in local_cliffs:
		var offset := rocks[i]-p
		if absf(offset.x)>78 or offset.y < -23 or offset.y>125:
			if cliffs[i].self_modulate.a<1.0:
				cliffs[i].self_modulate.a = 1.0
			continue
		var edge := maxf(absf(offset.x)/78.0,offset.y/cliff_heights[i])
		cliffs[i].self_modulate.a = lerpf(0.33,1.0,smoothstep(0.76,1.0,edge))
