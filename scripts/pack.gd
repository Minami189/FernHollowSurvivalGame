extends RefCounted

const Item = preload("res://scripts/item.gd")
const XP := [0,50,150,350,750]

static func level(stack: Dictionary) -> int:
	for i in range(XP.size()-1,0,-1):
		if stack.get("xp",0)>=XP[i]:
			return i
	return 0

static func max_durability(stack: Dictionary) -> int:
	return roundi(CATALOG[stack.id].durability*pow(1.2,level(stack)))

static func set_xp(stack: Dictionary,value: int) -> void:
	var before := max_durability(stack)
	stack.xp = mini(XP.back(),value)
	if stack.durability>0:
		stack.durability += max_durability(stack)-before

const BAR := 8
const CAPACITY := 26
const STORAGE := 30
const BOX_SIZE := 15
const BOX_PREFIX := "plant:"
var extracts_only := false

static func extract(id: String) -> bool:
	for plant in Atlas.FLORA.values():
		if plant[1]==id:
			return true
	return false

func accepts(stack: Dictionary) -> bool:
	return not extracts_only or stack.is_empty() or (stack.get("id") is String and extract(stack.id))
const Atlas = preload("res://scripts/atlas.gd")
static var CATALOG := {
	"post": preload("res://data/post.tres"),
	"cord": preload("res://data/cord.tres"),
	"ration": preload("res://data/ration.tres"),
	"melon": preload("res://data/melon.tres"),
	"pumpkin": preload("res://data/pumpkin.tres"),
	"light_plant": preload("res://data/light_plant.tres"),
	"pulp": preload("res://data/pulp.tres"),
	"shell": preload("res://data/shell.tres"),
	"glow": preload("res://data/glow.tres"),
	"core": preload("res://data/core.tres"),
	"caster": preload("res://data/caster.tres"),
	"thorn": preload("res://data/thorn.tres"),
	"husk": preload("res://data/husk.tres"),
	"axe": preload("res://data/axe.tres"),
	"pick": preload("res://data/pick.tres"),
	"wood": preload("res://data/wood.tres"),
	"stone": preload("res://data/stone.tres"),
	"stick": preload("res://data/stick.tres"),
	"flint": preload("res://data/flint.tres"),
	"vine": preload("res://data/vine.tres"),
	"berries": preload("res://data/berries.tres"),
}
static func register(id: String,title: String) -> void:
	if not CATALOG.has(id):
		var item := Item.new()
		item.id = id
		item.title = title
		item.stack_limit = 12
		CATALOG[id] = item

const Gourmet = preload("res://scripts/gourmet.gd")
const ROAST := {"crab_meat":"roast_crab","chicken_meat":"roast_chicken","boar_meat":"roast_boar"}
static var HEAL := {"roast_crab":7,"roast_chicken":2,"roast_boar":5,"patch":25,"tonic":45}
const WEARING_BLADES := ["sword","thorn","pike","ice_sabre"]
const SWORDS := ["sword","thorn","ice_sabre"]
const WEAPONS := {
	"sword":[8,1.25,98,114,0],"seed_shot":[9,0.25,335,0,50],
	"pike":[12,1.1,170,0,0],"ice_sabre":[16,0.75,112,125,0],"flare_gun":[10,0.5,178,54,50],
	"thornburst":[6,1.35,185,0,2],
	"sling":[8,1.25,350,0,8],"splinter":[7,1.65,255,0,5],"ice_blaster":[10,0.65,475,0,8]
}

static func _static_init() -> void:
	register("watch_bell","Dusk Bell")
	register("raid_lure","Hollow Lure")
	register("light_wire","Light Wire")
	CATALOG.light_wire.stack_limit = 32
	register("compass","Bloom Compass")
	CATALOG.compass.stack_limit = 1
	register("wrap","Woolleaf Wrap")
	CATALOG.wrap.stack_limit = 1
	register("lab_core","Deconstructor Core")
	for id in Atlas.HYBRIDS:
		register(Atlas.hybrid(id),Atlas.HYBRIDS[id].title)
	for id in Atlas.FLORA:
		var info: Array = Atlas.FLORA[id]
		register(id,info[0])
		register(info[1],info[1].capitalize())
		register(Atlas.hybrid(id),info[4])
	for info in Atlas.FAUNA.values():
		register(info[1],info[1].capitalize())
		if info[2]!="":
			register(info[2],info[2].capitalize())
	for id in ["patch","tonic","pumpkin_armor","roast_chicken","roast_boar"]+WEAPONS.keys():
		register(id,id.capitalize())
	register("frost_cell","Frost Cell")
	CATALOG.flare_gun.title = "Flamethrower"
	CATALOG.patch.title = "Healing Patch"
	CATALOG.tonic.title = "Bloodroot Tonic"
	CATALOG.pumpkin_armor.stack_limit = 1
	CATALOG.pumpkin_armor.durability = 120
	register("roast_crab","Cooked Crab")
	CATALOG.crab_meat.title = "Crab"
	CATALOG.vine.nutrition = 5
	for id in ROAST:
		CATALOG[id].nutrition = 30 if id=="boar_meat" else 20
		CATALOG[ROAST[id]].nutrition = CATALOG[id].nutrition+10
	for id in Gourmet.DISHES:
		var meal: Array = Gourmet.DISHES[id]
		register(id,meal[0])
		CATALOG[id].nutrition = meal[1]
		if meal[2]>0:
			HEAL[id] = meal[2]
	for id in WEAPONS:
		var weapon: Item = CATALOG[id]
		var stats: Array = WEAPONS[id]
		weapon.stack_limit = 1
		weapon.damage = stats[0]
		weapon.interval = stats[1]
		weapon.reach = stats[2]
		weapon.arc_degrees = stats[3]
		weapon.ammo_capacity = stats[4]
		weapon.travel_speed = 530.0
	for id in WEARING_BLADES:
		CATALOG[id].durability = roundi(CATALOG.axe.durability*1.25)
	CATALOG.thorn.durability = 200
	CATALOG.ice_sabre.durability = 225
	CATALOG.ice_sabre.repair = {"frost_eye":1}
	CATALOG.sword.repair = {"flint":1}
	CATALOG.thorn.repair = {"shell":1}
	CATALOG.pike.repair = {"spines":1}
	for id in Atlas.KITS:
		register(id,Atlas.KITS[id]+" kit")

var slots: Array[Dictionary] = []

func _init(capacity := CAPACITY,plant_storage := false) -> void:
	extracts_only = plant_storage
	for i in capacity:
		slots.append({})

static func make(id: String, count := 1) -> Dictionary:
	return {"id": id, "count": count, "ammo": CATALOG[id].ammo_capacity, "durability": CATALOG[id].durability}

static func purpose(id: String) -> String:
	return {"axe":"Chop trees for wood. Doubles as a weak weapon.","pick":"Break boulders to collect stone.","sword":"Close-range blade. Cleaves groups at 60% damage.","pike":"Long, narrow thrust for keeping enemies back.","ice_sabre":"Sweeps a wide arc with a long blade.","seed_shot":"Fires seeds. Reload with Spittermelon matter.","sling":"Launch a stone. Press R with stone to reload.","thornburst":"Fires nine barbs in a wide close-range blast. Reload both barrels with one Burr Crown barb.","splinter":"Fires seven wood splinters in a fan. R reloads with wood.","ice_blaster":"Hold to charge, release to fire. Full charge shatters into ice shards. R uses a Frost Cell.","flare_gun":"Hold to spray flames. R reloads with a Fire Gill.","caster":"Shoots spores. Refill with Spittermelon matter.","thorn":"A quick blade grown from Hardened Pumpkin."}.get(id,description(id))

static func attack_interval(item: Item,rate: float) -> float:
	return (item.interval if item.interval>0 else 0.75)/rate

static func description(id: String,rate := 1.0) -> String:
	var item: Item = CATALOG[id]
	if item.damage>0:
		var seconds := attack_interval(item,rate)
		return "%.0f damage   •   %.2f attacks/s   •   %.0f reach"%[item.damage,1.0/seconds,item.reach]
	if id in HEAL or item.nutrition>0:
		var parts := PackedStringArray()
		if item.nutrition>0:
			parts.append("+%.0f hunger"%item.nutrition)
		if id in HEAL:
			parts.append("+%d HP"%HEAL[id])
		return "   •   ".join(parts)
	if id in Atlas.FLORA:
		return Atlas.FLORA[id][2]+" • Drops 1 %s every 2 min when planted." % CATALOG[Atlas.FLORA[id][1]].title
	if id.begins_with("ally_"):
		return Atlas.SKILLS[id.trim_prefix("ally_")]
	if id in Atlas.PANELS:
		return "Auto-connects. R rotates free pieces. Right-click with %s to repair 40 HP." % ("stone" if id=="stone_wall" else "wood") + (" F opens or closes." if id=="door_kit" else "")
	if id in Atlas.FLOORS:
		return "Walkable floor. Snaps to the grid and fits against walls."
	return {"raid_lure":"Use at night to draw ordinary raiders within 380 units to your position for 10 seconds. One use.","watch_bell":"Carry to identify special raiders before dusk.","night_seed":"Night Gardener trophy. Craft a Dusk Bell or Hollow Lure at a workbench.","light_wire":"Connect a Plant Box to a light post, then chain more posts. One wire spans three tiles. Right-click each end. Ctrl + right-click to unplug.","kitchen_kit":"Place and press F to cook three ingredients into a gourmet meal.","compass":"Ping a plant or monster you fought for everyone for 1 minute. Free to use every 3 minutes.","frost_cell":"Reloads 8 Ice Blaster shots with R.","wrap":"Carry to prevent snow from draining stamina.","fire_kit":"Place a fire for light and cooking. Press F with wood to stoke.","cord":"Binds tools and biological weapons.","bench_kit":"Place to craft tools, weapons and buildings.","plant_box":"Collects plant extracts within 240 units. Stores 15 stacks. Right-click or press F to open.","chest_kit":"Each chest has 30 separate storage slots.","lab_kit":"Process organisms and mix mobile allies.","post":"Right-click with Glow to refuel. Right-click to toggle night lighting.","pumpkin_armor":"Absorbs 35% of incoming attack damage.","vine":"Gather tall grass by hand or with a sword. Braid 3 fibers into 1 cord.","flint":"A sharp edge for crafting tools and swords.","wood":"Stoke the campfire or build structures.","stick":"A handle for tools and weapons.","stone":"Build the deconstructor or a light post.","lab_core":"Salvaged power source for a deconstructor."}.get(id,"Material for crafting or mixing organisms.")

func restore_slots(items: Array) -> void:
	slots.assign(items.duplicate(true))
	for stack in slots:
		if stack.get("id")=="ice_sabre" and stack.durability==0:
			stack.durability = max_durability(stack)

func total(id: String) -> int:
	var amount := 0
	for slot in slots:
		if slot.get("id") == id:
			amount += slot.count
	return amount

func spend(id: String, count: int) -> bool:
	if count <= 0 or total(id) < count:
		return false
	for i in slots.size():
		if slots[i].get("id") == id:
			count -= take(i, count).count
			if count == 0:
				break
	return true

func take(index: int, amount: int) -> Dictionary:
	var slot := slots[index]
	if slot.is_empty() or amount < 1:
		return {}
	var result := slot.duplicate(true)
	result.count = mini(amount, slot.count)
	slot.count -= result.count
	if slot.count == 0:
		slots[index] = {}
	return result

static func compatible(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty() or a.id != b.id or CATALOG[a.id].stack_limit == 1:
		return false
	var copy := a.duplicate()
	copy.count = b.count
	return copy == b

# All or nothing. No partial pickups when capacity is exhausted.
func insert(item: Dictionary) -> bool:
	if item.is_empty() or item.count <= 0 or not accepts(item):
		return false
	var cap: int = CATALOG[item.id].stack_limit
	var room := 0
	var targets: Array[int] = []
	for empty in [false,true]:
		for i in slots.size():
			var slot := slots[i]
			if (empty and slot.is_empty()) or (not empty and compatible(slot,item)):
				targets.append(i)
				room += cap - slot.get("count",0)
	if room < item.count:
		return false
	var left: int = item.count
	for i in targets:
		if slots[i].is_empty():
			slots[i] = item.duplicate(true)
			slots[i].count = 0
		var amount := mini(left,cap-slots[i].count)
		slots[i].count += amount
		left -= amount
		if left == 0:
			return true
	return false

func move(index: int, other: RefCounted, target: int, half := false) -> bool:
	var src := slots[index]
	var dst: Dictionary = other.slots[target]
	if not other.accepts(src) or not accepts(dst):
		return false
	if src.is_empty() or (self == other and index == target):
		return false
	var count: int = ceili(src.count * 0.5) if half else src.count
	if dst.is_empty():
		other.slots[target] = take(index,count)
	elif compatible(src,dst):
		count = mini(count,CATALOG[src.id].stack_limit-dst.count)
		if count <= 0:
			return false
		dst.count += take(index,count).count
	elif not half:
		slots[index] = dst
		other.slots[target] = src
	else:
		return false
	return true

func repair_hint(index: int) -> String:
	var slot := slots[index]
	if slot.is_empty() or CATALOG[slot.id].repair.is_empty():
		return "Select a repairable tool"
	var item: Item = CATALOG[slot.id]
	if slot.durability>=max_durability(slot):
		return "Already at full durability"
	var need := PackedStringArray()
	for id in item.repair:
		need.append("%d %s"%[item.repair[id],CATALOG[id].title])
	return "R   Repair with "+" + ".join(need)

func repair(index: int) -> bool:
	var slot := slots[index]
	if slot.is_empty():
		return false
	var item: Item = CATALOG[slot.id]
	if slot.durability >= max_durability(slot) or item.repair.is_empty():
		return false
	for id in item.repair:
		if total(id) < item.repair[id]:
			return false
	for id in item.repair:
		spend(id,item.repair[id])
	slot.durability = max_durability(slot)
	return true

func snapshot() -> Array[Dictionary]:
	return slots.duplicate(true)
