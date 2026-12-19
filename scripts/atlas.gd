extends RefCounted

const AIM_LOCK_SECONDS := 0.30
const BOUNDS := Rect2(-3200,-1440,8000,3840)
const REGIONS := ["Mirewood","Honeyfen","Cinder Vale"]
const ICE_ARENA_SCALE := 1.3

static func arena_scale(species: String) -> float:
	return ICE_ARENA_SCALE if species=="queen" else 1.0

const LAIRS := [Vector2(-2680,-1000),Vector2(4400,-1050),Vector2(4360,1880)]
const VAULTS := [Vector2(-1530,0),Vector2(3370,45),Vector2(2580,1740)]
const GROVES := [
	Vector2(-1840,-840),Vector2(-1610,-440),Vector2(-2580,1260),Vector2(-1900,2080),
	Vector2(2320,-1120),Vector2(3020,-1080),Vector2(3740,-440),
	Vector2(2230,1760),Vector2(3020,1540),Vector2(4260,1180)
]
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
	"hazel":"Grass shield • 2 s immunity, 20 s cooldown",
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
	[Vector2(-3020,1010),Vector2(-2490,858),Vector2(-1990,808),Vector2(-1740,526),Vector2(-1380,475),Vector2(-738,480),Vector2(-659,756),Vector2(-480,836),Vector2(-243,786),Vector2(0,480)],
	[Vector2(-738,480),Vector2(-770,132),Vector2(-514,-35),Vector2(-180,64),Vector2(-124,332),Vector2(0,480)],
	[Vector2(-1740,526),Vector2(-1910,238),Vector2(-1897,-72),Vector2(-1732,-317),Vector2(-1890,-688),Vector2(-2345,-827),Vector2(-2500,-862)],
	[Vector2(800,0),Vector2(760,-171),Vector2(476,-253),Vector2(431,-481),Vector2(633,-676),Vector2(809,-871),Vector2(1047,-968),Vector2(1260,-1048)],
	[Vector2(760,-171),Vector2(1051,-151),Vector2(1327,-266),Vector2(1436,-566),Vector2(1396,-856),Vector2(1260,-1048)],
	[Vector2(2160,480),Vector2(2370,470),Vector2(2540,529),Vector2(2790,550),Vector2(2960,550),Vector2(3090,459),Vector2(3480,480),Vector2(3750,331),Vector2(3895,13)],
	[Vector2(2160,480),Vector2(2360,208),Vector2(2390,-246),Vector2(2645,-358),Vector2(2988,-186),Vector2(3090,459)],
	[Vector2(2988,-186),Vector2(3560,-292),Vector2(3708,-792),Vector2(3998,-1010),Vector2(4195,-961)],
	[Vector2(3480,1120),Vector2(3345,1368),Vector2(3134,1546),Vector2(3204,1881),Vector2(3520,1950),Vector2(3740,1930),Vector2(3997,1726),Vector2(4175,1728)],
	[Vector2(3480,1120),Vector2(3660,1215),Vector2(3950,1298),Vector2(4065,1476),Vector2(3997,1726)],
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
	return (p.x>=0 and p.x<=2160 and absf(p.y-480)<76) or (absf(p.x-800)<46 and p.y>=-180 and p.y<1100) or (absf(p.x-3480)<48 and p.y>480 and p.y<1390) or trail_distance(p)<68

static func wading(p: Vector2) -> bool:
	var d: Vector2 = p-LAIRS[0]
	return d.length_squared()<129600 and d.length()<340+10*sin(d.x/36)+8*cos(d.y/28)

static func east(y: float) -> float:
	return 1850+150*sin(y/355.0)

static func south(x: float) -> float:
	return 750+150*sin(x/450.0)

static func region(p: Vector2) -> int:
	if p.x < east(p.y):
		return 0
	return 1 if p.y < south(p.x) else 2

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
