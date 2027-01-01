extends Node2D

signal materials_changed
signal recipe_found(output: String, title: String)
signal recipes_opened(station: String)
signal processed(kind: String)
signal collected(id: String, count: int, fresh: bool, recipes: PackedStringArray)
signal struck(key: String)
signal site_changed(key: String)

const Crafting = preload("res://scripts/crafting.gd")
const Pack = preload("res://scripts/pack.gd")
const Item = preload("res://scripts/item.gd")
const PLANTS := {
	"berries": preload("res://assets/berry_bush.png"),
	"vine": preload("res://assets/bramble.png")
}
const Icons = preload("res://scripts/icons.gd")
@export var reach := 74.0
@export var lifetime := 180.0
@export_range(1,30) var loose_regrow_days := 1
@export var strike_delay := 0.32
var chest_position := Vector2.INF
@onready var session := $"../Session"
@onready var player: CharacterBody2D = $"../Player"
@onready var bag: Pack = session.state.bag
var armor := 0.0
var legacy_chest := Pack.new(Pack.STORAGE)
var storage := {}
var chest: Pack = legacy_chest
var opened_chest := ""
const USE_TIME := 1.0
const Gourmet = preload("res://scripts/gourmet.gd")
var use_duration := USE_TIME
const RELOAD_TIME := 1.5
var use_left := 0.0
var reload_recipe: Resource
var using_stack := {}
var selected := 0:
	set(value):
		if value!=selected:
			cancel_use()
		selected = value
@export var storage_reach := 145.0
@export var station_reach := 88.0
var ruin_position: Vector2 = preload("res://scripts/world_layout.gd").data["LAB"][0]
var core_taken := false
var planted_once := false
var box_tip := 0.0
var summoned_once := false
var read_items := {}

func guiding() -> bool:
	return not summoned_once and not preload("res://scripts/preferences.gd").skip
var materials := {}
var learned := {}
var bench_position: Vector2:
	get: return nearest_station("bench_kit")
var lab_position: Vector2:
	get: return nearest_station("lab_kit")
var guide := preload("res://scripts/field_guide.gd").new()
var crafting := Crafting.new()
var crafting_open := false
var active_station := ""
var opened := false
var storing := false
var cooldown := 0.0
var notice := ""
var notice_left := 0.0
var next_drop := 1
var drops: Dictionary = {}
var sites: Dictionary = {}
var chunks := preload("res://scripts/world_chunks.gd").new()
var pending_growth := {}

static func site_radius(site: Dictionary) -> float:
	match site.id:
		"berries": return 19.0
		"vine": return 6.0
	return site.get("radius",0.0)

func local_sites(p: Vector2,radius: float) -> Array:
	if not chunks.indexed:
		return sites.keys()
	return chunks.keys(chunks.area(Rect2(p,Vector2.ZERO).grow(radius)))

func track_site(key: String) -> void:
	var site: Dictionary = sites[key]
	if site.wait>0:
		pending_growth[key] = true
	else:
		pending_growth.erase(key)
	if chunks.indexed:
		chunks.update(key,site.pos)

func view_sites() -> Array:
	if get_parent().editing or chunks.view.size==Vector2i.ZERO:
		return sites.keys()
	return chunks.visible_keys

@export var building_clearance := 200.0
@export var layout_seed := 0
var scatter := preload("res://scripts/resource_scatter.gd").new()

func _ready() -> void:
	site_changed.connect(track_site)
	discover()
	# Keep the vine identifier for existing saves, map edits and network sites.
	for id in ["berries","vine","flint","stick"]:
		for i in (6 if id in ["flint","stick"] else 3):
			sites[id+str(i)] = {"loose":id in ["flint","stick"],"starter":i==0 and id!="berries","id":id,"pos":Vector2.INF,"hits":0,"wait":0.0}
	sites["branch"] = {"id":"stick","pos":Vector2.INF,"hits":0,"wait":0.0,"loose":true}
	sites["pebble"] = {"id":"stone","pos":Vector2.INF,"hits":0,"wait":0.0,"loose":true}
	for i in range(3,9):
		sites["vine"+str(i)] = sites["vine"+str(i%3)].duplicate()

func scatter_resources() -> void:
	if layout_seed != 0:
		scatter.rng.seed = layout_seed
	else:
		scatter.rng.randomize()
	for site in sites.values():
		if not site.get("fixed",false) and not site.get("outer",false):
			site.pos = Vector2.INF
	for key in sites:
		var site: Dictionary = sites[key]
		if site.get("fixed",false) or site.get("outer",false):
			continue
		site.wait = 0.0 if scatter.place(self,key) else 1.0
		site_changed.emit(key)
	queue_redraw()

func tell(text: String) -> void:
	notice = text
	notice_left = 1.6

func nearby(records: Dictionary) -> String:
	var best := ""
	var distance := reach
	for key in (local_sites(player.position,reach) if is_same(records,sites) else records.keys()):
		var entry: Dictionary = records[key]
		if not available(entry):
			continue
		var d := player.position.distance_to(entry.pos)
		if d <= distance and (entry.get("wait",0) <= 0 or (stump(entry) and bag.slots[selected].get("id")=="axe")):
			best = key
			distance = d
	return best

func nearest_station(kind: String,base := Vector2.INF) -> Vector2:
	var nearest := base
	for plant in $"../Garden".plants:
		if plant.kind==kind and player.position.distance_squared_to(plant.footprint())<player.position.distance_squared_to(nearest):
			nearest = plant.footprint()
	return nearest

func station_distance(kind: String,base: Vector2) -> float:
	return player.position.distance_to(nearest_station(kind,base))

func register_storage(key: String) -> void:
	if not storage.has(key):
		if key.begins_with(Pack.BOX_PREFIX):
			storage[key] = Pack.new(Pack.BOX_SIZE,true)
			return
		storage[key] = legacy_chest
		legacy_chest = Pack.new(Pack.STORAGE)

func storage_snapshot() -> Dictionary:
	var result := {}
	for key in storage:
		var box: Pack = storage[key]
		if box.slots.any(func(s): return not s.is_empty()):
			result[key] = box.snapshot()
	return result

func take_storage(key: String) -> Array:
	if storing and opened_chest==key:
		_menu("")
	var box: Pack = storage.get(key)
	if box==null:
		return []
	storage.erase(key)
	if chest==box:
		chest = legacy_chest
	var contents := box.snapshot()
	box.slots.clear()
	return contents

func spill(contents: Array, point: Vector2) -> void:
	var index := 0
	for stack in contents:
		if stack.is_empty():
			continue
		var offset := Vector2.RIGHT.rotated(index*2.4)*minf(54,12*sqrt(index+1))
		var target := point+offset
		spawn_drop(stack,point if Pack.Atlas.flooded(target) else target)
		index += 1

func reserve(lookup := false,requested_key := "") -> Pack:
	var nearest := storage_reach
	var key := ""
	for plant in $"../Garden".plants:
		if plant.kind not in Pack.Atlas.CONTAINERS:
			continue
		if requested_key!="" and plant.chest_id!=requested_key:
			continue
		var distance := player.position.distance_to(plant.position)
		if storing and plant.chest_id!=opened_chest:
			continue
		if distance<nearest or (distance==nearest and key==""):
			nearest = distance
			key = plant.chest_id
	if key=="":
		return null
	if not lookup and network()!=null:
		if guest() and network().editing_key!=key:
			return null
		if not guest() and network().editors.has(key):
			return null
	register_storage(key)
	chest = storage[key]
	return chest

func stations() -> Array[String]:
	var result: Array[String] = []
	if player.position.distance_to(bench_position) <= station_reach:
		result.append("Workbench")
	if player.position.distance_to(lab_position) <= station_reach:
		result.append("Deconstructor")
	return result

func discover(pickup_recipes: PackedStringArray = [], picking := false) -> void:
	var current := {}
	for container in [bag,reserve()]:
		if container == null:
			continue
		for slot in container.slots:
			if not slot.is_empty():
				current[slot.id] = current.get(slot.id,0)+slot.count
				crafting.discovered[slot.id] = true
	if current == materials:
		return
	materials = current
	crafting.gourmet.observe(crafting.discovered)
	for recipe in Crafting.RECIPES:
		if recipe.refill or learned.has(recipe.id) or not crafting.unlocked(recipe):
			continue
		learned[recipe.id] = true
		if picking:
			pickup_recipes.append(recipe.title)
		else:
			recipe_found.emit(recipe.output,recipe.title)
	materials_changed.emit()

func update_guide() -> void:
	guide.refresh($"../Garden")

func guided_lock(index: int) -> bool:
	return guiding() and index!=guide.recipe_index and not (planted_once and Crafting.RECIPES[index].output=="plant_box")

func craft(index: int, commit := true) -> String:
	if index < 0 or index >= Crafting.RECIPES.size() or get_tree().paused or session.state.health <= 0:
		return "Unavailable"
	discover()
	if commit:
		update_guide()
	if guided_lock(index):
		return "Locked during this guide step"
	var recipe: Crafting.Recipe = Crafting.RECIPES[index]
	var result := crafting.transact(recipe,bag,reserve(),stations(),selected,commit)
	if commit and result.is_empty():
		if recipe.output=="compass":
			learned.bloom_crafted = true
		discover()
		update_guide()
		if recipe.deconstruct:
			processed.emit("boil")
		elif recipe.station == "Workbench":
			processed.emit("saw")
	return result

func closest_building(include_world := false) -> String:
	var best := ""
	var distance := INF
	for kind in Pack.Atlas.CONTAINERS:
		var gap := station_distance(kind,chest_position if kind=="chest_kit" else Vector2.INF)
		if gap<=reach and gap<distance:
			best = Pack.Atlas.KITS[kind]
			distance = gap
	for station in stations():
		var point := bench_position if station == "Workbench" else lab_position
		var candidate := player.position.distance_to(point)
		if candidate < distance:
			best = station
			distance = candidate
	if include_world:
		var fire_range: float = player.position.distance_to(session.fire_point())
		if fire_range<=session.state.tuning.reach and fire_range<distance:
			if bag.slots[selected].get("id","") in Pack.ROAST and session.fire_fuel()>0:
				best = "Cook meat"
				distance = fire_range
			elif session.state.wood>0 and session.fire_fuel()<session.state.tuning.capacity:
				best = "Stoke fire"
				distance = fire_range
	var kitchen := nearest_station("kitchen_kit")
	var range_to_pot := player.position.distance_to(kitchen)
	if range_to_pot<=station_reach and range_to_pot<distance:
		best = "Cooking Station"
		distance = range_to_pot
	var door := nearest_station("door_kit")
	var door_range := player.position.distance_to(door)
	if include_world and door_range<=station_reach and door_range<distance:
		best = "Door"
		distance = door_range
	var book_range: float = crafting.gourmet.quest_distance(player.position)
	if book_range<=station_reach and book_range<distance:
		best = Gourmet.COOKS
		distance = book_range
	var ruin_range := player.position.distance_to(ruin_position)
	if not core_taken and ruin_range<=station_reach and ruin_range<distance:
		best = "Recover core"
		distance = ruin_range
	if $"../Wilderness".nearby_vault(minf(distance,reach))>=0:
		return "Treasure"
	return best

func interaction_point(target: String) -> Vector2:
	match target:
		"Door": return nearest_station("door_kit")
		"Cooking Station": return nearest_station("kitchen_kit")
		Gourmet.COOKS: return Gourmet.BOOK
		"Workbench": return bench_position
		"Deconstructor": return lab_position
		"Plant Box": return nearest_station("plant_box")
		"Chest": return nearest_station("chest_kit",chest_position)
		"Recover core": return ruin_position
		"Stoke fire","Cook meat": return session.fire_point()
		"Treasure":
			var vault: int = $"../Wilderness".nearby_vault(reach)
			if vault>=0:
				return Pack.Atlas.VAULTS[vault]
	return Vector2.INF

func _menu(target: String,granted := false,requested_key := "") -> void:
	if target=="Plant Box":
		target = "Chest"
	if network()!=null and not granted:
		if guest():
			network().pending_menu = ""
			network().flush_box(true)
		if target in ["Chest","Craft","Workbench","Deconstructor"] and reserve(true,requested_key)!=null:
			if not network().open_storage(storage.find_key(chest),target):
				return
	active_station = target if target in ["Workbench","Deconstructor"] else ""
	storing = false
	opened_chest = ""
	if target=="Chest" and reserve(false,requested_key)!=null:
		opened_chest = storage.find_key(chest)
		storing = true
	crafting_open = target == "Craft" or active_station != ""
	opened = target != ""
	if crafting_open:
		discover()
		recipes_opened.emit(active_station)

func near_chest() -> bool:
	if storing:
		for plant in $"../Garden".plants:
			if plant.kind in Pack.Atlas.CONTAINERS and plant.chest_id==opened_chest:
				return plant.position.distance_to(player.position)<=reach
		return false
	return minf(station_distance("chest_kit",chest_position),station_distance("plant_box",Vector2.INF)) <= reach

func world_seconds() -> float:
	var life = session.state
	var cycle: float = life.tuning.cycle_seconds
	return (life.day-1)*cycle+life.elapsed+(cycle-life.duration() if life.night else 0.0)

func pet_recovery(stack: Dictionary) -> int:
	if not stack.has("pet_ready_at"):
		return 0
	if stack.pet_ready_at==0.0:
		return ceili(session.state.tuning.cycle_seconds)
	return maxi(0,ceili(stack.pet_ready_at-world_seconds()-0.000001))

func recovery_text(seconds: int) -> String:
	return "%d:%02d left" % [floori(seconds/60.0),seconds%60]

func collect(stack: Dictionary) -> bool:
	# Stamp a copy so a failed pickup leaves the ground item unstarted.
	if stack.get("pet_ready_at",-1.0)==0.0:
		stack = stack.duplicate(true)
		stack.pet_ready_at = world_seconds()+session.state.tuning.cycle_seconds
	if not bag.insert(stack):
		tell("Pack full")
		return false
	var fresh := not crafting.discovered.has(stack.id)
	var recipes := PackedStringArray()
	discover(recipes,true)
	collected.emit(stack.id,stack.count,fresh,recipes)
	return true

func available(entry: Dictionary) -> bool:
	return not entry.has("remaining") or network()==null or network().eligible(entry,network().username)

func pickup(key: String) -> bool:
	if not drops.has(key) or not available(drops[key]) or player.position.distance_to(drops[key].pos) > reach:
		return false
	if guest():
		network().request("loot",key)
		return true
	if not collect(drops[key].item):
		return false
	if network()==null or network().claim(drops[key],network().username):
		drops.erase(key)
	queue_redraw()
	return true

func drop(whole: bool) -> void:
	var slot := bag.slots[selected]
	if slot.is_empty():
		return
	spawn_drop(bag.take(selected,slot.count if whole else 1),player.position + player.aim * 22)

func network() -> Node:
	return $"../Combat".coop

func guest() -> bool:
	return network()!=null and not network().host

func spawn_drop(stack: Dictionary, point: Vector2,personal := false) -> void:
	if guest():
		network().request("drop","",point,0.0,stack)
		return
	var key := str(next_drop)
	next_drop += 1
	drops[key] = {"item":stack,
		"pos":point if Pack.Atlas.in_cave(point) else point.clamp(Pack.Atlas.BOUNDS.position+Vector2.ONE*14,Pack.Atlas.BOUNDS.end-Vector2.ONE*14),"wait_life":lifetime}
	if personal and network()!=null:
		drops[key].remaining = network().recipients()
	queue_redraw()

# Only planted output can merge. Personal loot and hand-dropped items stay separate.
func harvest_drop(id: String,point: Vector2) -> void:
	if guest():
		return
	for entry in drops.values():
		if entry.get("harvest",false) and entry.item.id==id and entry.item.count<Pack.CATALOG[id].stack_limit and entry.pos.distance_to(point)<=64:
			entry.item.count += 1
			entry.wait_life = lifetime
			queue_redraw()
			return
	var key := str(next_drop)
	spawn_drop(Pack.make(id),point)
	drops[key].harvest = true

func take_grass(key: String) -> Dictionary:
	var site: Dictionary = sites[key]
	site.hits = 0
	site.wait = Pack.CATALOG.vine.regrow_days * session.state.tuning.cycle_seconds
	struck.emit(key)
	site_changed.emit(key)
	queue_redraw()
	return Pack.make("vine")

func sweep_grass(origin: Vector2,aim: Vector2,weapon: String,peer := 0) -> void:
	if weapon not in Pack.SWORDS or aim.is_zero_approx():
		return
	if guest():
		network().request("cut_grass",weapon,aim)
		return
	var item: Item = Pack.CATALOG[weapon]
	var radius := item.reach+12.0
	var half_arc := deg_to_rad(item.arc_degrees)*0.5
	var ignore: Array[RID] = [get_parent().grass_roots.get_rid()]
	for key in local_sites(origin,radius):
		var site: Dictionary = sites[key]
		if site.id!="vine" or site.wait>0:
			continue
		var delta_pos: Vector2 = site.pos-origin
		if delta_pos.length()>radius or (delta_pos.length()>12 and absf(aim.angle_to(delta_pos))>half_arc):
			continue
		if not $"../Combat".clear_path(origin,site.pos,ignore):
			continue
		var fiber := take_grass(key)
		if peer!=0:
			network().grant.rpc_id(peer,fiber)
		elif not collect(fiber):
			spawn_drop(fiber,site.pos)

func stump(site: Dictionary) -> bool:
	return site.get("id")=="wood" and site.get("wait",0)>0 and site.has("radius") and not site.get("cleared",false)

func clear_stump(key: String) -> void:
	if not sites.has(key) or not stump(sites[key]):
		return
	sites[key].cleared = true
	struck.emit(key)
	site_changed.emit(key)
	queue_redraw()

func gather(key: String) -> void:
	if cooldown > 0 or not sites.has(key):
		return
	var site: Dictionary = sites[key]
	if (site.wait > 0 and not stump(site)) or player.position.distance_to(site.pos) > reach:
		return
	var item: Item = Pack.CATALOG[site.id]
	var held := bag.slots[selected]
	if item.tool != "" and not site.get("loose",false):
		if held.get("id") != item.tool:
			tell("Select " + Pack.CATALOG[item.tool].title)
			return
		if held.durability <= 0:
			wear_tool()
			return
	if stump(site):
		cooldown = strike_delay
		if guest():
			network().request("stump",key)
			struck.emit(key)
		else:
			clear_stump(key)
		wear_tool(true)
		return
	var loose: bool = site.get("loose",false)
	var amount := 1 if loose else item.yield_count
	var last: bool = loose or site.hits + 1 >= item.strikes
	if guest():
		network().request("gather",key)
		cooldown = strike_delay
		if not loose:
			struck.emit(key)
			if item.tool!="":
				wear_tool(true)
		return
	if item.id=="vine":
		cooldown = strike_delay
		if not collect(take_grass(key)):
			spawn_drop(Pack.make("vine"),site.pos)
		return
	if loose and not collect(Pack.make(item.id,amount)):
		return
	if item.tool != "" and not site.get("loose",false):
		wear_tool(true)
	else:
		notice_left = 0.0
	cooldown = strike_delay
	site.hits += 1
	if not loose:
		struck.emit(key)
	if last:
		site.hits = 0
		var days := loose_regrow_days if loose else item.regrow_days
		site.wait = days * session.state.tuning.cycle_seconds
		if loose:
			tell("+%d  %s" % [amount,item.title])
		else:
			var point: Vector2 = site.pos
			if site.has("radius"):
				# Leave the stump or rubble visible while keeping the loot within reach.
				var toward := point.direction_to(player.position)
				point += toward.orthogonal() * 32 + toward * 12
			spawn_drop(Pack.make(item.id,amount),point)
		track_site(key)
		if not loose:
			site_changed.emit(key)
	else:
		chunks.changed[key] = true
	queue_redraw()

func wear_tool(harvesting := false) -> void:
	var stack := bag.slots[selected]
	if harvesting and stack.id in ["axe","pick"]:
		var level := Pack.level(stack)
		Pack.set_xp(stack,stack.get("xp",0)+1)
		if Pack.level(stack)>level:
			tell("%s   •   Level %d   •   %d max durability"%[Pack.CATALOG[stack.id].title,Pack.level(stack),Pack.max_durability(stack)])
			processed.emit("discover")
	stack.durability -= 1
	if stack.durability<=0:
		tell(Pack.CATALOG[stack.id].title+" broke")
		bag.take(selected,1)

func cook(point := Vector2.INF) -> bool:
	var raw: String = bag.slots[selected].get("id","")
	if raw not in Pack.ROAST:
		return false
	return crafting.gourmet.start(self,Pack.ROAST[raw],{raw:1},point)

func unlock_cookbook() -> void:
	if crafting.gourmet.found:
		return
	crafting.gourmet.found = true
	crafting.gourmet.known[Gourmet.SPECIAL] = 1
	crafting.gourmet.observe(crafting.discovered)
	materials.clear()
	discover()
	processed.emit("discover")
	crafting.gourmet.rewarded.emit()
	tell("Cookbook received • Gourmet unlocked • Craft a Cooking Station at the workbench")
	queue_redraw()

func eat(finish := false) -> void:
	if use_left>0 or player.stun_time>0 or session.state.health<=0:
		return
	var slot := bag.slots[selected]
	if slot.is_empty():
		if armor>0:
			var worn := Pack.make("pumpkin_armor")
			worn.durability = ceili(armor)
			bag.slots[selected] = worn
			armor = 0.0
		return
	if slot.id=="raid_lure":
		if not $"../Waves".can_lure(player.position):
			tell("Use at night outdoors • one active lure at a time")
			return
		if guest():
			network().request_lure()
		else:
			bag.take(selected,1)
			$"../Waves".lure(player.position)
		return
	if slot.id=="pumpkin_armor":
		var old := armor
		armor = slot.durability
		bag.take(selected,1)
		if old>0:
			bag.slots[selected] = Pack.make("pumpkin_armor")
			bag.slots[selected].durability = ceili(old)
		tell("Armor equipped")
		return
	var amount: float = Pack.CATALOG[slot.id].nutrition
	var healing: int = Pack.HEAL.get(slot.id,0)
	var state = session.state
	if (amount<=0 or state.hunger>=state.tuning.hunger_max) and (healing<=0 or state.health>=state.life.maximum):
		tell("No effect right now")
		return
	if not finish:
		use_duration = Gourmet.EAT_TIME if slot.id in Gourmet.DISHES else USE_TIME
		use_left = use_duration
		using_stack = slot
		player.dash_left = 0
		return
	state.hunger = minf(state.tuning.hunger_max,state.hunger+amount)
	state.heal(healing)
	processed.emit("eat")
	bag.take(selected,1)

func cancel_use() -> void:
	reload_recipe = null
	use_left = 0
	using_stack = {}

func advance_use(delta: float) -> void:
	if use_left<=0:
		return
	if not is_same(using_stack,bag.slots[selected]) or player.stun_time>0:
		cancel_use()
		return
	use_left = maxf(0,use_left-delta)
	if use_left<0.000001:
		var recipe := reload_recipe
		cancel_use()
		if recipe==null:
			eat(true)
			return
		var slot := bag.slots[selected]
		var cap: int = Pack.CATALOG[slot.id].ammo_capacity
		var material: String = recipe.costs.keys()[0]
		var units: int = mini(cap-slot.ammo,bag.total(material)) if slot.id=="sling" else 1
		if units>0 and slot.ammo<cap and bag.spend(material,recipe.costs[material]*units):
			slot.ammo = mini(cap,slot.ammo+recipe.amount*units)
			tell("Reloaded   %d / %d"%[slot.ammo,cap])

func tick(seconds: float) -> void:
	# Large manual time steps also cover scripted edits to timers.
	for key in (sites.keys() if seconds>=1.0 else pending_growth.keys()):
		var site: Dictionary = sites[key]
		if site.wait > 0:
			site.wait = maxf(0,site.wait-seconds)
			if site.wait == 0:
				if not scatter.regrow(self,key):
					site.wait = 1.0
					continue
				site.erase("cleared")
				site_changed.emit(key)
				queue_redraw()
	for key in drops.keys():
		if drops[key].item.id in ["lab_core","lab_kit"]:
			continue
		drops[key].wait_life -= seconds
		if drops[key].wait_life <= 0:
			drops.erase(key)
			queue_redraw()

# Resolve biome on placement and regrowth, outside the draw loop.
const HABITATS := [
	[preload("res://assets/berry_bush.png"),
	 preload("res://assets/bramble.png"),
	 preload("res://assets/stone0.png"),
	 preload("res://assets/stone1.png"),
	 preload("res://assets/stone2.png")],
	[preload("res://assets/frost_berry_bush.png"),
	 preload("res://assets/frost_bramble.png"),
	 preload("res://assets/frost_stone0.png"),
	 preload("res://assets/frost_stone1.png"),
	 preload("res://assets/frost_stone2.png")],
	[preload("res://assets/cinder_berry_bush.png"),
	 preload("res://assets/cinder_bramble.png"),
	 preload("res://assets/cinder_stone0.png"),
	 preload("res://assets/cinder_stone1.png"),
	 preload("res://assets/cinder_stone2.png")],
	[preload("res://assets/marsh_berry_bush.png"),
	 preload("res://assets/marsh_bramble.png"),
	 preload("res://assets/marsh_stone0.png"),
	 preload("res://assets/marsh_stone1.png"),
	 preload("res://assets/marsh_stone2.png")]
]
var site_art := {}

func refresh_art(key: String) -> void:
	var site: Dictionary = sites[key]
	if not site.pos.is_finite() or site.get("loose",false):
		return
	if site.id in PLANTS:
		site_art[key] = HABITATS[scatter.region(site.pos)][0 if site.id=="berries" else 1]

# A short impulse bends the blades away from passing feet. The root stays put.
var grass_sway := {}
var last_steps := {}

func brush_grass(body: CharacterBody2D) -> void:
	var p := body.position
	var step: Vector2 = p-last_steps.get(body.get_instance_id(),p)
	last_steps[body.get_instance_id()] = p
	if step.is_zero_approx() or step.length_squared()>64*64:
		return
	for key in local_sites(p,36):
		var site: Dictionary = sites[key]
		if site.id!="vine" or site.wait>0:
			continue
		var gap: Vector2 = site.pos-p
		if gap.length_squared()>=36*36:
			continue
		var side := signf(gap.x) if absf(gap.x)>4 else signf(step.x)
		if side==0:
			side = 1.0
		grass_sway[key] = Vector2(side*(1.0-smoothstep(16,36,gap.length())),0)

func update_grass(delta: float) -> void:
	if session.state.health>0:
		brush_grass(player)
	var net := network()
	if net!=null:
		for body in net.live_players():
			if body!=player and chunks.covers(body.position):
				brush_grass(body)
	if grass_sway.is_empty():
		return
	queue_redraw()
	for key in grass_sway.keys():
		grass_sway[key].y += delta
		if grass_sway[key].y>=0.46 or not sites.has(key) or sites[key].wait>0:
			grass_sway.erase(key)

func _physics_process(delta: float) -> void:
	if DisplayServer.get_name()!="headless":
		update_grass(delta)
	box_tip = maxf(0,box_tip-delta)
	advance_use(delta)
	crafting.gourmet.advance(self,delta)
	if not guest():
		tick(delta * session.speed)
	discover()
	notice_left -= delta
	cooldown = maxf(0,cooldown-delta)
	if (storing and not near_chest()) or session.state.exposure > 0 or (active_station != "" and not stations().has(active_station)):
		_menu("")

func collection_site(drop_key: String) -> String:
	if drop_key!="" and drops[drop_key].get("harvest",false):
		return ""
	var site_key := ""
	var distance: float = player.position.distance_to(drops[drop_key].pos) if drop_key!="" else reach
	for key in local_sites(player.position,reach):
		var site: Dictionary = sites[key]
		var gap := player.position.distance_to(site.pos)
		if (site.wait<=0 or stump(site)) and gap<=distance and (site.get("loose",false) or Pack.CATALOG[site.id].tool in ["",bag.slots[selected].get("id","")]):
			distance = gap
			site_key = key
	return site_key

func interaction_title() -> String:
	var target := closest_building(true)
	match target:
		"Cook meat": return "Cook"
		"Stoke fire": return "Stoke"
		"Recover core": return "Gather"
		Gourmet.COOKS: return "Talk"
	if target!="":
		if target=="Door":
			var door = $"../Garden".building_at(interaction_point(target))
			if door and door.fuel>0:
				return "Close"
		return "Open"
	var key := collection_site(nearby(drops))
	if key!="" and sites[key].id in ["wood","stone"] and not sites[key].get("loose",false):
		return "Break"
	return "Gather"

func collect_nearest() -> void:
	var drop_key := nearby(drops)
	if drop_key!="" and drops[drop_key].get("harvest",false):
		for key in drops.keys():
			if drops[key].get("harvest",false):
				pickup(key)
		return
	var site_key := collection_site(drop_key)
	if site_key!="":
		gather(site_key)
	elif drop_key!="":
		pickup(drop_key)

func craft_menu() -> void:
	_menu("" if crafting_open else "Workbench" if stations().has("Workbench") else "Craft")

func _unhandled_input(event: InputEvent) -> void:
	if session.state.health<=0 or $"../Overlay/Guide".page!=0:
		return
	if not event.is_pressed() or event.is_echo():
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			selected = posmod(selected-1,Pack.BAR)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			selected = (selected+1)%Pack.BAR
		return
	if not event is InputEventKey:
		return
	var key: int = event.physical_keycode if event.physical_keycode else event.keycode
	if key >= KEY_1 and key <= KEY_8:
		selected = key-KEY_1
	elif key == KEY_F:
		interact_nearby()
	elif key == KEY_C:
		craft_menu()
	elif key == KEY_E or key == KEY_TAB:
		_menu("" if opened and not crafting_open else "Pack")
	elif key == KEY_ESCAPE:
		_menu("")
	elif crafting_open:
		return
	elif key == KEY_Q:
		drop(event.shift_pressed)
	elif key == KEY_X:
		eat()
	elif key == KEY_R:
		reload_or_repair()

func interact_nearby() -> void:
	if network()!=null and network().helping():
		return
	if not opened:
		var combat := $"../Combat"
		if combat.halls.travel(combat):
			return
		var progress = combat.trials.progress
		if progress.landing(player.position)>=0 and progress.state.has(24):
			if not progress.ferry(player):
				tell("Landing blocked")
			return
		if guest():
			var camp: int = combat.trials.progress.near(player.position)
			if camp>=0 and not combat.trials.progress.state.has(20+camp):
				network().request("camp")
				return
		elif combat.trials.progress.search(combat):
			return
	if not opened and guest() and $"../Combat".trials.drops.any(func(entry): return available(entry) and player.position.distance_to(entry.point)<=95):
		network().request("augment")
		return
	if not opened and not guest() and $"../Combat".trials.pickup(player.position):
		processed.emit("discover")
		tell("Augment collected   •   Press Y")
		return
	var target := closest_building(true)
	interact(target,interaction_point(target))

func reload_or_repair() -> void:
	if use_left>0 or player.stun_time>0:
		return
	var slot := bag.slots[selected]
	if not slot.is_empty() and Pack.CATALOG[slot.id].ammo_capacity>0:
		for recipe in Crafting.RECIPES:
			if recipe.refill and recipe.output==slot.id:
				var material: String = recipe.costs.keys()[0]
				var cap: int = Pack.CATALOG[slot.id].ammo_capacity
				if slot.ammo>=cap:
					tell("Already full")
				elif bag.total(material)>=recipe.costs[material]:
					using_stack = slot
					reload_recipe = recipe
					use_left = RELOAD_TIME
					player.dash_left = 0
				else:
					tell("Need "+Pack.CATALOG[material].title)
				return
	else:
		tell("Tool repaired" if bag.repair(selected) else bag.repair_hint(selected))

func interact(target: String,point: Vector2,box_key := "") -> void:
	if target=="Door":
		$"../Garden".toggle_door(point)
	elif target==Gourmet.COOKS:
		crafting.gourmet.talk(self)
	elif target=="Cooking Station":
		_menu("")
		var ui := $"../Overlay/Guide"
		ui.book.start(self)
		ui.book.tab = 3
		ui.show_page(7)
	elif target=="Cook meat":
		cook(point)
	elif target=="Stoke fire":
		if session.stoke(point):
			if guest():
				network().request("fire","",point)
			processed.emit("fire")
	elif target == "Treasure":
		if guest():
			network().request("vault")
		else:
			$"../Wilderness".open_vault()
	elif target == "Recover core":
		recover_core()
	elif target != "":
		var same := target == active_station or (target in ["Chest","Plant Box"] and storing)
		_menu("" if same else target,false,box_key)
	elif not opened:
		collect_nearest()

func recover_core() -> void:
	if core_taken or player.position.distance_to(ruin_position)>station_reach:
		return
	if collect(Pack.make("lab_core")):
		core_taken = true
		$"../RuinedLab".queue_redraw()

func clicked_resource(point: Vector2) -> bool:
	if opened:
		return false
	for key in drops:
		if not available(drops[key]):
			continue
		if point.distance_to(drops[key].pos + Vector2(0,-5)) <= 20:
			player.get_node("Desktop").approach(drops[key].pos,reach,pickup.bind(key))
			return true
	var best := ""
	var nearest := INF
	for key in local_sites(point,150):
		var site: Dictionary = sites[key]
		if site.wait > 0 and not stump(site):
			continue
		var delta_pos: Vector2 = point-site.pos
		var hit := delta_pos.length() <= 18
		if stump(site):
			hit = Rect2(-19,-13,38,27).has_point(delta_pos)
		elif site.get("fixed",false):
			hit = Rect2(-15,-64,30,78).has_point(delta_pos) or ((delta_pos + Vector2(0,82))/Vector2(62,56)).length()<=1
		elif not site.get("loose",false):
			hit = ((delta_pos + Vector2(0,10))/Vector2(32,25)).length()<=1
		if hit and delta_pos.length() < nearest:
			nearest = delta_pos.length()
			best = key
	if best == "":
		return false
	player.get_node("Desktop").approach(sites[best].pos,reach,gather.bind(best))
	return true

func snapshot() -> Dictionary:
	return {"gourmet":crafting.gourmet.snapshot(),"wilting":$"../Garden".wilting.duplicate(true),"read_items":read_items.duplicate(),"planted_once":planted_once,"summoned_once":summoned_once,"armor":armor,"core_taken":core_taken,"learned":learned.duplicate(),"bridges":$"../Waters".opened.duplicate(),"bosses":$"../Waters".trophies.duplicate(),"party":$"../Garden".party_snapshot(),"garden":$"../Garden".snapshot(),"scatter_state":scatter.rng.state,"discovery":crafting.discovered.duplicate(),"sites":sites.duplicate(true),"drops":drops.duplicate(true),"next":next_drop,
		"selected":selected,"chest":legacy_chest.snapshot(),"containers":storage_snapshot(),"cooldown":cooldown}

func restore(data: Dictionary) -> void:
	player.get_node("Desktop").stop_walk()
	grass_sway.clear()
	last_steps.clear()
	crafting.gourmet.pending = ""
	crafting.gourmet.left = 0
	crafting.gourmet.sync(data.get("gourmet",{}))
	read_items = data.get("read_items",{}).duplicate()
	guide.checked.clear()
	cancel_use()
	$"../Garden".restore_party(data.get("party",{}))
	if data.has("bridges"):
		$"../Waters".opened = data.bridges.duplicate()
		$"../Waters".trophies = data.bosses.duplicate()
		$"../Waters".sync()
	if data.has("garden"):
		$"../Garden".restore(data.garden)
	scatter.rng.state = data.scatter_state
	armor = data.get("armor",0.0)
	box_tip = 0
	planted_once = data.get("planted_once",false)
	summoned_once = data.get("summoned_once",false)
	core_taken = data.get("core_taken",false)
	$"../RuinedLab".queue_redraw()
	learned = data.get("learned",{}).duplicate()
	materials.clear()
	crafting.discovered = data.discovery.duplicate()
	var previous := sites
	sites = data.sites.duplicate(true)
	# Older journeys only had three starter clumps.
	for i in range(3,9):
		var key := "vine"+str(i)
		if not sites.has(key):
			sites[key] = previous[key].duplicate()
			sites[key].wait = 0.0 if scatter.place(self,key) else 1.0
	pending_growth.clear()
	chunks.rebuild(sites)
	drops = data.drops.duplicate(true)
	$"../Garden".wilting = data.get("wilting",[]).duplicate(true)
	var previous_boxes := storage
	storage = {}
	legacy_chest.restore_slots(data.chest)
	chest = legacy_chest
	for plant in $"../Garden".plants:
		if plant.kind not in Pack.Atlas.CONTAINERS:
			continue
		var key: String = plant.chest_id
		if plant.kind=="plant_box":
			var planter := Pack.new(Pack.BOX_SIZE,true)
			if data.get("containers",{}).has(key):
				planter.restore_slots(data.containers[key])
			storage[key] = planter
			continue
		var box: Pack = previous_boxes.get(key,Pack.new(Pack.STORAGE))
		if chest==legacy_chest:
			chest = box
			box.restore_slots(legacy_chest.snapshot())
			legacy_chest = Pack.new(Pack.STORAGE)
		else:
			box.restore_slots(Pack.new(Pack.STORAGE).slots)
		if data.get("containers",{}).has(key):
			box.restore_slots(data.containers[key])
		storage[key] = box
	selected = data.selected
	next_drop = data.next
	cooldown = data.cooldown
	for key in sites:
		site_changed.emit(key)
	queue_redraw()

func _draw() -> void:
	for key in view_sites():
		var site: Dictionary = sites[key]
		if site.pos == Vector2.INF:
			continue
		draw_set_transform(site.pos + $"../Effects".shift(key),0,Vector2.ONE)
		
		if site.wait <= 0:
			if not site.has("radius"):
				var wet := Pack.Atlas.wading(site.pos)
				if not wet and site.get("loose",false):
					_shadow()
				elif not wet:
					draw_set_transform(site.pos+Vector2(0,4),0,Vector2(19 if site.id=="vine" else 24,6))
					draw_circle(Vector2.ZERO,1,Color("413a2370"))
					draw_set_transform(site.pos+$"../Effects".shift(key))
				if site.get("loose",false):
					Icons.pickup(self,site.id,wet)
				else:
					var texture: Texture2D = site_art.get(key,PLANTS[site.id])
					var rect := Rect2(-32,-38,64,52)
					var variant := hash(key)
					var height := 46+4*(variant%4)
					if site.id=="vine":
						rect = Rect2(-32,12-height,64,height)
						var bend := 0.0
						if grass_sway.has(key):
							var sway: Vector2 = grass_sway[key]
							bend = sway.x*0.26*cos(sway.y*16)*pow(1.0-sway.y/0.46,2)
						draw_set_transform(site.pos+$"../Effects".shift(key),bend,Vector2(-1 if variant&4 else 1,1))
					if wet:
						Pack.Atlas.wet_sprite(self,texture,rect,Rect2(Vector2.ZERO,texture.get_size()))
					else:
						draw_texture_rect(texture,rect,false)
					draw_set_transform(site.pos+$"../Effects".shift(key))
				if wet:
					Pack.Atlas.waterline(self,12 if site.get("loose",false) else 20)
			for i in site.hits:
				draw_rect(Rect2(-9+i*7,-21,5,3),Color("ffe199"))
	for entry in drops.values():
		if not available(entry):
			continue
		if entry.get("harvest",false):
			draw_set_transform(entry.pos+Vector2(0,-5))
			Icons.pickup(self,entry.item.id,Pack.Atlas.wading(entry.pos))
			if entry.item.count>1:
				draw_set_transform(entry.pos)
				preload("res://scripts/hud_art.gd").label(self,Vector2(9,1),str(entry.item.count),Color("ffedaf"),10)
			continue
		draw_set_transform(entry.pos + Vector2(0,-5))
		var wet := Pack.Atlas.wading(entry.pos)
		if not wet:
			_shadow()
		Icons.pickup(self,entry.item.id,wet)


func _shadow() -> void:
	draw_rect(Rect2(-6,5,12,3),Color("45422455"))
	for side in [-1,1]:
		draw_rect(Rect2(6 if side == 1 else -8,6,2,1),Color("45422455"))
