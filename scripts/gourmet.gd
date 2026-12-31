extends RefCounted

signal request_ingredients
signal rewarded

const BOOK := Vector2(2860,-170)
const COOKS := "Janzel & Friendslee"
const SPECIAL := "glazed_boar"
const TIME := 5.0
const ROAST_TIME := 1.5
const EAT_TIME := 1.35
const MEAT := ["chicken_meat","boar_meat","crab_meat"]
const DISHES := {
	"gumbo":["Seafood Gumbo",55,22,["crab_meat","meat","food"]],
	"afritada":["Chicken Afritada",50,12,["chicken_meat","berries","berries"]],
	"glazed_boar":["Berry Glazed Boar",55,14,["boar_meat","berries","berries"]],
	"stew":["Meaty Stew",75,20,["boar_meat","chicken_meat","berries"]],
	"mash":["Fiberry Mash",40,8,["berries","vine","greens"]],
	"patties":["Crab Patties",55,18,["crab_meat","vine","vine"]],
	"janzel":["Janzel Special",100,20,["chicken_meat","chicken_meat","chicken_meat"]],
	"friendslee":["Friendslee Special",100,22,["boar_meat","boar_meat","boar_meat"]]
}

# Each alternative is a complete three-ingredient recipe. Learn it from a
# single explorer's history before sharing it with the rest of the world.
static var variants := {}
static func _static_init() -> void:
	for id in DISHES:
		var choices := [{}]
		for slot in DISHES[id][3]:
			var options := [slot]
			match slot:
				"meat": options = MEAT
				"greens": options = ["berries","vine"]
				"food": options = MEAT+["berries","vine"]
			var next := []
			for row in choices:
				for ingredient in options:
					var cost: Dictionary = row.duplicate()
					cost[ingredient] = cost.get(ingredient,0)+1
					if cost not in next:
						next.append(cost)
			choices = next
		variants[id] = choices

var found := false
var asked := false
# Negative before handoff, positive while cooking, zero when ready to collect.
var simmer := -1.0
var pending := ""
var known := {}
var output := ""
var costs := {}
var point := Vector2.ZERO
var left := 0.0

func observe(history: Dictionary) -> void:
	for id in variants:
		for i in variants[id].size():
			if known.get(id,0)&(1<<i):
				continue
			if history.has_all(variants[id][i].keys()):
				known[id] = known.get(id,0)|(1<<i)

func options(id: String) -> Array:
	var result := []
	if found:
		for i in variants[id].size():
			if known.get(id,0)&(1<<i):
				result.append(variants[id][i])
	return result

func snapshot() -> Dictionary:
	return {"found":found,"known":known.duplicate(),"asked":asked,"simmer":simmer}

func sync(data: Dictionary) -> void:
	found = data.get("found",false)
	asked = data.get("asked",false)
	simmer = data.get("simmer",-1.0)
	known = data.get("known",{}).duplicate()

func price_of_special() -> Dictionary:
	return variants[SPECIAL][0]

# The quest belongs to the world, independent of the player's tutorial setting.
# Measure from the counter between the two cooks, including either end.
func quest_distance(pos: Vector2) -> float:
	if found:
		return INF
	var offset := pos-BOOK
	offset.x -= clampf(offset.x,-38.0,38.0)
	return offset.length()

func talk(field: Node) -> void:
	if pending!="" or field.session.state.health<=0 or quest_distance(field.player.position)>field.station_reach:
		return
	var action := "talk"
	var payment := {}
	if simmer>0:
		field.tell("Friendslee   •   The glaze needs a few more seconds.")
		return
	if simmer==0:
		action = "collect"
	elif asked:
		var price := price_of_special()
		if not can_pay(field.bag,price):
			request_ingredients.emit()
			field.tell("Janzel   •   Bring 1 raw boar meat and 2 berries.")
			return
		if field.guest():
			payment = field.network().Profiles.capture(field.network())
		for id in price:
			field.bag.spend(id,price[id])
		action = "deliver"
	if action=="talk":
		request_ingredients.emit()
	if field.guest():
		pending = action
		field.network().request("cookbook",action,BOOK,0.0,payment)
	else:
		respond(field,action,1)

func respond(field: Node,action: String,peer: int) -> void:
	var net = field.network()
	var remote := peer!=1
	if not found:
		if action=="talk":
			asked = true
		elif action=="deliver":
			simmer = TIME
			field.get_node("../Effects").world_sound("fire",BOOK)
		elif action=="collect" and simmer==0:
			var meal = field.Pack.make(SPECIAL)
			if remote:
				net.grant.rpc_id(peer,meal)
			elif not field.collect(meal):
				field.spawn_drop(meal,BOOK+Vector2.DOWN*32)
			field.unlock_cookbook()
	if net!=null:
		net.sync_world()

func can_pay(bag: RefCounted,price: Dictionary) -> bool:
	for id in price:
		if bag.total(id)<price[id]:
			return false
	return true

func start(field: Node,id: String,price: Dictionary,fire := Vector2.INF) -> bool:
	if left>0 or field.session.state.health<=0:
		return false
	if id in DISHES:
		if price not in options(id):
			return false
		point = field.nearest_station("kitchen_kit")
	else:
		var raw: String = field.bag.slots[field.selected].get("id","")
		if field.Pack.ROAST.get(raw,"")!=id or price!={raw:1}:
			return false
		point = fire if fire.is_finite() else field.session.fire_point()
	if not nearby(field,id) or not can_pay(field.bag,price):
		return false
	field.cancel_use()
	costs = price.duplicate()
	output = id
	left = TIME if id in DISHES else ROAST_TIME
	field.processed.emit("fire")
	field.queue_redraw()
	return true

func nearby(field: Node,id: String) -> bool:
	if id in DISHES:
		return field.player.position.distance_to(point)<=field.station_reach and field.nearest_station("kitchen_kit")==point
	var hearth: Node2D = field.session.hearth_at(point)
	if not hearth or field.player.position.distance_to(point)>field.session.state.tuning.reach:
		return false
	return (field.session.state.fuel if hearth==field.session.fire else hearth.fuel)>0

func advance(field: Node,delta: float) -> void:
	if not found and simmer>0 and not field.guest():
		simmer = maxf(0,simmer-delta)
		if simmer<0.00001:
			simmer = 0.0
			field.get_node("../Effects").world_sound("sprout",BOOK)
	if left<=0:
		return
	field.queue_redraw()
	if not nearby(field,output) or field.session.state.health<=0 or not can_pay(field.bag,costs):
		left = 0
		field.tell("Cooking stopped • Ingredients kept")
		return
	left = maxf(0,left-delta)
	if left>0.00001:
		return
	left = 0
	# Commit at completion so leaving, loading or a full pack cannot lose food.
	var before: Array = field.bag.snapshot()
	for id in costs:
		field.bag.spend(id,costs[id])
	if not field.collect(field.Pack.make(output)):
		field.bag.slots.assign(before)
		field.tell("Make room for cooked food")
		return
	field.tell(field.Pack.CATALOG[output].title+"   •   "+field.Pack.description(output))
	field.processed.emit("fire")
