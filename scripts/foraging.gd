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
var chest := Pack.new(Pack.STORAGE)
const USE_TIME := 1.0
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
	for id in ["berries","vine","flint","stick"]:
		for i in (6 if id in ["flint","stick"] else 3):
			sites[id+str(i)] = {"loose":id in ["flint","stick"],"starter":i==0 and id!="berries","id":id,"pos":Vector2.INF,"hits":0,"wait":0.0}
	sites["branch"] = {"id":"stick","pos":Vector2.INF,"hits":0,"wait":0.0,"loose":true}
	sites["pebble"] = {"id":"stone","pos":Vector2.INF,"hits":0,"wait":0.0,"loose":true}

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
		var d := player.position.distance_to(entry.pos)
		if d <= distance and entry.get("wait",0) <= 0:
			best = key
			distance = d
	return best

func nearest_station(kind: String,base := Vector2.INF) -> Vector2:
	var nearest := base
	for plant in $"../Garden".plants:
		if plant.kind==kind and player.position.distance_squared_to(plant.position)<player.position.distance_squared_to(nearest):
			nearest = plant.position
	return nearest

func station_distance(kind: String,base: Vector2) -> float:
	return player.position.distance_to(nearest_station(kind,base))

func reserve() -> Pack:
	return chest if station_distance("chest_kit",chest_position) <= storage_reach else null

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
	return guiding() and index!=guide.recipe_index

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
		discover()
		update_guide()
		if recipe.deconstruct:
			processed.emit("boil")
		elif recipe.station == "Workbench":
			processed.emit("saw")
	return result

func closest_building(include_world := false) -> String:
	var best := "Chest" if near_chest() else ""
	var distance := station_distance("chest_kit",chest_position) if best != "" else INF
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
	var ruin_range := player.position.distance_to(ruin_position)
	if not core_taken and ruin_range<=station_reach and ruin_range<distance:
		best = "Recover core"
		distance = ruin_range
	if $"../Wilderness".nearby_vault(minf(distance,reach))>=0:
		return "Treasure"
	return best

func interaction_point(target: String) -> Vector2:
	match target:
		"Workbench": return bench_position
		"Deconstructor": return lab_position
		"Chest": return nearest_station("chest_kit",chest_position)
		"Recover core": return ruin_position
		"Stoke fire","Cook meat": return session.fire_point()
		"Treasure":
			var vault: int = $"../Wilderness".nearby_vault(reach)
			if vault>=0:
				return Pack.Atlas.VAULTS[vault]
	return Vector2.INF

func _menu(target: String) -> void:
	active_station = target if target in ["Workbench","Deconstructor"] else ""
	storing = target == "Chest"
	crafting_open = target == "Craft" or active_station != ""
	opened = target != ""
	if crafting_open:
		discover()
		recipes_opened.emit(active_station)

func near_chest() -> bool:
	return station_distance("chest_kit",chest_position) <= reach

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

func pickup(key: String) -> bool:
	if not drops.has(key) or player.position.distance_to(drops[key].pos) > reach:
		return false
	if guest():
		network().request("loot",key)
		return true
	if not collect(drops[key].item):
		return false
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

func spawn_drop(stack: Dictionary, point: Vector2) -> void:
	if guest():
		network().request("drop","",point,0.0,stack)
		return
	var key := str(next_drop)
	next_drop += 1
	drops[key] = {"item":stack,
		"pos":point if Pack.Atlas.in_cave(point) else point.clamp(Pack.Atlas.BOUNDS.position+Vector2.ONE*14,Pack.Atlas.BOUNDS.end-Vector2.ONE*14),"wait_life":lifetime}
	queue_redraw()

func gather(key: String) -> void:
	if cooldown > 0 or not sites.has(key):
		return
	var site: Dictionary = sites[key]
	if site.wait > 0 or player.position.distance_to(site.pos) > reach:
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

func cook() -> bool:
	var raw: String = bag.slots[selected].get("id","")
	if raw not in Pack.ROAST or player.position.distance_to(session.fire_point())>session.state.tuning.reach or session.fire_fuel()<=0:
		return false
	var before := bag.snapshot()
	bag.take(selected,1)
	var meal := Pack.make(Pack.ROAST[raw])
	if not collect(meal):
		bag.slots.assign(before)
		tell("Make room for cooked meat")
		return false
	$"../Garden".plant_effect.emit("fire",session.fire_point(),Color("ffc765"))
	tell(Pack.CATALOG[meal.id].title+" • +10 HP")
	return true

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
		use_left = USE_TIME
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
		if slot.ammo<cap and bag.spend(material,recipe.costs[material]):
			slot.ammo = mini(cap,slot.ammo+recipe.amount)
			tell("Reloaded   %d / %d"%[slot.ammo,cap])

func tick(seconds: float) -> void:
	# Large manual time steps also cover scripted edits to timers.
	for key in (sites.keys() if seconds>=1.0 else pending_growth.keys()):
		var site: Dictionary = sites[key]
		if site.wait > 0:
			if seconds >= site.wait and site.get("fixed",false) and site.has("radius"):
				var clearance: float = site.radius + player.get_node("Body").shape.radius + 2
				if player.position.distance_to(site.pos) <= clearance or _creature_at(site):
					site.wait = 0.1
					continue
			site.wait = maxf(0,site.wait-seconds)
			if site.wait == 0:
				if not site.get("fixed",false) and not scatter.place(self,key):
					site.wait = 1.0
					continue
				site_changed.emit(key)
				queue_redraw()
	for key in drops.keys():
		if drops[key].item.id in ["lab_core","lab_kit"]:
			continue
		drops[key].wait_life -= seconds
		if drops[key].wait_life <= 0:
			drops.erase(key)
			queue_redraw()

func _creature_at(site: Dictionary) -> bool:
	if network()!=null and network().host:
		for peer in network().roster.values():
			if peer.pos.distance_to(site.pos)<site.radius+22:
				return true
	for ally in $"../Garden".allies:
		if ally.position.distance_to(site.pos)<=site.radius+10:
			return true
	for creature in get_tree().get_nodes_in_group("briars"):
		if creature.get_parent().get_parent() == get_parent() and creature.position.distance_to(site.pos) <= site.radius + creature.get_node("Shape").shape.radius + 2:
			return true
	return false

func _physics_process(delta: float) -> void:
	advance_use(delta)
	if not guest():
		tick(delta * session.speed)
	discover()
	notice_left -= delta
	cooldown = maxf(0,cooldown-delta)
	if (storing and not near_chest()) or session.state.exposure > 0 or (active_station != "" and not stations().has(active_station)):
		_menu("")

func collect_nearest() -> void:
	var drop_key := nearby(drops)
	var site_key := ""
	var distance: float = player.position.distance_to(drops[drop_key].pos) if drop_key!="" else reach
	for key in local_sites(player.position,reach):
		var site: Dictionary = sites[key]
		var gap := player.position.distance_to(site.pos)
		if site.wait<=0 and gap<=distance and (site.get("loose",false) or Pack.CATALOG[site.id].tool in ["",bag.slots[selected].get("id","")]):
			distance = gap
			site_key = key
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
		if not opened and guest() and $"../Combat".trials.drops.any(func(entry): return player.position.distance_to(entry.point)<=95):
			network().request("augment")
			return
		if not opened and not guest() and $"../Combat".trials.pickup(player.position):
			processed.emit("discover")
			tell("Augment collected   •   Press Y")
			return
		var target := closest_building(true)
		if target=="Cook meat":
			cook()
		elif target=="Stoke fire":
			if session.stoke():
				if guest():
					network().request("fire","",session.fire_point())
				processed.emit("fire")
		elif target == "Treasure":
			if guest():
				network().request("vault")
			else:
				$"../Wilderness".open_vault()
		elif target == "Recover core":
			recover_core()
		elif target != "":
			var same := target == active_station or (target == "Chest" and storing)
			_menu("" if same else target)
		elif not opened:
			collect_nearest()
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

func recover_core() -> void:
	if core_taken or player.position.distance_to(ruin_position)>station_reach:
		return
	if collect(Pack.make("lab_core")):
		core_taken = true
		$"../RuinedLab".queue_redraw()

func clicked_resource(point: Vector2) -> bool:
	if opened:
		return false
	if not core_taken and point.distance_to(ruin_position-Vector2(0,26))<30:
		if player.position.distance_to(ruin_position)>station_reach:
			tell("Move closer")
		else:
			recover_core()
		return true
	for key in drops:
		if point.distance_to(drops[key].pos + Vector2(0,-5)) <= 20:
			if player.position.distance_to(drops[key].pos) > reach:
				tell("Move closer")
			else:
				pickup(key)
			return true
	var best := ""
	var nearest := INF
	for key in local_sites(point,150):
		var site: Dictionary = sites[key]
		if site.wait > 0:
			continue
		var delta_pos: Vector2 = point-site.pos
		var hit := delta_pos.length() <= 18
		if site.get("fixed",false):
			hit = Rect2(-15,-64,30,78).has_point(delta_pos) or ((delta_pos + Vector2(0,82))/Vector2(62,56)).length()<=1
		elif not site.get("loose",false):
			hit = ((delta_pos + Vector2(0,10))/Vector2(32,25)).length()<=1
		if hit and delta_pos.length() < nearest:
			nearest = delta_pos.length()
			best = key
	if best == "":
		return false
	if player.position.distance_to(sites[best].pos) > reach:
		tell("Move closer")
	else:
		gather(best)
	return true

func snapshot() -> Dictionary:
	return {"wilting":$"../Garden".wilting.duplicate(true),"read_items":read_items.duplicate(),"planted_once":planted_once,"summoned_once":summoned_once,"armor":armor,"core_taken":core_taken,"learned":learned.duplicate(),"bridges":$"../Waters".opened.duplicate(),"bosses":$"../Waters".trophies.duplicate(),"party":$"../Garden".party_snapshot(),"garden":$"../Garden".snapshot(),"scatter_state":scatter.rng.state,"discovery":crafting.discovered.duplicate(),"sites":sites.duplicate(true),"drops":drops.duplicate(true),"next":next_drop,
		"selected":selected,"chest":chest.snapshot(),"cooldown":cooldown}

func restore(data: Dictionary) -> void:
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
	planted_once = data.get("planted_once",false)
	summoned_once = data.get("summoned_once",false)
	core_taken = data.get("core_taken",false)
	$"../RuinedLab".queue_redraw()
	learned = data.get("learned",{}).duplicate()
	materials.clear()
	crafting.discovered = data.discovery.duplicate()
	sites = data.sites.duplicate(true)
	pending_growth.clear()
	chunks.rebuild(sites)
	drops = data.drops.duplicate(true)
	$"../Garden".wilting = data.get("wilting",[]).duplicate(true)
	chest.restore_slots(data.chest)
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
				_shadow()
				if site.get("loose",false):
					Icons.paint(self,site.id)
				else:
					draw_texture_rect(PLANTS[site.id],Rect2(-32,-38,64,52),false)
			for i in site.hits:
				draw_rect(Rect2(-9+i*7,-21,5,3),Color("ffe199"))
	for entry in drops.values():
		draw_set_transform(entry.pos + Vector2(0,-5))
		_shadow()
		Icons.paint(self,entry.item.id)


func _shadow() -> void:
	draw_rect(Rect2(-10,8,20,6),Color("45422455"))
	for side in [-1,1]:
		draw_rect(Rect2(10 if side == 1 else -14,10,4,2),Color("45422455"))
