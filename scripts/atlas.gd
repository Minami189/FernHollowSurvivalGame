extends RefCounted

const AIM_LOCK_SECONDS := 0.30
const BOUNDS := Rect2(-3900,-8000,14400,14400)
const REGIONS := ["Mirewood","Honeyfen","Cinder Vale"]
const ICE_ARENA_SCALE := 1.68
const LILY := Vector2(-104,-94)
const PUPPY_REST := LILY+Vector2(0,22)

static func arena_scale(species: String) -> float:
	return {"stag":1.44,"queen":ICE_ARENA_SCALE,"maw":1.65}.get(species,1.0)

# Shared polar outline for the baked floor, wall colliders and encounter limits.
static func rim(id: String,a: float) -> float:
	match id:
		"stag": return 438+34*sin(3*a+0.6)+20*cos(5*a)
		"queen": return 466.0/maxf(maxf(absf(cos(a))*0.86,absf(sin(a))),0.70*(absf(cos(a))+absf(sin(a))))+10*cos(8*a)
		"maw": return 498+57*cos(2*a-0.6)+24*sin(6*a)
	return 306

static func inside(actor: Node2D,p: Vector2) -> bool:
	var offset: Vector2 = p-actor.home
	if actor.species=="queen" and actor.home==CAVE and offset.y>ICE_GATE:
		return false
	return offset.length()<=rim(actor.species,offset.angle())+(0 if actor.species=="stag" else 15)

static func arena_limit(actor: Node2D,p: Vector2,margin: float) -> Vector2:
	var offset: Vector2 = p-actor.home
	return actor.home+offset.limit_length(rim(actor.species,offset.angle())-margin)

static var LAIRS: Array = preload("res://scripts/world_layout.gd").data["LAIRS"]
static var VAULTS: Array = preload("res://scripts/world_layout.gd").data["VAULTS"]
static var GROVES: Array = preload("res://scripts/world_layout.gd").data["GROVES"]
const SPECIAL := [["hazel","burr"],["reed","bell"],["coal","flare"]]
const BOSSES := ["stag","queen","maw"]
const ROLES := {
	"witch":"Channeler","ghost":"Counter",
	"pumpkin":"Armored","burr":"Armored","coal":"Armored",
	"melon":"Ranged","reed":"Healer","bell":"Chain lightning",
	"light_plant":"Lantern","balm":"Medic","flare":"Solar",
	"loom":"Protector","hazel":"Guardian"
}
const BELL_DAMAGE := 7.0
const BURR_DAMAGE := 15.0
const PLANTED := {
	"light_plant":"Provides permanent light. Plant it along paths or near allies that need light to work.",
	"pumpkin":"Blocks approaching enemies and absorbs hits. Plant it in front of fragile allies.",
	"melon":"Fires seeds at a nearby enemy every 1.15 seconds while lit. Each hit deals 5 damage.",
	"balm":"Restores 3 HP to you every 2.5 seconds while you are nearby and the plant is lit.",
	"loom":"Boosts the effects of nearby plants by 5%. The bonus does not stack.",
	"hazel":"Turns a nearby enemy into grass for 4 seconds, interrupting its attack. Recharges in 20 seconds. Bosses are immune.",
	"burr":"While lit, strikes one enemy touching the crown or its thorns for 15 damage every 1.15 seconds.",
	"reed":"Restores 5 HP to you every 2.5 seconds while you are nearby and the plant is lit.",
	"bell":"Strikes nearby enemies with lightning for 7 damage per hit, even in darkness.",
	"coal":"Breathes a stream of fire for 5 seconds at approaching enemies.",
	"flare":"Provides permanent light. When hit, it releases a growing circle of heat that damages enemies for 5 seconds."
}
const SKILLS := {
	"witch":"Tracks for 10s, dealing 5 damage every 0.5s. Pierces 30% past the target. Ends 2s after a hit. 25s cooldown.",
	"ghost":"Echoes 100% of HP lost by you or nearby plant allies. Stuns foes, including bosses, for 1s. 370 range, 3s cooldown.",
	"light_plant":"Lights the way. Riding grants you and your mobile allies +10% movement speed.",
	"pumpkin":"Taunts nearby foes and slams when hit",
	"melon":"Fires a seed for 7 damage every 0.9s.",
	"balm":"Heals 5 HP every 2 seconds",
	"loom":"Reduces incoming damage by 25%",
	"hazel":"Grass shield • 5 s immunity, 20 s cooldown",
	"burr":"Rolls for 15 damage. Stuns bosses for 1s and other enemies for 1.6s. 10s cooldown.",
	"reed":"Heals the player and nearby allies",
	"bell":"Lightning deals 10 damage, then 5 each to up to two more foes. 1.1s cooldown.",
	"coal":"Bites for 3.5 damage. While latched, becomes invulnerable and burns for 3 damage every 0.5s for up to 3s.",
	"flare":"Lights the way. Marked foes take 50% more damage for 2s, then the mark heals nearby allies for 18 HP."
}
# Title, matter, role, partner, hybrid name, petal colour.
const FLORA := {
	"light_plant":["Light Plant","glow","Permanent light","briar","Lantern Imp","ffcf56"],
	"pumpkin":["Hardened Pumpkin","shell","High-health barrier","mottle","Shellback","f49a36"],
	"melon":["Spittermelon","pulp","Shoots in light","skipper","Pip Archer","95be46"],
	"balm":["Rosebalm","nectar","Heals nearby player","leech","Rose Sprite","f07b91"],
	"loom":["Loomfern","silk","Nearby plant effects +5%","skipper","Silk Runner","6cd9bc"],
	"hazel":["Honeyhazel","sap","Turns foes into grass every 20s","stag","Orchard Hart","ffd477"],
	"burr":["Burr Crown","barb","Four orbiting contact thorns","mottle","Spine Hound","ca79ab"],
	"reed":["Glass Reed","dew","Regenerates health nearby","queen","Glasswing","72cef0"],
	"bell":["Stormbell","chime","Calls lightning, even in darkness","skipper","Thunder Finch","a49bee"],
	"coal":["Coalroot","ember","Breathes cinders for 5 seconds","maw","Ash Cub","ee6c40"],
	"flare":["Sunspire","ray","Light and a growing aura when struck","briar","Sun Wisp","ffad57"]
}
# Title, remains, component, HP, speed, damage, reach, blast radius, colour.
const GAME := ["chicken","boar","crab"]
const ALTERNATES := {"quiller":"melon","axolotl":"flare"}
const HYBRIDS := {
	"witch":{"title":"Witch's Hat","plant":"hazel","foe":"mottle","color":"c68aea"},
	"ghost":{"title":"Bell Ghost","plant":"bell","foe":"frost_maw","color":"7aeaff"}
}
const REGIONAL := ["leech","frost_maw","axolotl"]
# Base silhouettes and collision bodies. Elite multipliers build on these.
const BODY_SIZE := {
	"gardener":1.35,"mottle":1.4, "skipper":1.2, "quiller":0.95, "leech":0.85,
	"frost_maw":1.15, "axolotl":0.9, "boar":1.1
}
const FAUNA := {
	"lantern_moth":["Lantern Moth","wing","",40,150,0,230,65,"a0ffe5"],
	"piper":["Hollow Piper","husk","",60,142,0,240,30,"daa6fa"],
	"gardener":["Night Gardener","night_seed","",220,136,18,86,62,"ffd259"],
	"rootbreaker":["Rootbreaker","carapace","",100,120,14,56,31,"ffbc56"],
	"crab":["Swamp Crab","crab_meat","",22,120,0,0,0,"ff8057"],
	"chicken":["Chicken","chicken_meat","",16,153,0,0,0,"ffda91"],
	"boar":["Boar","boar_meat","",64,158,16,44,33,"96634e"],
	"quiller":["Quillback","spines","needle",36,145,10,225,19,"e5ae64"],
	"leech":["Leech","leech_sac","ichor",28,159,5,30,25,"8bc455"],
	"frost_maw":["Frost Maw","frost_eye","rime",96,145,25,198,69,"8dddff"],
	"axolotl":["Burning Axolotl","fire_gill","spark",24,164,9,46,34,"ff7646"],
	"briar":["Briar","husk","core",48,76,16,42,32,"df6743"],
	"skipper":["Skipper","wing","quill",52,119,10,158,26,"63b8c4"],
	"mottle":["Mottle","carapace","plate",120,51,20,96,40,"a98dce"],
	"stag":["Swamp Puppy","antler","crown",660,86,27,78,66,"9ccd56"],
	"queen":["Rimefang","veil","pearl",780,65,18,196,53,"67dfca"],
	"maw":["Pyretusk","fang","cinder",1260,53,33,98,83,"ff743e"]
}
const PANELS := ["wall_kit","stone_wall","door_kit"]
const FLOORS := ["wood_floor","stone_floor"]
const KITS := {"wall_kit":"Timber Wall","stone_wall":"Stone Wall","door_kit":"Timber Door","wood_floor":"Wood Floor","stone_floor":"Stone Floor","kitchen_kit":"Cooking Station","fire_kit":"Campfire","bench_kit":"Workbench","lab_kit":"Deconstructor","chest_kit":"Chest","plant_box":"Plant Box"}
const CONTAINERS := ["chest_kit","plant_box"]
const BOX_RADIUS := 240.0

# All registered non-boss species join roaming and wave pools.
const TRACKABLE := ["briar","skipper","mottle","quiller","leech","frost_maw","axolotl","stag","queen","maw"]
const WILD := ["briar","skipper","mottle","quiller"]
static var COMMON := FLORA.keys().filter(func(id: String) -> bool:
	for pool in SPECIAL:
		if id in pool:
			return false
	return true)
static var EXTRA := FLORA.keys().filter(func(id: String) -> bool: return id not in ["light_plant","pumpkin","melon"])

# Optional traits reuse existing mechanics without adding a branch to the garden.
const TRAITS := {
	"light_plant":{"hp":32,"light":true}, "flare":{"hp":40,"light":true},
	"pumpkin":{"hp":96}, "melon":{"hp":36,"range":220,"needs_light":true},
	"bell":{"hp":52,"range":220,"night_fire":true}, "burr":{"hp":68,"range":68},
	"balm":{"hp":38,"heal":3}, "reed":{"hp":42,"heal":5},
	"loom":{"hp":42,"aura":160}, "hazel":{"hp":45,"hex":180},
	"coal":{"hp":60}
}

# Terrain, map and spawn clearance share these bends.
static var TRAILS: Array = preload("res://scripts/world_layout.gd").data["TRAILS"]

static func trail_distance(p: Vector2) -> float:
	var best := INF
	for route in TRAILS:
		for i in range(1,route.size()):
			var a: Vector2 = route[i-1]
			var b: Vector2 = route[i]
			if Rect2(a,b-a).abs().grow(100).has_point(p):
				best = minf(best,Geometry2D.get_closest_point_to_segment(p,a,b).distance_to(p))
	return best

# Keep the through trail and north/south approaches open during world generation.
static func travel_lane(p: Vector2) -> bool:
	return trail_distance(p)<68

# Shared by the terrain bake and movement. Leave hummocks for the grove and cache.
const ISLAND := Vector2(-1800,-4590)
static var flood := {}
static func build_flood() -> void:
	flood.clear()
	var home := Vector2(-1940,-5280)
	var basin := FastNoiseLite.new()
	basin.seed = 7346
	basin.frequency = 0.00145
	basin.fractal_octaves = 4
	basin.fractal_gain = 0.38
	for row in range(int(BOUNDS.position.y/8),int(BOUNDS.end.y/8)):
		var y := row*8.0+4
		var t := (y-home.y)/(2230.0 if y<home.y else 1660.0)
		var width := sqrt(maxf(0,1-t*t))*(1560+130*sin(y/168)+54*cos(y/57)+16*sin(y/13))
		var x := home.x+155*t+100*sin(y/289)+47*sin(y/76)
		var spans := []
		var east := bank(0,y)
		var start := INF
		for col in range(int(BOUNDS.position.x),int(east)+16,8):
			var shore := smoothstep(east-420,east,col)
			var lake := width>0 and absf(col-x)<width
			var wet := lake or (col<east and basin.get_noise_2d(col,y*1.19)>-0.014+shore*0.45)
			if wet and start==INF:
				start = col
			elif not wet and start!=INF:
				if col-start>=24:
					spans.append(Vector2(start,col))
				start = INF
		for island in [ISLAND,Vector2(-2500,-5120),Vector2(-2410,-4010),Vector2(-2840,-5690),Vector2(-940,-5350),Vector2(-1220,-4350),Vector2(-3140,-6740),Vector2(-2080,-2600),Vector2(-1740,-770)]:
			var dy: float = (y-island.y)/176.0
			if absf(dy)>=1:
				continue
			var r := (224+18*sin(y/26)+7*cos(y/7))*sqrt(1-dy*dy)
			var next := []
			for span in spans:
				if span.x<island.x-r:
					next.append(Vector2(span.x,minf(span.y,island.x-r)))
				if span.y>island.x+r:
					next.append(Vector2(maxf(span.x,island.x+r),span.y))
			spans = next
		flood[row] = spans

# Split only sprite pixels at the surface. Transparent margins stay clear.
static func wet_sprite(view: CanvasItem,texture: Texture2D,rect: Rect2,source: Rect2,tint := Color.WHITE,surface := 1.0) -> void:
	var bottom := rect.end.y
	var ratio := source.size.y/rect.size.y
	var y := rect.position.y
	for edge in [surface,surface+4,bottom]:
		var h := minf(edge,bottom)-y
		if h<=0:
			continue
		var color := tint
		if y>=surface:
			color *= Color(0.64,0.94,0.84,0.58 if y<surface+4 else 0.28)
		view.draw_texture_rect_region(texture,Rect2(rect.position.x,y,rect.size.x,h),Rect2(source.position.x,source.position.y+(y-rect.position.y)*ratio,source.size.x,h*ratio),color)
		y += h
		if y>=bottom:
			break

static func waterline(view: Node2D,radius: int) -> void:
	view.draw_rect(Rect2(-radius+3,-3,radius-5,2),Color("b2d49bb8"))
	view.draw_rect(Rect2(3,3,radius-2,2),Color("93bda9aa"))

static func flooded(p: Vector2) -> bool:
	for span in flood.get(floori(p.y/8),[]):
		if p.x>=span.x and p.x<span.y:
			return true
	return false

static var shallows := {}
static func wading(p: Vector2) -> bool:
	var strip: Rect2 = shallows.get(floori(p.y/12),Rect2())
	if strip.has_point(p):
		return true
	var d: Vector2 = p-LAIRS[0]
	return (d-LILY).length_squared()>5476 and (flooded(p) or (d.length_squared()<270400 and d.length()<rim("stag",d.angle())+17))

# Swamp and ash divide along Y. Frost divide along X.
static var DIVIDES: Array = preload("res://scripts/world_layout.gd").data["DIVIDES"]

static func bank(i: int,t: float) -> float:
	var points: Array = DIVIDES[i]
	for j in range(1,points.size()):
		var a: Vector2 = points[j-1]
		var b: Vector2 = points[j]
		if i!=1:
			a = Vector2(a.y,a.x)
			b = Vector2(b.y,b.x)
		if t<=b.x:
			return lerpf(a.y,b.y,clampf((t-a.x)/(b.x-a.x),0,1))
	return points.back().y if i==1 else points.back().x

const RIME_REST := Vector2(0,-286)

static func resting_point(id: StringName,center: Vector2) -> Vector2:
	match id:
		"stag": return center+PUPPY_REST
		"queen": return center+RIME_REST
	return center

const ICE_GATE := 455.0
# Longest span including the encounter tolerance on both sides.
static func ice_span() -> float:
	return 2.0*(rim("queen",0.0)+15.0)

static func ice_ray(actor: Node2D,ray: Vector2) -> float:
	var low := 0.0
	var high := ice_span()
	for i in 11:
		var mid := (low+high)*0.5
		var p: Vector2 = actor.position+ray*mid
		var offset: Vector2 = p-actor.home
		if offset.length()<=rim("queen",offset.angle()) and (actor.home!=CAVE or offset.y<=ICE_GATE):
			low = mid
		else:
			high = mid
	return low

const PING_SECONDS := 10.0
const CAVE := Vector2(7400,-11000)
const RETURN_LADDER := CAVE+Vector2(0,1090)

static func in_cave(p: Vector2) -> bool:
	return Rect2(CAVE-Vector2(620,560),Vector2(1240,1740)).has_point(p)

static func playable(p: Vector2) -> bool:
	return BOUNDS.has_point(p) or in_cave(p)

static func surface(p: Vector2) -> Vector2:
	return LAIRS[1] if in_cave(p) else p

static func home(i: int) -> Vector2:
	return CAVE if i==1 else LAIRS[i]

static func region(p: Vector2) -> int:
	if in_cave(p):
		return 1
	if p.x>=bank(2,p.y):
		return 2
	if p.x>=bank(0,p.y) and p.y<bank(1,p.x):
		return 1
	return 0

static func habitat(id: String) -> String:
	if id in ["lantern_moth","piper","gardener","rootbreaker"]:
		return "Night raids"
	if id=="crab":
		return REGIONS[0]
	for i in 3:
		if id in SPECIAL[i] or id==BOSSES[i] or id==REGIONAL[i]:
			return REGIONS[i]
	return "All regions"

static func hybrid(id: String) -> String:
	return "ally_"+id

static func common_plant(rng: RandomNumberGenerator) -> String:
	var weights := PackedFloat32Array()
	for id in COMMON:
		weights.append(0.18 if id in ["balm","loom"] else 1.0)
	return COMMON[rng.rand_weighted(weights)]

static func plant_roll(area: int,rng: RandomNumberGenerator) -> String:
	var pool: Array = COMMON
	var roll := rng.randf()
	if roll<0.24:
		pool = SPECIAL[area]
	elif roll<0.26:
		pool = SPECIAL[(area+rng.randi_range(1,2))%3]
	var weights := PackedFloat32Array()
	for id in pool:
		weights.append(0.22 if id in ["balm","loom","hazel","reed","bell","flare"] else 1.0)
	return pool[rng.rand_weighted(weights)]
