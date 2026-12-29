extends RefCounted

enum Kind { NONE, SWIFT, REGENERATING, FRENZIED, ELECTRIC, EMBER, VOLATILE, CURSED }

const MAX_TRAITS := 3

# Independent per attacker. Thresholds are cumulative probabilities of at least 1, 2, 3.
static func chances(day: int, wave: int) -> Vector3:
	if day==1 and wave==1:
		return Vector3.ZERO
	var first := minf(0.70,0.15+0.04*(day-1)+0.05*(wave-1))
	var second := minf(0.28,0.03*(day-3)+0.015*(wave-1)) if day>=4 else 0.0
	var third := minf(0.10,0.01*(day-8)+0.005*(wave-1)) if day>=9 else 0.0
	return Vector3(first,second,third)

static func roll(day: int, wave: int, rng: RandomNumberGenerator) -> int:
	var odds := chances(day,wave)
	if odds.x<=0:
		return 0
	var draw := rng.randf()
	if draw>=odds.x:
		return 0
	var count := 1+int(draw<odds.y)+int(draw<odds.z)
	var tier := day+wave-2
	var limit := Kind.ELECTRIC if tier==1 else (Kind.VOLATILE if tier==2 else Kind.CURSED)
	var pool := range(1,limit+1)
	var mask := 0
	for i in count:
		mask |= bit(pool.pop_at(rng.randi_range(0,pool.size()-1)))
	return mask

static func bit(kind: int) -> int:
	return 1 << (kind-1) if kind>=1 and kind<=Kind.CURSED else 0

static func valid(mask: Variant) -> bool:
	if not mask is int or mask<0 or mask>=(1 << Kind.CURSED):
		return false
	var count := 0
	for i in Kind.CURSED:
		count += (mask >> i) & 1
	return count<=MAX_TRAITS

static func apply_mask(actor: CharacterBody2D, mask: int) -> void:
	if actor.boss or mask==0 or not valid(actor.trait_mask | mask):
		return
	var added: int = mask & ~actor.trait_mask
	actor.trait_mask |= added
	if added & bit(Kind.CURSED):
		actor.stats.health *= 3
		actor.stats.damage *= 2
		actor.life.maximum = actor.stats.health
		actor.life.current *= 3
	if added & bit(Kind.SWIFT):
		actor.stats.speed *= 1.3

static func cast(actor: CharacterBody2D, arena: Node2D) -> void:
	if actor.has_trait(Kind.ELECTRIC):
		arena.barrage.launch("lightning",actor.position,arena.player.position,8.0)
	if actor.has_trait(Kind.EMBER):
		arena.barrage.launch("embers",actor.position,actor.target,6.0)

# Pixel art shared by the projectiles and attached body details.
const MARKS := {
	"fire":["...r...","...rr..",".r.ro..",".roror.","rroo.rr","rooyo.r","royyorr",".oywyo.","..oyo.."],
	"shard":["..p..",".pvp.",".vwp.","pvwwp",".pvp.",".pvp.","..p.."],
	"crest":["...p...","..pvp..","..vwp..","ppvwwpp","pvvwvvv",".pvvvp.","..ppp.."],
	"horn":[".....s","....sd","....sd","...ssd","..swd.","dswsd.","dssd..","ddd..."],
	"collar":["g...l...g","gl.gwg.lg",".glwlwlg.",".gggwggg.","...ggg..."]
}
const PALETTE := {"w":"f8ffff","r":"cb2917","o":"ff7518","y":"ffdf44","g":"128545","l":"92ff65","p":"881abe","v":"fc67ff","d":"c10c35","s":"ff697d"}
static var stamps := {}

static func stamp(view: Node2D, key: String, center: Vector2, flip: bool = false, opacity: float = 1.0) -> void:
	if not stamps.has(key):
		var rows: Array = MARKS[key]
		var img := Image.create(rows[0].length()+2,rows.size()+2,false,Image.FORMAT_RGBA8)
		for outline in [true,false]:
			for y in rows.size():
				for x in rows[y].length():
					var glyph: String = rows[y][x]
					if glyph==".":
						continue
					var p := Vector2i(x+1,y+1)
					if outline:
						for step in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
							img.set_pixelv(p+step,Color("21162fc4"))
					else:
						img.set_pixelv(p,Color(PALETTE[glyph]))
		stamps[key] = ImageTexture.create_from_image(img)
	var tex: Texture2D = stamps[key]
	var size := tex.get_size()*2
	view.draw_texture_rect(tex,Rect2((center-size*0.5).round(),Vector2(-size.x if flip else size.x,size.y)),false,Color(1,1,1,opacity))

# The crest sits between the horns. Flames flank the collar, below the arcs.
static func adorn(view: Node2D, actor: CharacterBody2D, t: float, bob: float) -> void:
	var top := -14.0
	var radius := 15.0
	match actor.species:
		"frost_maw":
			top = -24
			radius = 21
		"leech":
			top = -11
			radius = 20
		"skipper","axolotl":
			radius = 23
		"quiller":
			radius = 17
	top += bob
	if actor.has_trait(Kind.VOLATILE):
		stamp(view,"crest",Vector2(0,top),false,0.87+0.13*sin(t*7))
	if actor.has_trait(Kind.REGENERATING):
		stamp(view,"collar",Vector2(0,8+bob),false,0.88+0.12*sin(t*4))
	for side: int in [-1,1]:
		if actor.has_trait(Kind.FRENZIED):
			stamp(view,"horn",Vector2(side*14,top+1),side<0)
		if actor.has_trait(Kind.ELECTRIC):
			var tick := floori(t*9)+side
			var x := side*(maxf(radius+3.0,24.0) if actor.has_trait(Kind.FRENZIED) else radius+3.0)
			var y := minf(-10,top*0.6)
			var bolt := PackedVector2Array([Vector2(x-side*1,y-5),Vector2(x+side*(4+tick%3),y-1),Vector2(x,y),Vector2(x+side*4,y+4),Vector2(x-side*4,y+5),Vector2(side*(radius-3),-5)])
			view.draw_polyline(bolt,Color("235de8"),4)
			view.draw_polyline(bolt,Color("bdfbff"),2)

# Precompute a loop of pixel flames. A short foreground layer leaves faces readable.
static var flames := {}

static func blaze(view: Node2D, actor: CharacterBody2D, t: float, bob: float, front: bool) -> void:
	var frame := floori(t*12)%12
	var key := frame+int(front)*12
	if not flames.has(key):
		var img := Image.create(24,22,false,Image.FORMAT_RGBA8)
		var phase := frame*TAU/12
		for x in 24:
			var side := absf(x-11.5)/11.5
			var wave := sin(x*1.44+phase)+0.55*sin(x*2.8-phase*2)
			var high := 15+wave*3.3-12*pow(side,5)
			if front:
				high = 2+side*side*(7+wave*3)-6*pow(side,9)
			var bottom := roundi(4*pow(side,3)+0.6*sin(x+phase))
			for y in range(maxi(0,bottom),ceili(high)):
				var shift := roundi(sin(phase+x*0.25+y*0.31)*y*0.1)
				var px := x+shift
				if px<0 or px>=24:
					continue
				var heat := (high-y)/high
				var ink := Color("c82617") if heat<0.21 else Color("ff5813") if heat<0.48 else Color("ffab19") if heat<0.76 else Color("fff398")
				if y==bottom:
					ink = Color("ff7019")
				if front and side<0.52:
					ink.a = 0.62
				img.set_pixel(px,21-y,ink)
		flames[key] = ImageTexture.create_from_image(img)
	var width := 54 if actor.species in ["axolotl","leech","frost_maw","skipper"] else 42
	var height := 52 if actor.species=="frost_maw" else 42
	view.draw_texture_rect(flames[key],Rect2(-width*0.5,11+bob-height,width,height),false)
	if not front:
		for i in 4:
			var age := fmod(t*1.5+i*0.31,1.0)
			var p := Vector2((1 if i%2 else -1)*(width*0.4+3*sin(t*6+i)),-6-age*(height-15))
			view.draw_rect(Rect2(p.round(),Vector2(2,3)),Color("ffbc36",1-age))
