extends RefCounted

const Storm = preload("res://scripts/storm_strike.gd")

# Count, spacing in radians, speed, travel distance, rim, core.
const PATTERNS := {
	# Lightning advances in seconds at a locked point instead of traveling.
	"lightning":[1,0.0,1.0,Storm.WARNING+Storm.FLASH,"318cff","c3ffff"],
	"embers":[3,0.44,205.0,285.0,"ff5c2a","fff285"],
	"volatile":[8,TAU/8,155.0,170.0,"ad39ef","ffbdff"],
	"quiller":[1,0.24,290.0,520.0,"a43729","ffe48c"],
	"frost_maw":[7,0.30,190.0,465.0,"295d9d","a4ffff"],
	"melon":[3,0.31,210.0,440.0,"edbe61","362036"],
	"balm":[5,0.43,150.0,330.0,"92233e","ff93a6"]
}
signal changed
var fans: Array[Dictionary] = []

func launch(kind: String,origin: Vector2,aim: Vector2,power: float) -> void:
	var info: Array = PATTERNS[kind]
	var rays := PackedVector2Array()
	for i in info[0]:
		rays.append(Vector2.RIGHT.rotated(origin.angle_to_point(aim)+(i-(info[0]-1)*0.5)*info[1]))
	fans.append({"kind":kind,"origin":origin,"distance":0.0,"power":power,"rays":rays,"hit":[]})
	if kind=="lightning":
		fans.back().strike = origin+(aim-origin).limit_length(Storm.REACH)
	changed.emit()

static func valid(data: Variant) -> bool:
	if not data is Array:
		return false
	for fan in data:
		if not fan is Dictionary or not fan.has_all(["kind","origin","distance","power","rays","hit"]) or not PATTERNS.has(fan.kind):
			return false
		if not fan.origin is Vector2 or not fan.rays is PackedVector2Array or not fan.hit is Array or not fan.distance is float or not fan.power is float:
			return false
		if fan.has("strike") and not fan.strike is Vector2:
			return false
	return true

func tick(arena: Node2D,delta: float) -> void:
	if fans.is_empty():
		return
	var altered := false
	var targets: Array = [arena.player]+arena.garden.allies
	if arena.coop!=null and arena.coop.host:
		targets = arena.coop.live_players()+arena.garden.light_allies()
	var space := arena.get_world_2d().direct_space_state
	for fan in fans.duplicate():
		var info: Array = PATTERNS[fan.kind]
		var previous: float = fan.distance
		fan.distance = minf(info[3],previous+info[2]*delta)
		if fan.kind=="lightning":
			# Old saves may contain a traveling bolt with no locked point.
			if not fan.has("strike") or fan.distance>=info[3]:
				fans.erase(fan)
				altered = true
			if fan.has("strike") and previous<Storm.WARNING and fan.distance>=Storm.WARNING:
				arena.get_node("../Effects").world_sound("thunder",fan.strike)
				for unit in targets:
					if unit.is_queued_for_deletion() or unit.position.distance_to(fan.strike)>Storm.RADIUS or not arena.clear_path(fan.origin,unit.position):
						continue
					if unit==arena.player:
						if unit.dash_left<=0 and unit.shield_time<=0:
							arena.hurt_player(fan.power,fan.origin,"lightning")
					elif arena.coop!=null and unit in arena.coop.bodies.values():
						arena.coop.damage(unit,fan.power,fan.origin,"lightning",true)
					else:
						arena.garden.hit_ally(unit,fan.power)
			continue
		for i in range(fan.rays.size()-1,-1,-1):
			var ray: Vector2 = fan.rays[i]
			var a: Vector2 = fan.origin+ray*previous
			var b: Vector2 = fan.origin+ray*fan.distance
			var query := PhysicsRayQueryParameters2D.create(a,b,1)
			var wall := space.intersect_ray(query)
			# A step can start exactly on the firing plant's collision boundary.
			if not wall.is_empty() and wall.collider.get_script()==arena.garden.Plant and wall.collider.position==fan.origin:
				query.exclude = [wall.rid]
				wall = space.intersect_ray(query)
			var end: Vector2 = wall.get("position",b)
			var contact: Node2D
			var nearest := INF
			for unit in targets:
				if unit.is_queued_for_deletion() or unit.name in fan.hit:
					continue
				var point := Geometry2D.get_closest_point_to_segment(unit.position,a,end)
				if unit.position.distance_to(point)<=14 and a.distance_squared_to(point)<nearest and arena.clear_path(point,unit.position):
					nearest = a.distance_squared_to(point)
					contact = unit
			if contact:
				fan.hit.append(str(contact.name))
				if arena.coop!=null and arena.coop.host and contact in arena.coop.bodies.values() and contact!=arena.player:
					arena.coop.damage(contact,fan.power,fan.origin,fan.kind,true)
				elif contact==arena.player:
					arena.hurt_player(fan.power,fan.origin,fan.kind.replace("_"," "))
					if fan.kind=="frost_maw" and contact.shield_time<=0:
						contact.slow_time = 3.0
				else:
					arena.garden.hit_ally(contact,fan.power)
			elif not wall.is_empty():
				var block = wall.collider
				if block.get_script()==arena.garden.Plant and block in arena.garden.plants and arena.garden.breakable(block) and str(block.position) not in fan.hit:
					fan.hit.append(str(block.position))
					arena.garden.damage(block,fan.power)
			else:
				continue
			fan.rays.remove_at(i)
			altered = true
		if fan.rays.is_empty() or fan.distance>=info[3]:
			fans.erase(fan)
			altered = true
	if altered:
		changed.emit()

static func warn(canvas: Node2D,kind: String,heading: float,length: float,locked: bool) -> void:
	var info: Array = PATTERNS[kind]
	var color := Color("ffe28c" if locked else "ff8870",0.75)
	for i in info[0]:
		var dir := Vector2.RIGHT.rotated(heading+(i-(info[0]-1)*0.5)*info[1])
		canvas.draw_dashed_line(dir*17,dir*length,color,1.5,6)

func paint(canvas: Node2D) -> void:
	for fan in fans:
		var info: Array = PATTERNS[fan.kind]
		if fan.kind=="lightning":
			if fan.has("strike"):
				Storm.paint(canvas,fan.strike,fan.distance)
			continue
		for dir in fan.rays:
			var p: Vector2 = (fan.origin+dir*fan.distance).round()
			canvas.draw_line(p-dir*15,p,Color(info[4],0.68),5)
			if fan.kind in ["embers","volatile"]:
				preload("res://scripts/night_traits.gd").stamp(canvas,"fire" if fan.kind=="embers" else "shard",p,dir.x<0)
				continue
			canvas.draw_circle(p,6,Color("392332"))
			canvas.draw_circle(p,5,Color(info[4]))
			canvas.draw_circle(p,3,Color(info[5]))
			canvas.draw_rect(Rect2(p-Vector2(2,3),Vector2(2,2)),Color.WHITE)
