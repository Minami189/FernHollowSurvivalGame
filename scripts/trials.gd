extends RefCounted

const Atlas = preload("res://scripts/atlas.gd")
const Art = preload("res://scripts/hud_art.gd")
const TIERS := ["Common","Uncommon","Rare","Legendary"]
const COLORS := ["e8debd","99de8a","91cdff","ffbf52"]
const POOLS := [
	["Vitality","Stride","Edge","Roots"],
	["Wind","Grove","Spikes","Harvest","Tempo"],
	["Pack","Heart","Endurance","Briars","Forest","Bark","Frenzy"],
	["Colony","Titan","Wildfire","Thorns","Overgrowth"]
]
const GIFTS := {
	"Vitality":["balm","+5 maximum HP"],
	"Stride":["wing","+2 movement speed"],
	"Edge":["sword","+1 per shot or strike (max 2)"],
	"Roots":["vine","+5 maximum ally HP"],
	"Wind":["wing","Stamina refill ×1.25"],
	"Fangs":["fang","+2 player damage"],
	"Grove":["loom","+20 maximum ally HP"],
	"Spikes":["spines","+5% ally damage"],
	"Pack":["ally_balm","+1 mobile ally slot"],
	"Heart":["balm","+20 maximum HP"],
	"Endurance":["light_plant","+3 maximum stamina"],
	"Briars":["thorn","+10% ally damage"],
	"Forest":["pumpkin","+35 maximum ally HP"],
	"Colony":["ally_pumpkin","+2 mobile ally slots"],
	"Titan":["pumpkin_armor","+40 maximum HP"],
	"Wildfire":["flare","+15% ally damage"],
	"Thorns":["thorn","+10% base damage (once)"],
	"Bark":["pumpkin_armor","Take 12% less damage from attacks."],
	"Harvest":["balm","Defeating a hostile restores 1 HP."],
	"Tempo":["wing","+5% weapon speed"],
	"Frenzy":["sword","+10% weapon speed"],
	"Quickstep":["wing","Your dash bars refill 20% faster."],
	"Overgrowth":["melon","Allies +15% damage, +10% passive regen"]
}
const SITES := ["Swamp Puppy","Rimefang","Pyretusk"]
var rng := RandomNumberGenerator.new()
var progress := preload("res://scripts/progression.gd").new()
var levels := {}
var offers: Array = []
var drops: Array = []
var network: Node

func available(entry: Dictionary,who := "") -> bool:
	return network==null or network.eligible(entry,network.username if who=="" else who)
var reviewed := false

func drop(at: Vector2) -> void:
	drops.append({"point":at,"cards":offers.pop_back()})
	if network!=null and network.host:
		drops.back().remaining = network.recipients()

func pickup(at: Vector2) -> bool:
	var entry := take_drop(at)
	if entry.is_empty():
		return false
	accept_cards(entry.cards)
	return true

func take_drop(at: Vector2,who := "") -> Dictionary:
	var best := 95.0
	var selected := -1
	for i in drops.size():
		if not available(drops[i],who):
			continue
		var d := at.distance_to(drops[i].point)
		if d<=best:
			best = d
			selected = i
	if selected<0:
		return {}
	var entry: Dictionary = drops[selected]
	if network==null or network.claim(entry,network.username if who=="" else who):
		drops.remove_at(selected)
	return entry

func draw_drops(canvas: Node2D) -> void:
	var clock := Time.get_ticks_msec()*0.004
	for entry in drops:
		if not available(entry):
			continue
		var p: Vector2 = entry.point-Vector2(0,16+sin(clock)*3)
		var color := Color(COLORS[tier(entry.cards[0])])
		for r in range(26,8,-4):
			canvas.draw_circle(p,r,Color(color,0.12))
		canvas.draw_colored_polygon(PackedVector2Array([p+Vector2.UP*13,p+Vector2.RIGHT*9,p+Vector2.DOWN*13,p+Vector2.LEFT*9]),color)
		canvas.draw_circle(p,4,Color.WHITE)
		for i in 4:
			var star := p+Vector2.RIGHT.rotated(clock+i*PI/2)*18
			canvas.draw_line(star-Vector2.UP*3,star+Vector2.UP*3,Color.WHITE,1)
			canvas.draw_line(star-Vector2.LEFT*2,star+Vector2.LEFT*2,color,1)

func needs_review() -> bool:
	return not reviewed and not levels.is_empty()

func first_augment() -> bool:
	return levels.size()==1 and levels.values()[0]==1

func teaching(at: Vector2) -> bool:
	if reviewed or (not levels.is_empty() and not first_augment()):
		return false
	if not levels.is_empty() or not offers.is_empty():
		return true
	for entry in drops:
		if available(entry) and at.distance_to(entry.point)<=680:
			return true
	return false

func hint(hud: Control,arena: Node2D) -> void:
	var point := Vector2(hud.size.x-195,120)
	var msg := ""
	var world_arrow := false
	if needs_review() and first_augment():
		msg = "Press L to review your augments"
	elif not offers.is_empty() and levels.is_empty():
		point.y = 153
		msg = "Press Y to choose your first augment"
	elif not drops.is_empty():
		var nearest := Vector2.INF
		for entry in drops:
			if available(entry) and arena.player.position.distance_to(entry.point)<arena.player.position.distance_to(nearest):
				nearest = entry.point
		if not nearest.is_finite():
			return
		var close: bool = arena.player.position.distance_to(nearest)<=95
		if not close and (not levels.is_empty() or arena.player.position.distance_to(nearest)>680):
			return
		world_arrow = true
		point = (arena.get_global_transform_with_canvas()*nearest-Vector2(0,58)).clamp(Vector2(22,25),hud.size-Vector2(22,84))
		msg = "F   Pick up augment" if close else "Approach the glowing augment"
		hud.draw_colored_polygon(PackedVector2Array([point+Vector2(-9,-8),point+Vector2(9,-8),point+Vector2(0,6)]),Color("ffe58c"))
	else:
		return
	if not world_arrow:
		hud.draw_colored_polygon(PackedVector2Array([point+Vector2(-12,-8),point+Vector2(-12,8),point]),Color("ffe58c"))
	var center := Vector2(hud.size.x/2,106)
	Art.panel(hud,Rect2(center-Vector2(164,16),Vector2(328,32)),12)
	if hud.touch:
		msg = msg.replace("Press L","Tap Augments").replace("Press Y","Tap Pick augment").replace("F   Pick up","Act   Pick up")
	Art.prompt(hud,center,msg,Art.CREAM,14)
var route: Array = []
var cleared := 0
var active := false
var celebration := 0.0
var victory := ""
var intensity := 0.0

func snapshot() -> Dictionary:
	return {"progress":progress.state.duplicate(),"sites":progress.sites.duplicate(),"drops":drops.duplicate(true),"reviewed":reviewed,"rng":rng.state,"levels":levels.duplicate(),"offers":offers.duplicate(true),"route":route.duplicate(),"cleared":cleared,"active":active,"intensity":intensity}

static func valid(data: Variant) -> bool:
	if not data is Dictionary or not data.has_all(["rng","levels","offers","route","cleared","active","intensity"]):
		return false
	if not data.rng is int or not data.levels is Dictionary or not data.offers is Array or not data.route is Array or not data.cleared is int or data.cleared<0 or not data.active is bool or not data.intensity is float:
		return false
	if not data.get("progress",{}) is Dictionary or not data.get("sites",[]) is Array:
		return false
	if data.has("sites") and data.sites.size() not in [0,4,5]:
		return false
	for p in data.get("sites",[]):
		if not p is Vector2 or not Atlas.BOUNDS.has_point(p):
			return false
	for k in data.get("progress",{}):
		var value = data.progress[k]
		if not value is int:
			return false
		if k is String and k=="mutation":
			if value not in [-1,2,3]:
				return false
		elif k is String and k=="charm":
			if value not in [-1,7,8,9,10]:
				return false
		elif not k is int or k not in [1,4,5,6,7,8,9,10,20,21,22,23,24] or value<0 or value>(3 if k<7 else 1):
			return false
	for key in data.levels:
		if key not in GIFTS or not data.levels[key] is int or data.levels[key]<1:
			return false
	if not data.get("drops",[]) is Array or not data.get("reviewed",false) is bool:
		return false
	var batches: Array = data.offers.duplicate()
	for entry in data.get("drops",[]):
		if not entry is Dictionary or not entry.get("point") is Vector2 or not entry.has("cards"):
			return false
		batches.append(entry.cards)
	for batch in batches:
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
	progress.state.clear()
	for i in progress.CAMPS.size():
		if data.get("progress",{}).has(20+i):
			progress.state[20+i] = 1
	if not data.get("sites",[]).is_empty():
		progress.sites = data.sites.duplicate()
		if progress.sites.size()==4:
			progress.sites.append(Atlas.ISLAND)
		elif progress.sites.size()==5:
			progress.sites[4] = Atlas.ISLAND
	drops = data.get("drops",[]).duplicate(true)
	reviewed = data.get("reviewed",false)
	rng.state = data.get("rng",rng.state)
	levels = data.get("levels",{}).duplicate()
	offers.clear()
	migrate_cards()
	for cards in data.get("offers",[]):
		accept_cards(cards)
	route = data.get("route",[]).duplicate()
	cleared = data.get("cleared",0)
	active = data.get("active",false)
	intensity = data.get("intensity",0.0)
	celebration = 0
	if data.is_empty():
		for won in trophies:
			if won:
				roll(3,true)
		if not trophies.has(false):
			new_route(2)

static func tier(key: String) -> int:
	for i in POOLS.size():
		if key in POOLS[i]:
			return i
	return 1

static func slots(cards: Dictionary) -> int:
	return cards.get("Pack",0)+2*cards.get("Colony",0)

func count(key: String) -> int:
	return levels.get(key,0)

func ally_hp() -> int:
	return 5*count("Roots")+20*count("Grove")+35*count("Forest")

const ALLY := {"Spikes":5,"Briars":10,"Wildfire":15,"Overgrowth":15}
const HASTE := {"Tempo":5,"Frenzy":10}

func percent(table: Dictionary) -> int:
	var total := 0
	for key in table:
		total += table[key]*count(key)
	return total

func attack_rate() -> float:
	return 1.0+mini(20,percent(HASTE))*0.01

func damage(base: float,player_hit := true,share := 1.0) -> float:
	if not player_hit:
		return base*(1.0+mini(30,percent(ALLY))*0.01)
	return base*(1.1 if count("Thorns") else 1.0)+mini(2,count("Edge"))*share

func allowed(key: String) -> bool:
	if key=="Fangs": return false
	if key=="Edge": return count(key)<2
	if key in ["Overgrowth","Thorns"] and count(key)>0: return false
	if key in ALLY: return percent(ALLY)<30
	if key in HASTE: return percent(HASTE)<20
	return true

func migrate_cards() -> void:
	var old := levels.duplicate()
	var refunds := [0,0,0,0]
	for key in ["Edge","Thorns","Fangs"]+ALLY.keys()+HASTE.keys():
		levels.erase(key)
	for key in ["Edge","Fangs","Thorns","Overgrowth","Wildfire","Briars","Spikes","Frenzy","Tempo"]:
		var wanted: String = "Edge" if key=="Fangs" else key
		var left: int = old.get(key,0)
		while left>0 and allowed(wanted):
			levels[wanted] = count(wanted)+1
			left -= 1
		refunds[tier(key)] += left
	for rank in 4:
		for i in refunds[rank]:
			roll(rank,true)

# Shared ground cards keep their rarity. Resolve capped choices for the recipient only.
func accept_cards(cards: Array) -> void:
	var result := cards.duplicate()
	for i in result.size():
		if allowed(result[i]):
			continue
		var pool: Array = POOLS[tier(result[i])].duplicate()
		for key in pool.duplicate():
			if key in result or not allowed(key):
				pool.erase(key)
		if pool.is_empty():
			for key in ["Vitality","Roots","Stride"]:
				if key not in result:
					pool.append(key)
		result[i] = pool[rng.randi_range(0,pool.size()-1)]
	offers.append(result)

func apply_stats(arena: Node,loading := false) -> void:
	var hero = arena.player
	var life = arena.survival.life
	var cap: float = arena.survival.tuning.health_max+5*count("Vitality")+20*count("Heart")+40*count("Titan")
	var gain: float = cap-life.maximum
	life.maximum = cap
	if not loading and life.current>0:
		life.current += gain
	hero.speed_bonus = 2*count("Stride")
	hero.dash_bars = 7+3*count("Endurance")
	hero.dash_rate = 0.4*pow(1.25,count("Wind"))*(1.0+0.2*count("Quickstep"))
	var garden = arena.garden
	garden.ally_limit = garden.base_limit+slots(levels)
	var bonus: int = ally_hp()-garden.hp_bonus
	garden.hp_bonus = ally_hp()
	if loading or bonus==0:
		return
	for unit in garden.allies+garden.plants:
		if unit is StaticBody2D and not garden.breakable(unit):
			continue
		unit.maximum += bonus
		unit.hp += bonus

func den_reward() -> void:
	var chance := rng.randi_range(1,100)
	roll(0 if chance<=80 else 1 if chance<=95 else 2)

func roll(rank := 3,personal := false) -> void:
	var pool: Array = POOLS[rank].duplicate()
	var options := []
	for i in 3:
		options.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
	if personal:
		accept_cards(options)
	else:
		# Ground cards are shared. A capped host must not filter a guest's draft.
		offers.append(options)

func choose(index: int) -> void:
	if offers.is_empty() or index<0 or index>=3:
		return
	var key: String = offers.pop_front()[index]
	levels[key] = levels.get(key,0)+1
	var queued := offers.duplicate()
	offers.clear()
	for cards in queued:
		accept_cards(cards)
	reviewed = false

func new_route(last: int) -> void:
	var next := (last+rng.randi_range(1,2))%3
	route = [next,3-last-next,last]

func celebrate(arena: Node2D,text: String) -> void:
	victory = text
	celebration = 4.0
	arena.attacked.emit("victory")

func won(arena: Node2D,index: int,trophies: Array) -> void:
	roll()
	drop(arena.get_node(Atlas.BOSSES[index]).position)
	celebrate(arena,"Congratulations!   •   "+SITES[index]+" defeated")
	if not trophies.has(false):
		new_route(index)

func objective() -> String:
	if route.is_empty():
		return ""
	return "Trial %d   •   %s   •   %s"%[cleared+1,SITES[route[0]],"Defeat the wardens" if active else "Return to the arena"]

func tick(arena: Node2D,delta: float) -> void:
	celebration = maxf(0,celebration-delta)
	if route.is_empty() or arena.field.guest():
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
			roll(3 if cleared%3==0 else 2)
			drop(center)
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
	if needs_review():
		Art.prompt(hud,Vector2(hud.size.x-92,120),"Augments" if hud.touch else "L   •   Augments",Color("ffdd84"),13)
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
		Art.prompt(hud,p,"Pick augment" if hud.touch else "Y   •   Pick augment",Color("ffdd84"),13)
