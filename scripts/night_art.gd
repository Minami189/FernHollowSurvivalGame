extends RefCounted

# Two world units per pixel. The luminous abdomen sits opposite the bite.
const Atlas = preload("res://scripts/atlas.gd")
const INK := {"#":"271c32","b":"653549","c":"a55738","o":"e68b41","y":"ffcc65","w":"fffac1","g":"bbeb59","a":"5da64e","v":"834388","p":"d472a6","s":"665589","t":"53bdbd","l":"adffdf"}
const SHELL := [
"........####.......",
"......##wggy##.....",
".....#agwwggga#....",
"..##.##aagga##.##..",
".#bc###bbbbbb###cb#",
".#b#boyyoooyyoc#b#.",
"..##oyoocbcooyo##..",
"..#cyocbb#bbcooc#..",
".##ooccbb#bbccoo##.",
"#b#yocccbbbbbccoc#b#",
"##b#coyyoooyyocc#b##",
"...##occcbcccco##...",
".##.#b###b###bb#.##.",
"#bc###ww###ww###cb#.",
"##..##yy#b#yy##..##.",
".....##bbbbb##......",
".......#####........"]
const MOTH := [
"....#.......#....",
".##..#.....#..##.",
"#ll##.#####.##ll#",
"#lttt#vvpv#ttttl#",
"#twwt#w#w#ttwwt#",
".#lyt#yyy#ttyl#.",
".#ttt#wyy#tttt#.",
"..##v#wgy#vv##..",
".#vlv#gyg#vlv#..",
".#lt#.#y#.#tl#..",
"..##...#...##..."]
const PIPER := [
"........##.....",
".....###g#..##.",
"....#ggga###a#.",
"...#abbbbaa##..",
"..#byyoocco#...",
".#oy#cooc#co#..",
".#oc##bc##co#..",
"..#cy#bb#oc#...",
"...#bccccb#....",
"..#vp####pv#...",
".#pvv#yy#vvv#..",
".#vs#oyyo#sv#..",
"..###osso###...",
"...#b#..#b#...."]
const GARDENER := [
"...#.....#.....#...",
"..#g#.###g###.#g#..",
".#ag##ab#gbga##ga#.",
"..#agbbbyyybbbga#..",
".#aa#ocoywyoco#aa#.",
"..##ocbbbybbbco##..",
"..#b###########b#..",
".##b#yy#####yy#b##.",
"#gg##ww#####ww##gg#",
"#aaab###obo###baaa#",
".#gacobbb#bbbcobg#.",
"..#ab#ocy#yco#ba#..",
".#bc#v#byyyb#v#cb#.",
".#oo#vv#obo#vv#oo#.",
"#cc##vb##y##bv##cc#",
"##b##bb#.#.#bb##b##",
"..#.#oo#...#oo#.#..",
"...####.....####..."]
static var textures := {}

static func sprite(key: String,rows: Array) -> Texture2D:
	if not textures.has(key):
		var w := 0
		for line in rows:
			w = maxi(w,line.length())
		var image := Image.create(w,rows.size(),false,Image.FORMAT_RGBA8)
		for y in rows.size():
			for x in rows[y].length():
				var k: String = rows[y][x]
				if k!=".":
					image.set_pixel(x,y,Color(INK[k]))
		textures[key] = ImageTexture.create_from_image(image)
	return textures[key]

const PORTRAITS := {"rootbreaker":SHELL,"lantern_moth":MOTH,"piper":PIPER,"gardener":GARDENER}

static func portrait(canvas: Control,center: Vector2,kind: String,known: bool) -> void:
	var icon := sprite("portrait_"+kind,PORTRAITS[kind])
	var accent := Color(Atlas.FAUNA[kind][8]) if known else Color("e0bb87")
	canvas.draw_circle(center,22,Color("21151c"))
	canvas.draw_circle(center,21,accent)
	canvas.draw_circle(center,19,Color("523639") if known else Color("aa835f"))
	var extent := icon.get_size()*2
	canvas.draw_texture_rect(icon,Rect2(center-extent/2,extent),false,Color.WHITE if known else Color.BLACK)
	if not known:
		preload("res://scripts/hud_art.gd").label(canvas,center,"?",Color("ffe7ad"),15)

static func draw(v: Node2D,c: CharacterBody2D,motion: Vector2,bob: float,clock: float) -> void:
	var tint := Color.WHITE.lerp(Color(2,2,2),smoothstep(0.3,0.5,c.flash))
	v.draw_rect(Rect2(-16,2,32,6),Color("39223866"))
	if c.species!="rootbreaker":
		other(v,c,motion,bob,clock,tint)
		return
	var mark: Vector2 = c.special.mark
	if mark.is_finite():
		var point := (mark-c.position)/v.scale.x
		var pulse := roundf(sin(clock*9)*3)
		for side in [-1,1]:
			var tip := point+Vector2(side*(18+pulse),-13)
			v.draw_rect(Rect2(tip-Vector2(2,6),Vector2(5,12)),Color("6c252f"))
			v.draw_rect(Rect2(tip-Vector2(1,5),Vector2(3,10)),Color("ffbd4f"))
			v.draw_rect(Rect2(tip-Vector2(2+side*3,2),Vector2(5,4)),Color("ffbd4f"))
	var head: Vector2 = c.special.face
	v.draw_set_transform(motion+Vector2(0,bob-5),head.angle()-PI/2)
	for side in [-1,1]:
		var opening: float = 5+floorf(4*c.windup/c.stats.windup)
		var jaw := Vector2(side*opening,14)
		v.draw_rect(Rect2(jaw-Vector2(3,2),Vector2(6,10)),Color("271c32"))
		v.draw_rect(Rect2(jaw-Vector2(1,1),Vector2(2,8)),Color("ffcc65"))
		v.draw_rect(Rect2(jaw+Vector2(-2-2*side,5),Vector2(4,3)),Color("ffcc65"))
	v.draw_texture_rect(sprite("shell",SHELL),Rect2(-20,-17,40,34),false,tint)
	v.draw_set_transform(Vector2.ZERO)

static func other(v: Node2D,c: CharacterBody2D,motion: Vector2,bob: float,clock: float,tint: Color) -> void:
	var d: Dictionary = c.special
	var canvas := v.scale.x
	match c.species:
		"lantern_moth":
			if c.windup>0 or d.left>0:
				var at: Vector2 = ((c.target if c.windup>0 else d.patch)-c.position)/canvas
				var active: bool = d.left>0
				v.draw_circle(at,65,Color("86ffc854" if active else "acffd31f"))
				v.draw_arc(at,65,0,TAU if active else TAU*(1-c.windup),32,Color("bbffdd"),2)
				for i in 16:
					var p := at+Vector2.RIGHT.rotated(i*2.4+clock*0.55)*sqrt(i+1)*15
					v.draw_rect(Rect2(p.round(),Vector2(3,3)),Color("ddff98"))
			var lift := roundf(sin(clock*6)*3)
			var w := 28+roundf(sin(clock*17)*7)
			v.draw_circle(Vector2(0,-12+lift),23,Color("d2ff8930"))
			v.draw_texture_rect(sprite("moth",MOTH),Rect2(-w/2,-24+lift,w,22),false,tint)
		"piper":
			if (c.windup>0 or d.call>0) and not d.escort.is_empty():
				var ally := c.get_parent().get_node_or_null(NodePath(d.escort))
				if ally and ally.get("species") in Atlas.WILD:
					var end: Vector2 = (ally.position-c.position)/canvas
					var start := Vector2(4,-8)
					v.draw_line(start,end,Color("bf7be788"),2)
					for i in 5:
						var p := start.lerp(end,fposmod(clock*0.66+i*0.2,1.0))
						v.draw_rect(Rect2(p,Vector2(4,4)),Color("ffd1fb"))
			v.draw_texture_rect(sprite("piper",PIPER),Rect2(-15,bob-22,30,28),false,tint)
			v.draw_rect(Rect2(-2,-9+bob,20,5),Color("321b33"))
			v.draw_rect(Rect2(-1,-8+bob,18,2),Color("ffd166"))
			if c.windup>0:
				v.draw_arc(Vector2(17,-7),5+fmod(clock*19,12),-0.8,0.8,8,Color("fcbfff"),2)
		"gardener":
			for point in d.buds:
				var mid: Vector2 = (point-c.position)/canvas
				var axis := Vector2.DOWN if d.vertical else Vector2.RIGHT
				v.draw_line(mid-axis*59/canvas,mid+axis*59/canvas,Color("ec955cac"),4)
				if d.left>4:
					v.draw_circle(mid,10,Color("57243c"))
					v.draw_circle(mid,7,Color("fd6547"))
					v.draw_circle(mid-Vector2(2,2),3,Color("fff59c"))
				else:
					for i in range(-5,6):
						var at := mid+axis*i*11/canvas
						v.draw_rect(Rect2(at-Vector2(6,10),Vector2(12,15)),Color("282035"))
						v.draw_rect(Rect2(at-Vector2(4,8),Vector2(8,10)),Color("52683a"))
						v.draw_rect(Rect2(at-Vector2(3,10),Vector2(6,4)),Color("a8bd50"))
						v.draw_rect(Rect2(at-Vector2(2,14),Vector2(3,5)),Color("ffd184"))
			v.draw_texture_rect(sprite("gardener",GARDENER),Rect2(motion+Vector2(-19,bob-29),Vector2(38,36)),false,tint)

static func tracks(arena: Node2D,scout: Dictionary) -> void:
	var time := Time.get_ticks_msec()*0.004
	if scout.has("lure"):
		var at: Vector2 = scout.lure
		for i in 3:
			var phase := fposmod(time*0.4+i/3.0,1)
			arena.draw_arc(at,13+phase*54,0,TAU,24,Color(1,0.71,0.46,1-phase),2)
		arena.draw_rect(Rect2(at-Vector2(6,6),Vector2(12,12)),Color("633442"))
		arena.draw_rect(Rect2(at-Vector2(4,4),Vector2(8,8)),Color("ff985a"))
	if arena.survival.night or not scout.has("point") or scout.done:
		return
	var at: Vector2 = scout.point
	if arena.player.position.distance_to(at)>710:
		return
	for i in 6:
		var paw := at+Vector2(-40+13*(i%2),54+i*13)
		arena.draw_rect(Rect2(paw-Vector2(4,1),Vector2(8,5)),Color("5a392c"))
		for toe in [-1,0,1]:
			arena.draw_rect(Rect2(paw+Vector2(toe*4-1,-6+absf(toe)),Vector2(3,3)),Color("5a392c"))
	var hint := at+Vector2(0,-64+roundf(3*sin(time)))
	arena.draw_rect(Rect2(hint-Vector2(6,6),Vector2(12,12)),Color("623734"))
	arena.draw_rect(Rect2(hint-Vector2(4,4),Vector2(8,8)),Color("ffe781"))
