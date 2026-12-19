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
	preload("res://data/recipe_husk.tres"),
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
	r.deconstruct = amount>1
	if r.deconstruct:
		r.title = "Process "+Pack.CATALOG[costs.keys()[0]].title
	RECIPES.append(r)

static func _static_init() -> void:
	add("bench_kit",{"stick":2,"vine":1,"flint":1},"Pack")
	add("chest_kit",{"wood":3,"cord":1},"Workbench")
	add("lab_kit",{"lab_core":1,"stone":4,"stick":2,"flint":2},"Workbench")
	for id in Atlas.EXTRA:
		add(Atlas.FLORA[id][1],{id:1},"Deconstructor",3)
	for id in Atlas.FAUNA:
		var foe: Array = Atlas.FAUNA[id]
		if id!="briar" and id not in Atlas.GAME:
			add(foe[2],{foe[1]:1},"Deconstructor",2)
	for id in Atlas.FLORA:
		var plant: Array = Atlas.FLORA[id]
		var part: String = Atlas.FAUNA[plant[3]][2]
		add(Atlas.hybrid(id),{plant[1]:2,part:1},"Deconstructor")

	for id in Atlas.ALTERNATES:
		var seed: String = Atlas.ALTERNATES[id]
		var part: String = Atlas.FAUNA[id][2]
		add(Atlas.hybrid(seed),{Atlas.FLORA[seed][1]:2,part:1},"Deconstructor")
		var alternate: Recipe = RECIPES.back()
		alternate.id += "_"+part
		alternate.title += " • "+Pack.CATALOG[part].title
	add("pumpkin_armor",{"shell":3,"vine":2},"Workbench")
	add("sword",{"flint":2,"vine":1,"stick":1},"Workbench")
	add("seed_shot",{"pulp":3,"wood":2,"cord":1},"Workbench")
	add("patch",{"nectar":1,"vine":1},"Workbench")
	add("pike",{"needle":2,"stick":2,"cord":1},"Workbench")
	add("tonic",{"ichor":1,"nectar":2},"Workbench")
	add("ice_sabre",{"rime":2,"sword":1,"cord":1},"Workbench")
	add("flare_gun",{"spark":2,"stone":2,"wood":2},"Workbench")
	for id in ["seed_shot","flare_gun"]:
		add(id,{"pulp" if id=="seed_shot" else "spark":1},"Pack",25 if id=="seed_shot" else 9)
		var reload_recipe: Recipe = RECIPES.back()
		reload_recipe.id = "reload_"+id
		reload_recipe.title = "Reload "+Pack.CATALOG[id].title
		reload_recipe.refill = true
		reload_recipe.deconstruct = false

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

func observe(pack: Pack) -> void:
	for stack in pack.slots:
		if not stack.is_empty():
			discovered[stack.id] = true

func unlocked(recipe: Recipe) -> bool:
	return recipe.matches(discovered)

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
