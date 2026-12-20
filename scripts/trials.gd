extends RefCounted

const Atlas = preload("res://scripts/atlas.gd")
const Art = preload("res://scripts/hud_art.gd")
const GIFTS := {
	"Thorns":["thorn","Your hits deal 15% more damage."],
	"Bark":["pumpkin_armor","Take 12% less damage from attacks."],
	"Harvest":["balm","Defeating a hostile restores 3 HP."],
	"Quickstep":["wing","Your dash bars refill 20% faster."],
	"Overgrowth":["melon","Allies deal 20% more damage."]
}
const SITES := ["Swamp Puppy","Rimefang","Cinder Maw"]
var rng := RandomNumberGenerator.new()
var levels := {}
var offers: Array = []
var route: Array = []
var cleared := 0
var active := false
var celebration := 0.0
var victory := ""
var intensity := 0.0

func snapshot() -> Dictionary:
	return {"rng":rng.state,"levels":levels.duplicate(),"offers":offers.duplicate(true),"route":route.duplicate(),"cleared":cleared,"active":active,"intensity":intensity}

static func valid(data: Variant) -> bool:
	if not data is Dictionary or not data.has_all(["rng","levels","offers","route","cleared","active","intensity"]):
		return false
	if not data.rng is int or not data.levels is Dictionary or not data.offers is Array or not data.route is Array or not data.cleared is int or data.cleared<0 or not data.active is bool or not data.intensity is float:
		return false
	for key in data.levels:
		if key not in GIFTS or not data.levels[key] is int or data.levels[key]<1:
			return false
	for batch in data.offers:
		if not batch is Array or batch.size()!=3:
			return false
		for key in batch:
			if key not in GIFTS:
				return false
	for site in data.route:
		if not site is int or site<0 or site>=3:
			return false
	return not data.active or not data.route.is_empty()

func restore(data: Dictionary,trophies: Array) -> void:
	rng.state = data.get("rng",rng.state)
	levels = data.get("levels",{}).duplicate()
	offers = data.get("offers",[]).duplicate(true)
	route = data.get("route",[]).duplicate()
	cleared = data.get("cleared",0)
	active = data.get("active",false)
	intensity = data.get("intensity",0.0)
	celebration = 0
	if data.is_empty():
		for won in trophies:
			if won:
				roll()
		if not trophies.has(false):
			new_route(2)

func roll() -> void:
	var pool := GIFTS.keys()
	var options := []
	for i in 3:
		options.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
	offers.append(options)

func choose(index: int) -> void:
	if offers.is_empty() or index<0 or index>=3:
		return
	var key: String = offers.pop_front()[index]
	levels[key] = levels.get(key,0)+1

func new_route(last: int) -> void:
	var next := (last+rng.randi_range(1,2))%3
	route = [next,3-last-next,last]

func celebrate(arena: Node2D,text: String) -> void:
	victory = text
	celebration = 4.0
	arena.attacked.emit("victory")

func won(arena: Node2D,index: int,trophies: Array) -> void:
	roll()
	celebrate(arena,"Congratulations!   •   "+SITES[index]+" defeated")
	if not trophies.has(false):
		new_route(index)

func objective() -> String:
	if route.is_empty():
		return ""
	return "Trial %d   •   %s   •   %s"%[cleared+1,SITES[route[0]],"Defeat the wardens" if active else "Return to the arena"]

func tick(arena: Node2D,delta: float) -> void:
	celebration = maxf(0,celebration-delta)
	arena.player.dash_rate = 1.0+0.2*levels.get("Quickstep",0)
	if route.is_empty():
		return
	var site: int = route[0]
	var center: Vector2 = Atlas.LAIRS[site]
	if active:
		var alive := false
		for foe in arena.enemies:
			if foe.origin=="trial":
				alive = true
				break
		if not alive:
			cleared += 1
			active = false
			route.pop_front()
			roll()
			celebrate(arena,"Trial %d cleared   •   %s restored"%[cleared,SITES[site]])
			if route.is_empty():
				new_route(site)
			return
		if arena.player.position.distance_to(center)<270:
			intensity -= delta
			if intensity<=0:
				intensity = maxf(2.1,4.5-0.18*cleared)
				var aim := center.direction_to(arena.player.position).rotated(rng.randf_range(-0.32,0.32))
				arena.barrage.launch(["melon","frost_maw","quiller"][site],center,center+aim,8.0)
		return
	if arena.player.position.distance_to(center)>156:
		return
	# Building placement reserves entire arenas. Spawn on their clear inner ring.
	var count := mini(9,3+cleared)
	var phase := rng.randf_range(0,TAU)
	var spawned := 0
	for i in count+3:
		var spot := center+Vector2.RIGHT.rotated(phase+TAU*i/(count+3))*148
		if spot.distance_to(arena.player.position)<76 or not arena.clear_path(center,spot):
			continue
		var kind: String = Atlas.REGIONAL[site] if spawned==0 else Atlas.WILD[rng.randi_range(0,Atlas.WILD.size()-1)]
		var foe: CharacterBody2D = arena.wild.spawn(kind,spot,"trial")
		foe.home = center
		foe.alerted = true
		if cleared>=2 and i%3==1 and arena.survival.day>=5:
			foe.enlarge()
		active = true
		intensity = 2.5
		spawned += 1
		if spawned>=count:
			break

func paint(hud: Control) -> void:
	var mid := hud.size.x*0.5
	if celebration>0:
		var t := 4.0-celebration
		var y := 99.0-46*(1-smoothstep(0,0.35,t))+34*(1-smoothstep(0,0.4,celebration))
		var center := Vector2(mid,y)
		Art.panel(hud,Rect2(center-Vector2(212,22),Vector2(424,44)),18,Art.INK)
		Art.label(hud,center,victory,Color("ffe197"),17)
		for i in 36:
			var age := t-float(i%6)*0.09
			if age<0 or age>1.65:
				continue
			var p := center+Vector2((-1 if i%2 else 1)*(194+age*(24+i*2)),-age*(95+i*4)+152*age*age)
			hud.draw_rect(Rect2(p.round(),Vector2(5,7)),Color(["ffcf56","ff955f","a3f29d"][i%3],1-age/1.65))
	if not offers.is_empty():
		var p := Vector2(hud.size.x-97,153)
		Art.panel(hud,Rect2(p-Vector2(87,16),Vector2(174,32)),14)
		Art.label(hud,p,"Y   •   Choose a blessing",Color("ffdd84"),13)
