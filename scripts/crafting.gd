extends RefCounted

const Pack = preload("res://scripts/pack.gd")
const Recipe = preload("res://scripts/recipe.gd")
const Atlas = preload("res://scripts/atlas.gd")
static var RECIPES := [
	preload("res://data/recipe_cord.tres"),
	preload("res://data/recipe_axe.tres"),
	preload("res://data/recipe_pick.tres"),
	preload("res://data/recipe_refill.tres"),
	preload("res://data/recipe_ration.tres"),
	preload("res://data/recipe_melon.tres"),
	preload("res://data/recipe_pumpkin.tres"),
	preload("res://data/recipe_light.tres"),
	preload("res://data/recipe_caster.tres"),
	preload("res://data/recipe_thorn.tres"),
	preload("res://data/recipe_post.tres"),
]
static func add(output: String,costs: Dictionary,station: String,amount := 1) -> void:
	var r := Recipe.new()
	r.id = output
	r.title = Pack.CATALOG[output].title
	r.station = station
	r.output = output
	r.costs = costs
	r.amount = amount
	r.deconstruct = amount>1 and station!="Workbench"
	if r.deconstruct:
		r.title = "Process "+Pack.CATALOG[costs.keys()[0]].title
	RECIPES.append(r)

static func _static_init() -> void:
	add("bench_kit",{"stick":2,"cord":1,"flint":1},"Pack")
	add("light_wire",{"cord":1,"glow":1},"Workbench",3)
	add("plant_box",{"wood":4,"cord":2},"Workbench")
	add("chest_kit",{"wood":3,"cord":1},"Workbench")
	add("lab_kit",{"lab_core":1,"stone":4,"stick":2,"flint":2},"Workbench")
	for id in Atlas.EXTRA:
		add(Atlas.FLORA[id][1],{id:1},"Deconstructor",3)
	for id in Atlas.FLORA:
		var plant: Array = Atlas.FLORA[id]
		var part: String = Atlas.FAUNA[plant[3]][1]
		add(Atlas.hybrid(id),{plant[1]:5,part:3},"Deconstructor")

	for id in Atlas.HYBRIDS:
		var pair: Dictionary = Atlas.HYBRIDS[id]
		add(Atlas.hybrid(id),{Atlas.FLORA[pair.plant][1]:5,Atlas.FAUNA[pair.foe][1]:3},"Deconstructor")
	for id in Atlas.ALTERNATES:
		var seed: String = Atlas.ALTERNATES[id]
		var part: String = Atlas.FAUNA[id][1]
		add(Atlas.hybrid(seed),{Atlas.FLORA[seed][1]:5,part:3},"Deconstructor")
		var alternate: Recipe = RECIPES.back()
		alternate.id += "_"+part
		alternate.title += " • "+Pack.CATALOG[part].title
	add("pumpkin_armor",{"shell":3,"cord":2},"Workbench")
	add("sword",{"flint":2,"cord":1,"stick":1},"Workbench")
	add("seed_shot",{"pulp":3,"wood":2,"cord":1},"Workbench")
	add("patch",{"nectar":1,"cord":1},"Workbench")
	add("pike",{"spines":1,"stick":2,"cord":1},"Workbench")
	add("tonic",{"leech_sac":1,"nectar":2},"Workbench")
	add("ice_sabre",{"frost_eye":1,"sword":1,"cord":1},"Workbench")
	add("flare_gun",{"fire_gill":1,"stone":2,"wood":2},"Workbench")
	add("sling",{"vine":2,"stick":1,"cord":1},"Workbench")
	add("thornburst",{"barb":3,"wood":4,"cord":2},"Workbench")
	add("splinter",{"burr":1,"wood":5,"cord":2},"Workbench")
	add("ice_blaster",{"frost_eye":2,"chime":3,"stone":4,"cord":2},"Workbench")
	add("frost_cell",{"chime":1,"flint":2,"stone":1},"Workbench")
	var ammo := {"thornburst":["barb",2],"seed_shot":["pulp",25],"flare_gun":["fire_gill",25],"sling":["stone",1],"splinter":["wood",5],"ice_blaster":["frost_cell",8]}
	for id in ammo:
		add(id,{ammo[id][0]:1},"Pack",ammo[id][1])
		var reload_recipe: Recipe = RECIPES.back()
		reload_recipe.id = "reload_"+id
		reload_recipe.title = "Reload "+Pack.CATALOG[id].title
		reload_recipe.refill = true
		reload_recipe.deconstruct = false
	add("fire_kit",{"wood":3,"stone":2,"flint":1},"Pack")
	add("compass",{"stick":3,"flint":2,"cord":2,"glow":1},"Workbench")
	add("kitchen_kit",{"stone":5,"wood":4,"cord":1},"Workbench")
	add("wall_kit",{"wood":2,"stone":1},"Workbench")
	add("stone_wall",{"stone":4},"Workbench")
	add("door_kit",{"wood":3,"cord":1},"Workbench")
	add("wood_floor",{"wood":1},"Pack")
	add("stone_floor",{"stone":1},"Pack")
	add("raid_lure",{"night_seed":1,"vine":2,"berries":2},"Workbench")
	add("watch_bell",{"night_seed":1,"cord":1,"wood":2},"Workbench")
	add("wrap",{"cord":6,"shell":1},"Workbench")

static func result_description(recipe: Recipe) -> String:
	if not recipe.deconstruct:
		return Pack.purpose(recipe.output)
	var uses := PackedStringArray()
	for other in RECIPES:
		if not other.refill and other.costs.has(recipe.output):
			var title: String = Pack.CATALOG[other.output].title
			if title not in uses:
				uses.append(title)
	return "Used to make " + ", ".join(uses) + "." if not uses.is_empty() else Pack.purpose(recipe.output)

var discovered: Dictionary = {}
var gourmet := Pack.Gourmet.new()

func observe(pack: Pack) -> void:
	for stack in pack.slots:
		if not stack.is_empty():
			discovered[stack.id] = true

func unlocked(recipe: Recipe) -> bool:
	return gourmet.found if recipe.output=="kitchen_kit" else recipe.matches(discovered)

# Simulate on detached slots. A failed check cannot alter either live container.
func transact(recipe: Recipe, bag: Pack, chest: Pack, stations: Array, selected: int, commit: bool) -> String:
	if not unlocked(recipe):
		return "Missing materials"
	if recipe.station != "Pack" and not stations.has(recipe.station):
		return "Move closer to the " + recipe.station
	if recipe.amount < 1 or recipe.costs.is_empty() or not Pack.CATALOG.has(recipe.output) or chest == bag:
		return "Invalid recipe"
	var trial := Pack.new(0)
	trial.slots = bag.snapshot()
	var reserve := Pack.new(0)
	if chest != null:
		reserve.slots = chest.snapshot()
	for id in recipe.costs:
		var cost: int = recipe.costs[id]
		if cost < 1 or not Pack.CATALOG.has(id):
			return "Invalid ingredient"
		var local := mini(trial.total(id),cost)
		if local > 0:
			trial.spend(id,local)
		if cost > local and not reserve.spend(id,cost-local):
			return "Need more " + Pack.CATALOG[id].title
	if recipe.refill:
		var slot := trial.slots[selected]
		if slot.get("id") != recipe.output:
			return "Select "+Pack.CATALOG[recipe.output].title+" on the hotbar"
		var cap: int = Pack.CATALOG[recipe.output].ammo_capacity
		if slot.ammo >= cap:
			return "Already fully charged"
		slot.ammo = mini(cap,slot.ammo + recipe.amount)
	elif not trial.insert(Pack.make(recipe.output,recipe.amount)):
		return "Make room in your pack"
	if commit:
		bag.slots = trial.slots
		if chest != null:
			chest.slots = reserve.slots
		observe(bag)
	return ""
