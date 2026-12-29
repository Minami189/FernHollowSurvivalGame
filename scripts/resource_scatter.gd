extends RefCounted

var rng := RandomNumberGenerator.new()
const Atlas = preload("res://scripts/atlas.gd")
const Chunks = preload("res://scripts/world_chunks.gd")

static func region(p: Vector2) -> int:
	return 3 if p.x<Atlas.bank(0,p.y) else Atlas.region(p)

static func protected(field: Node,point: Vector2) -> bool:
	var halo := Chunks.interest(point)
	if halo.has_point(Chunks.cell(field.player.position)):
		return true
	var net = field.network()
	if net and net.host:
		for peer in net.roster.values():
			if halo.has_point(Chunks.cell(peer.pos)):
				return true
	if field.session.fire.visible and halo.has_point(Chunks.cell(field.session.fire.position)):
		return true
	for building in field.get_node("../Garden").plants:
		if not building.wild and halo.has_point(Chunks.cell(building.position)):
			return true
	return false

func regrow(field: Node,key: String) -> bool:
	var site: Dictionary = field.sites[key]
	if not site.pos.is_finite():
		return place(field,key)
	var zone := region(site.pos)
	for attempt in 120:
		var p := (Atlas.BOUNDS.position+Vector2(80,80)+Vector2(rng.randf(),rng.randf())*(Atlas.BOUNDS.size-Vector2(160,160))).round()
		if region(p)!=zone or Atlas.travel_lane(p) or protected(field,p):
			continue
		if _clear(field,p,[field.ruin_position],site.id=="vine"):
			site.pos = p
			return true
	return false

func place(field: Node2D, key: String) -> bool:
	var site: Dictionary = field.sites[key]
	var buildings := [field.chest_position,field.ruin_position,field.session.fire.position]
	for station in field.get_node("../Garden").plants:
		if station.kind.ends_with("_kit"):
			buildings.append(station.position)
	for attempt in 400:
		var point := Vector2(rng.randi_range(42,1558),rng.randi_range(48,912))
		if site.get("starter",false) and attempt<300:
			point = Vector2(rng.randi_range(400,1200),rng.randi_range(308,640))
		if key in ["vine3","vine4","vine5","vine6","vine7","vine8"] and attempt<60:
			var base: Vector2 = field.sites["vine"+str(int(key.right(1))%3)].pos
			point = (base+Vector2.RIGHT.rotated(rng.randf()*TAU)*rng.randf_range(48,66)).round()
			if not Rect2(42,48,1516,864).has_point(point):
				continue
		if site.get("outer",false):
			point = preload("res://scripts/atlas.gd").BOUNDS.position+Vector2(50,50)+Vector2(rng.randf(),rng.randf())*(preload("res://scripts/atlas.gd").BOUNDS.size-Vector2(100,100))
			if Rect2(0,0,1600,960).has_point(point):
				continue
		if site.has("radius") and preload("res://scripts/atlas.gd").travel_lane(point):
			continue
		if _clear(field,point,buildings,site.id=="vine"):
			site.pos = point
			return true
	return false

func _clear(field: Node2D, point: Vector2, buildings: Array,grass := false) -> bool:
	if point.distance_to(field.Gourmet.BOOK)<110:
		return false
	for cut in preload("res://scripts/world_layout.gd").data.CLEAR:
		if point.distance_to(cut[0])<=cut[1]:
			return false
	if field.get_parent().highlands.reserved_for_layout(point):
		return false
	if field.get_node("../Wilderness").near_den(point,80) or field.get_node("../Waters").reserved(point,50):
		return false
	for plant in field.get_node("../Garden").plants:
		if point.distance_to(plant.position)<52:
			return false
	for pos in buildings:
		if point.distance_to(pos) < field.building_clearance:
			return false
	if point.distance_to(field.player.position) < 80:
		return false
	for actor in field.get_node("../Combat").enemies+field.get_node("../Garden").allies:
		if point.distance_to(actor.position) < 80:
			return false
	for other in field.sites.values():
		if other.pos == Vector2.INF:
			continue
		var gap: Vector2 = point-other.pos
		if gap.length() < (46 if grass and other.id=="vine" else 76):
			return false
		if other.id == "wood" and other.has("radius") and absf(gap.x)<82 and gap.y<0 and gap.y > -142:
			return false
	for drop in field.drops.values():
		if point.distance_to(drop.pos) < 48:
			return false
	return true
