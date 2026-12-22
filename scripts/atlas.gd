extends RefCounted

const AIM_LOCK_SECONDS := 0.30
const BOUNDS := Rect2(-300,-3360,10400,5000)
const REGIONS := ["Mirewood","Honeyfen","Cinder Vale"]
const ICE_ARENA_SCALE := 1.68
const LILY := Vector2(-104,-94)
const VENTS := [Vector2(-212,88),Vector2(126,215),Vector2(202,-135)]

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
	return offset.length()<=rim(actor.species,offset.angle())+15

static func arena_limit(actor: Node2D,p: Vector2,margin: float) -> Vector2:
	var offset: Vector2 = p-actor.home
	return actor.home+offset.limit_length(rim(actor.species,offset.angle())-margin)

const LAIRS := [Vector2(550,-2570),Vector2(5850,-2790),Vector2(9320,660)]
const VAULTS := [Vector2(1650,-2570),Vector2(4880,-2930),Vector2(7830,-350)]
const GROVES := [Vector2(1190,-2690),Vector2(440,-1100),Vector2(1810,-2270),Vector2(900,-2040),Vector2(3410,-2620),Vector2(4650,-1700),Vector2(5570,-2090),Vector2(6760,-690),Vector2(8150,-170),Vector2(9290,-1720)]
const SPECIAL := [["hazel","burr"],["reed","bell"],["coal","flare"]]
const BOSSES := ["stag","queen","maw"]
const ROLES := {
	"pumpkin":"Armored","burr":"Armored","coal":"Armored",
	"melon":"Ranged","reed":"Healer","bell":"Chain lightning",
	"light_plant":"Lantern","balm":"Medic","flare":"Solar",
	"loom":"Protector","hazel":"Guardian"
}
const PLANTED := {
	"light_plant":"Provides permanent light. Plant it along paths or near allies that need light to work.",
	"pumpkin":"Blocks approaching enemies and absorbs hits. Plant it in front of fragile allies.",
	"melon":"Fires seeds at a nearby enemy every 1.15 seconds while lit. Each hit deals 10 damage.",
	"balm":"Restores 3 HP to you every 2.5 seconds while you are nearby and the plant is lit.",
	"loom":"Boosts the effects of nearby plants by 5%. The bonus does not stack.",
	"hazel":"Turns a nearby enemy into grass for 4 seconds, interrupting its attack. Recharges in 20 seconds. Bosses are immune.",
	"burr":"Four orbiting thorns strike enemies on contact while the plant is lit.",
	"reed":"Restores 5 HP to you every 2.5 seconds while you are nearby and the plant is lit.",
	"bell":"Strikes nearby enemies with lightning for 10 damage per hit, even in darkness.",
	"coal":"Produces flint every 55 seconds in light. Breathes a stream of fire for 5 seconds at approaching enemies.",
	"flare":"Provides permanent light. When hit, it releases a growing circle of heat that damages enemies for 5 seconds."
}
const SKILLS := {
	"light_plant":"Lights the way without attacking or healing",
	"pumpkin":"Taunts nearby foes and slams when hit",
	"melon":"Fires seeds from a distance",
	"balm":"Heals 5 HP every 2 seconds",
	"loom":"Reduces incoming damage by 25%",
	"hazel":"Grass shield • 5 s immunity, 20 s cooldown",
	"burr":"Rolls and stuns every 10 s",
	"reed":"Heals the player and nearby allies",
	"bell":"Lightning jumps between up to 3 foes",
	"coal":"Bites, latches on and burns foes",
	"flare":"Lights the way and pulses 18 healing around a mark"
}
# Title, matter, role, partner, hybrid name, petal colour.
const FLORA := {
	"light_plant":["Light Plant","glow","Permanent light","briar","Lantern Imp","ffcf56"],
	"pumpkin":["Hardened Pumpkin","shell","High-health barrier","mottle","Shellback","f49a36"],
	"melon":["Spittermelon","pulp","Shoots in light","skipper","Pip Archer","95be46"],
	"balm":["Rosebalm","nectar","Heals nearby player","briar","Rose Sprite","f07b91"],
	"loom":["Loomfern","silk","Nearby plant effects +5%","skipper","Silk Runner","6cd9bc"],
	"hazel":["Honeyhazel","sap","Turns foes into grass every 20s","stag","Orchard Hart","ffd477"],
	"burr":["Burr Crown","barb","Four orbiting contact thorns","mottle","Spine Hound","ca79ab"],
	"reed":["Glass Reed","dew","Regenerates health nearby","queen","Glasswing","72cef0"],
	"bell":["Stormbell","chime","Calls lightning, even in darkness","skipper","Thunder Finch","a49bee"],
	"coal":["Coalroot","ember","Flint and a 5 s stream of cinders","maw","Ash Cub","ee6c40"],
	"flare":["Sunspire","ray","Light and a growing aura when struck","briar","Sun Wisp","ffad57"]
}
# Title, remains, component, HP, speed, damage, reach, blast radius, colour.
const GAME := ["chicken","boar"]
const ALTERNATES := {"quiller":"melon","leech":"balm","frost_maw":"bell","axolotl":"flare"}
const REGIONAL := ["leech","frost_maw","axolotl"]
const FAUNA := {
	"chicken":["Chicken","chicken_meat","",16,153,0,0,0,"ffda91"],
	"boar":["Boar","boar_meat","",64,158,16,44,33,"96634e"],
	"quiller":["Quillback","spines","needle",36,145,10,225,19,"e5ae64"],
	"leech":["Leech","leech_sac","ichor",32,159,5,30,25,"8bc455"],
	"frost_maw":["Frost Maw","frost_eye","rime",85,145,25,198,69,"8dddff"],
	"axolotl":["Burning Axolotl","fire_gill","spark",26,164,9,46,34,"ff7646"],
	"briar":["Briar","husk","core",48,76,16,42,32,"df6743"],
	"skipper":["Skipper","wing","quill",32,119,10,158,26,"63b8c4"],
	"mottle":["Mottle","carapace","plate",84,51,20,96,40,"a98dce"],
	"stag":["Swamp Puppy","antler","crown",660,86,27,78,66,"9ccd56"],
	"queen":["Rimefang","veil","pearl",780,65,18,196,53,"67dfca"],
	"maw":["Cinder Maw","fang","cinder",1260,53,33,98,83,"ff743e"]
}
const KITS := {"bench_kit":"Workbench","lab_kit":"Deconstructor","chest_kit":"Chest"}

# All registered non-boss species join roaming and wave pools.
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
	"coal":{"hp":60,"produce":"flint"}
}

# Terrain, map and spawn clearance share these bends.
const TRAILS := [
	[Vector2(790,480),Vector2(970,90),Vector2(1510,-60),Vector2(1730,-420),Vector2(2240,-700)],
	[Vector2(2240,-700),Vector2(1790,-920),Vector2(1610,-1260),Vector2(1440,-1260),Vector2(1280,-1260),Vector2(1430,-1620),Vector2(1110,-1860),Vector2(690,-1780),Vector2(390,-2090),Vector2(550,-2570)],
	[Vector2(550,-2570),Vector2(190,-2420),Vector2(20,-2000),Vector2(130,-1510),Vector2(470,-1190),Vector2(250,-620),Vector2(410,-620),Vector2(570,-620),Vector2(760,-320),Vector2(790,480)],
	[Vector2(1430,-1620),Vector2(1770,-2050),Vector2(1650,-2570),Vector2(1120,-2870),Vector2(550,-2570)],
	[Vector2(2240,-700),Vector2(2460,-1220),Vector2(2890,-1200),Vector2(2890,-1370),Vector2(2890,-1540),Vector2(3270,-1900),Vector2(3170,-2470),Vector2(3710,-2770),Vector2(4210,-2580),Vector2(4480,-2120),Vector2(4940,-1950),Vector2(5290,-2330),Vector2(5410,-2730),Vector2(5850,-2790)],
	[Vector2(5850,-2790),Vector2(6040,-2330),Vector2(5740,-1890),Vector2(5290,-1660),Vector2(4500,-1510),Vector2(3960,-1340),Vector2(3960,-1170),Vector2(3960,-1000),Vector2(3480,-820),Vector2(2940,-510),Vector2(2240,-700)],
	[Vector2(4480,-2120),Vector2(4690,-2690),Vector2(4880,-2930),Vector2(5220,-3070),Vector2(5850,-2790)],
	[Vector2(2240,-700),Vector2(2660,-150),Vector2(3320,50),Vector2(3780,550),Vector2(4540,620),Vector2(5240,320),Vector2(5530,-350),Vector2(5700,-350),Vector2(5870,-350),Vector2(6410,-520),Vector2(6730,-1140),Vector2(7230,-1420),Vector2(7950,-1220),Vector2(8370,-1610),Vector2(9040,-1310),Vector2(9450,-660),Vector2(9230,-240),Vector2(8760,-110),Vector2(8440,370),Vector2(8750,800),Vector2(9320,660)],
	[Vector2(9320,660),Vector2(8920,1210),Vector2(7960,1160),Vector2(7400,740),Vector2(6530,1060),Vector2(6110,860),Vector2(5940,860),Vector2(5770,860),Vector2(5000,1270),Vector2(3760,1170),Vector2(2710,830),Vector2(1750,710),Vector2(790,480)],
	[Vector2(7230,-1420),Vector2(7300,-780),Vector2(7830,-350),Vector2(8330,-600),Vector2(8760,-110)]
]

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

static func wading(p: Vector2) -> bool:
	var d: Vector2 = p-LAIRS[0]
	return d.length_squared()<270400 and d.length()<rim("stag",d.angle())+17 and (d-LILY).length()>74

# Swamp and ash divide along Y. Frost divide along X.
const DIVIDES := [
	[Vector2(2600,-3410),Vector2(2400,-2790),Vector2(2450,-2310),Vector2(2100,-1860),Vector2(1660,-1590),Vector2(1440,-1380),Vector2(1440,-1140),Vector2(930,-860),Vector2(410,-730),Vector2(410,-510),Vector2(-420,-350)],
	[Vector2(2290,-2390),Vector2(2490,-2220),Vector2(2700,-1610),Vector2(2790,-1370),Vector2(3000,-1370),Vector2(3400,-1480),Vector2(3860,-1170),Vector2(4060,-1170),Vector2(4600,-1390),Vector2(5370,-1500),Vector2(6250,-1730),Vector2(6600,-2300),Vector2(7240,-2540),Vector2(7630,-3170),Vector2(7730,-3460)],
	[Vector2(10200,-3410),Vector2(9090,-2830),Vector2(8320,-2520),Vector2(7520,-2330),Vector2(6490,-1660),Vector2(6130,-890),Vector2(5700,-450),Vector2(5700,-250),Vector2(5560,250),Vector2(5940,760),Vector2(5940,960),Vector2(5660,1690)]
]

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

static func region(p: Vector2) -> int:
	if p.x>=bank(2,p.y):
		return 2
	if p.x>=bank(0,p.y) and p.y<bank(1,p.x):
		return 1
	return 0

static func habitat(id: String) -> String:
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
