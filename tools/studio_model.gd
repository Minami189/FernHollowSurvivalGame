extends RefCounted

const Layout = preload("res://scripts/world_layout.gd")
const Atlas = preload("res://scripts/atlas.gd")
const Waters = preload("res://scripts/waters.gd")
const Highlands = preload("res://scripts/highlands.gd")
const LINES := ["TRAILS","RIDGES","DIVIDES"]
const PINS := ["LAB","LAIRS","VAULTS","GROVES","FALLS","OUTSKIRTS"]
const OPTIONAL := ["GROVES","FALLS","OUTSKIRTS","POOLS"]
const NAMES := {"TRAILS":"Trail","RIDGES":"Boulder ridge","DIVIDES":"Biome border","LAB":"Old lab","LAIRS":"Boss arena","VAULTS":"Vault","GROVES":"Grove","FALLS":"Waterfall","OUTSKIRTS":"Den area","POOLS":"Pond","SPANS":"Crossing"}
var data: Dictionary = Layout.data
var saved := data.duplicate(true)
var undo_stack: Array[Dictionary] = []
var redo_stack: Array[Dictionary] = []
var water: Waters
var selection := ""
var group := 0
var index := 0

func _init() -> void:
	refresh()

func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE and is_instance_valid(water):
		water.free()

func refresh() -> void:
	if is_instance_valid(water):
		water.free()
	water = Waters.new()
	water.preview = true
	water.build_banks()

func replace(snapshot: Dictionary) -> void:
	for key in data:
		data[key].assign(snapshot[key].duplicate(true))
	selection = ""
	refresh()

func checkpoint() -> void:
	undo_stack.append(data.duplicate(true))
	if undo_stack.size()>80:
		undo_stack.pop_front()
	redo_stack.clear()

func history(back: bool) -> void:
	var source := undo_stack if back else redo_stack
	if not source.is_empty():
		var target := redo_stack if back else undo_stack
		target.append(data.duplicate(true))
		replace(source.pop_back())

func pick(key: String,i: int,j := 0) -> void:
	selection = key
	group = i
	index = j

func pos() -> Vector2:
	if selection in LINES:
		return data[selection][group][index]
	if selection=="POOLS":
		return Vector2(data.POOLS[group][0],data.POOLS[group][1])
	if selection=="SPANS":
		return Waters.at(group,data.SPANS[group][index])
	return data[selection][group]

func select_at(p: Vector2,r: float,tool: String) -> bool:
	selection = ""
	for key in PINS:
		if tool!="MOVE" and key!=tool:
			continue
		for i in data[key].size():
			var d := p.distance_to(data[key][i])
			if d<r:
				r = d
				pick(key,i)
	if tool in ["MOVE","SPANS"]:
		for i in water.fords.size():
			var d := p.distance_to(water.fords[i])
			if d<r:
				r = d
				pick("SPANS",i)
	if selection!="":
		return true
	for key in LINES:
		if tool!=key and (tool!="MOVE" or key=="DIVIDES"):
			continue
		for i in data[key].size():
			for j in data[key][i].size():
				var d := p.distance_to(data[key][i][j])
				if d<r:
					r = d
					pick(key,i,j)
	if selection=="" and tool in ["MOVE","POOLS"]:
		for i in data.POOLS.size():
			var box: Array = data.POOLS[i]
			var d := (p-Vector2(box[0],box[1]))/Vector2(box[2],box[3])
			if d.length()<=1.06:
				pick("POOLS",i)
	return selection!=""

func insert_bend(key: String,p: Vector2,limit: float) -> bool:
	if key not in LINES:
		return false
	var best := -1
	var j := 0
	for i in data[key].size():
		var line: Array = data[key][i]
		for k in range(1,line.size()):
			var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p,line[k-1],line[k]))
			if d<limit:
				best = i
				j = k
				limit = d
	if best<0:
		return false
	checkpoint()
	var path: Array = data[key][best]
	path.insert(j,path[j-1].lerp(path[j],0.5))
	pick(key,best,j)
	move_to(p)
	return true

func add(key: String,p: Vector2) -> void:
	checkpoint()
	if key=="POOLS":
		data[key].append([int(p.x),int(p.y),180,130])
	elif key in LINES:
		data[key].append([p])
	else:
		data[key].append(p)
	pick(key,data[key].size()-1)

func link(a: Vector2,b: Vector2) -> void:
	for line in data.TRAILS:
		for j in line.size():
			if line[j]==a:
				line[j] = b

func move_to(p: Vector2) -> void:
	var old := pos()
	if selection=="POOLS":
		data.POOLS[group][0] = int(p.x)
		data.POOLS[group][1] = int(p.y)
	elif selection=="SPANS":
		var channel: Array = Waters.CHANNELS[group]
		var t := clampi(roundi(p.y/12)*12,int(channel[0].y)+95,int(channel[-1].y)-95)
		data.SPANS[group][index] = t
		link(old,pos())
	elif selection=="DIVIDES":
		var axis := 0 if group==1 else 1
		var path: Array = data.DIVIDES[group]
		if index in [0,path.size()-1]:
			p[axis] = old[axis]
		else:
			p[axis] = clampf(p[axis],path[index-1][axis]+1,path[index+1][axis]-1)
		path[index] = p
	elif selection=="TRAILS":
		link(old,p)
	elif selection=="RIDGES":
		data.RIDGES[group][index] = p
	else:
		data[selection][group] = p
		var shift := Vector2(0,80) if selection=="LAB" else Vector2.ZERO
		if selection in ["LAIRS","VAULTS","LAB"]:
			link(old+shift,p+shift)

func erase(whole: bool) -> void:
	if selection in OPTIONAL:
		checkpoint()
		data[selection].remove_at(group)
	elif selection in LINES:
		var path: Array = data[selection][group]
		if selection=="DIVIDES" and (whole or index==0 or index==path.size()-1):
			return
		if selection=="TRAILS" and group==0 and (whole or path.size()<=4):
			return
		checkpoint()
		if whole or path.size()<=2:
			data[selection].remove_at(group)
		else:
			path.remove_at(index)
	else:
		return
	selection = ""
	refresh()

func problem() -> String:
	for p in [Vector2(800,480),Vector2(738,480),Vector2(880,440)]:
		if water.touches_water(p,24):
			return "Water covers the starting camp. Use Fill land near 800, 480."
	for key in ["LAIRS","VAULTS","GROVES","LAB"]:
		for i in data[key].size():
			var p: Vector2 = data[key][i]
			var landing: bool = key=="LAIRS" and i==1
			if landing and water.touches_water(p+Vector2.UP*36,20):
				return "Keep the ladder landing clear of ice holes."
			if water.touches_water(p,18 if landing else 38):
				return "%s %d overlaps water or a pit." % [NAMES[key],i+1]
			if key in ["LAIRS","VAULTS"] and Atlas.region(p)!=i:
				return "%s %d is outside its biome." % [NAMES[key],i+1]
	for i in water.fords.size():
		for j in i:
			if absf(water.fords[i].y-water.fords[j].y)<190:
				return "Move the fords farther apart."
		if water.slots.find(i)<0:
			return "Crossing %d needs a clear channel." % (i+1)
	return ""
