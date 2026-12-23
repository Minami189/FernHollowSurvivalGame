extends RefCounted

# World-space keys work on both sides of zero. The host keeps authoritative
# state even when nobody is viewing a chunk.
const SIZE := 640
const HALO := 2
var buckets := {}
var locations := {}
var changed := {}
var view := Rect2i()
var visible_keys := []
var indexed := false

static func cell(point: Vector2) -> Vector2i:
	return Vector2i((point/SIZE).floor())

static func interest(point: Vector2) -> Rect2i:
	return Rect2i(cell(point)-Vector2i.ONE*HALO,Vector2i.ONE*(2*HALO+1))

static func area(rect: Rect2) -> Rect2i:
	var start := cell(rect.position)
	return Rect2i(start,cell(rect.end)-start+Vector2i.ONE)

func keys(bounds: Rect2i) -> Array:
	var result := []
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			var group: Variant = buckets.get(Vector2i(x,y))
			if group!=null:
				result.append_array(group)
	return result

func update(key: String,point: Vector2) -> void:
	changed[key] = true
	var next := cell(point) if point.is_finite() else Vector2i.MAX
	if locations.get(key,Vector2i.MAX)==next:
		return
	if locations.has(key):
		buckets[locations[key]].erase(key)
		locations.erase(key)
	if next!=Vector2i.MAX:
		locations[key] = next
		if not buckets.has(next):
			buckets[next] = []
		buckets[next].append(key)
	view = Rect2i()

func rebuild(sites: Dictionary) -> void:
	buckets.clear()
	locations.clear()
	for key in sites:
		update(key,sites[key].pos)
	changed.clear()
	indexed = true
	view = Rect2i()

func focus(camera: Rect2) -> bool:
	var region := area(camera.grow(170))
	if region==view:
		return false
	view = region
	visible_keys = keys(view)
	return true

func covers(point: Vector2) -> bool:
	return view.has_point(cell(point))
