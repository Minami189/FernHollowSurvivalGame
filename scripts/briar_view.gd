extends Node2D

const Atlas = preload("res://scripts/atlas.gd")
const Art = preload("res://scripts/botanical_art.gd")
const BODY := [
	"....l.....l....",
	".l..gl...lg..l.",
	".gl..glllg..lg.",
	"..gggghhhgggg..",
	".ggbhhhhhoobgg.",
	"..bhhhhoooorb..",
	".bhoorrrroorrb.",
	".borbbbbbbbrab.",
	".brbyybbbyybab.",
	"..rbbbbbbbbba..",
	"..aabbaaabbaa..",
	"...bbb...bbb..."
]
const COLORS := {"l":"cee060","g":"447234","b":"512442","h":"ffbd65","o":"f27842","r":"c14143","a":"8a3244","y":"ffedaa"}
@onready var creature := get_parent()

var bars := Node2D.new()
var clock := 0.0
var pose_age := 0.0
var motion := preload("res://scripts/remote_motion.gd").new()
var trail := PackedVector2Array()
var sample_left := 0.0
var echoes_left := 0.0
var dash_marks: Array[Dictionary] = []
const ECHO_LIFE := 0.19
var call_delay := 1.0
var voice := AudioStreamPlayer2D.new()
var random := RandomNumberGenerator.new()

func _ready() -> void:
	voice.bus = "Game"
	add_child(bars)
	bars.draw.connect(draw_status)
	clock = random.randf_range(0,6)
	call_delay = random.randf_range(0.25,1.5)
	voice.stream = preload("res://assets/sounds/chitter.wav")
	voice.max_distance = 460
	voice.volume_db = -15
	add_child(voice)

func _process(delta: float) -> void:
	clock += delta
	if not motion.ticks.is_empty():
		# Guest replicas don't run enemy AI. Keep their visible position and
		# local hitbox together, leaving damage decisions on the server.
		pose_age = minf(0.085,pose_age+delta)
		creature.position = motion.advance(delta)
		creature.velocity = motion.velocity
		creature.swing = maxf(0,creature.swing-delta)
		if creature.windup>0:
			creature.windup = maxf(0.0001,creature.windup-delta*creature.attack_multiplier())
		creature.flash = maxf(0,creature.flash-delta)
	if creature.species=="skipper" and DisplayServer.get_name()!="headless":
		record_dash(delta)
	if creature.has_trait(creature.Traits.Kind.SWIFT):
		sample_left -= delta
		if sample_left<=0:
			sample_left = 0.035
			if creature.grass_time>0 or (not trail.is_empty() and trail[0].distance_to(creature.position)>50):
				trail.clear()
			trail.insert(0,creature.position)
			if trail.size()>6:
				trail.resize(6)
	if DisplayServer.get_name()!="headless" and creature.velocity.length()>1:
		call_delay -= delta
		if call_delay <= 0:
			voice.pitch_scale = random.randf_range(0.76,1.1)
			voice.play()
			call_delay = random.randf_range(2.4,5.5)
	queue_redraw()
	bars.queue_redraw()

func record_dash(delta: float) -> void:
	for i in range(dash_marks.size()-1,-1,-1):
		dash_marks[i].left -= delta
		if dash_marks[i].left<=0:
			dash_marks.remove_at(i)
	echoes_left -= delta
	if creature.charge.is_zero_approx() or echoes_left>0 or creature.grass_time>0:
		return
	echoes_left = 0.032
	dash_marks.append({"foot":creature.position,"left":ECHO_LIFE,"face":creature.attack_facing})

func paint_dash(cursed: bool) -> void:
	var id := "skipper_cursed" if cursed else "skipper"
	for mark in dash_marks:
		var offset: Vector2 = (mark.foot-creature.position)/scale.x
		if offset.length_squared()>180*180:
			continue
		var opacity: float = mark.left/ECHO_LIFE
		draw_set_transform(offset,0,Vector2(mark.face*1.14,0.86))
		Art.draw(self,id,Vector2(0,8),Vector2(2,2),Color(0.55,1.4,1.6,0.54*opacity))
	draw_set_transform(Vector2.ZERO)

# Small splinters of light work up through the soil before the main impact.
func cracked_ground(dir: Vector2,progress: float) -> void:
	var locked: bool = creature.aim_locked()
	var tint := Color("fbcdff") if locked else Color("bf73df")
	var across := dir.orthogonal()
	for i in 8:
		var amount := smoothstep(0.0,0.22,progress-i*0.067)
		if amount<=0:
			continue
		# Scatter the upturned soil inside the attack footprint. The irregular
		# offsets stay stable as the target moves, so the ground doesn't flicker.
		var chip := dir*(13+i*11)+across*sin(i*4.11)*8
		var flip := -1.0 if i%2 else 1.0
		Art.draw(self,"fault",chip+Vector2(0,4),Vector2(1.2,1),Color(1,1,1,amount))
		var spark := chip+Vector2(3*flip,-3-fposmod(progress*24+i*5,9))
		draw_rect(Rect2(spark.round(),Vector2(2,3)),Color(tint,amount))
		if locked and i%3!=0:
			Art.draw(self,"violet_spike",chip,Vector2(0.74,0.55*amount))

func brace_dust(dir: Vector2,progress: float) -> void:
	for i in 8:
		var age := fposmod(progress*2+i*0.31,1.0)
		var spot := -dir*(11+age*14)+dir.orthogonal()*((6+age*6)*(-1 if i%2 else 1))
		spot.y -= sin(age*PI)*5
		draw_rect(Rect2(spot.round(),Vector2(4,3)),Color("ffe1a2",(1-age)*progress))
	if creature.aim_locked():
		var tip := dir*16-Vector2(0,5)
		draw_rect(Rect2((tip-Vector2(4,1)).round(),Vector2(9,2)),Color("d5ffff"))
		draw_rect(Rect2((tip-Vector2(1,4)).round(),Vector2(2,9)),Color("ffffff"))

# The transform only affects the body. Keep warnings and bars in world space.
static func hit_pose(flash: float) -> Vector2:
	var t := clampf((0.5-flash)/0.19,0,1)
	var weight := sin(t*TAU)*(1-t)*0.20
	return Vector2(1+weight,1-weight)

func _draw() -> void:
	var c := creature
	if c.position.distance_squared_to(c.get_parent().player.position)>(2400000 if c.boss else 1100000):
		return
	var wet := Atlas.wading(c.position)
	if c.grass_time>0:
		draw_body("grass",6,Color.WHITE,wet)
		return
	if c.stunned>0 and not c.boss:
		for i in 3:
			var offset := Vector2.RIGHT.rotated(clock*5+i*TAU/3)*Vector2(13,4)
			draw_rect(Rect2(offset+Vector2(-2,-29),Vector2(5,4)),Color("ffef84"))
	var unit_scale := scale.x
	var p: Vector2 = (c.target-c.position)/unit_scale
	var direction := p.normalized()
	var motion := Vector2.ZERO
	var pose := Vector2.ONE
	if not dash_marks.is_empty():
		paint_dash(c.has_trait(c.Traits.Kind.CURSED))
	if (c.windup>0 or c.swing>0) and not c.attached:
		var progress: float = 1.0-c.windup/c.stats.windup
		var release: float = 1.0-c.swing/0.24
		motion = direction*(-5*progress if c.windup>0 else 8*sin(release*PI))
		if c.species=="mottle":
			if c.windup>0:
				draw_set_transform(Vector2.ZERO,0,Vector2.ONE/unit_scale)
				cracked_ground(direction,progress)
				draw_set_transform(Vector2.ZERO)
				motion = -direction*progress*4-Vector2(0,progress*5)
				pose += Vector2(-0.10,0.21)*progress
			else:
				var force := pow(1-release,2)
				pose += Vector2(0.23,-0.32)*force
				motion = direction*6*force
		elif c.species=="skipper":
			if c.windup>0:
				var brace := smoothstep(0,0.85,progress)
				motion = -direction*brace*8
				pose += Vector2(0.12,-0.25)*brace
				brace_dust(direction,progress)
			else:
				motion = Vector2.ZERO
		elif c.species=="frost_maw":
			var radius: float = c.stats.impact_radius/unit_scale
			draw_circle(p,radius,Color("47aff844"))
			if c.windup>0:
				motion = -direction*(3+5*progress)
				draw_arc(p,radius-4,-PI/2,-PI/2+TAU*maxf(0.01,progress),44,Color("dcffff"),3)
				for i in 6:
					var spark := Vector2.RIGHT.rotated(clock*3+i*TAU/6)
					draw_rect(Rect2((motion+Vector2(0,-13)+spark*(22-10*progress)).round(),Vector2(3,3)),Color("acfaff"))
			draw_arc(p,radius,0,TAU,44,Color("ffe28c" if c.aim_locked() else "b9f9ff"),2)
			for i in 12:
				var ray := Vector2.RIGHT.rotated(i*TAU/12)
				var rim := p+ray*radius*(1.0-progress)
				draw_line(rim,rim+ray*radius*0.26,Color("e6ffff"),3)
				if c.swing>0:
					var foot := p+ray*radius*0.8
					draw_colored_polygon(PackedVector2Array([foot+Vector2(-6,0),foot+Vector2(6,0),foot-Vector2(0,38*(1-release))]),Color("98e9ff"))
		elif c.species in ["lantern_moth","piper"] and not c.barrier:
			motion = Vector2.ZERO
		elif c.species=="quiller":
			if c.windup>0:
				preload("res://scripts/barrage.gd").warn(self,c.species,p.angle(),c.stats.reach/unit_scale,c.aim_locked())
		else:
			var radius: float = c.stats.reach/unit_scale
			var begin := p.angle()-1.1
			var end := begin+2.2*(progress if c.windup>0 else minf(1,release*2))
			if c.windup>0:
				draw_arc(Vector2.ZERO,radius,begin,begin+2.2,18,Color("752d34a0"),3)
				draw_arc(Vector2.ZERO,radius,begin,end,18,Color("ff9b62"),2)
			else:
				for i in 10:
					var a := lerpf(begin,end,i*0.1)
					draw_arc(Vector2.ZERO,radius,a,a+(end-begin)*0.1,4,Color(1,0.95,0.73,1-release),1+i*0.85)
	draw_set_transform(motion)
	var cursed: bool = c.has_trait(c.Traits.Kind.CURSED)
	var bob := roundf(sin(clock*(17 if c.velocity.length()>0 else 4))*(2 if c.species=="frost_maw" else 1))
	if c.has_trait(c.Traits.Kind.SWIFT) and dash_marks.is_empty():
		afterimages(motion,bob)
	if c.has_trait(c.Traits.Kind.EMBER):
		c.Traits.blaze(self,c,clock,bob,false)
	var color := Color(Atlas.FAUNA[c.species][8])
	var boss: bool = c.species in Atlas.BOSSES
	if boss:
		preload("res://scripts/guardian_view.gd").paint(self,c,clock)
	elif not c.special.is_empty():
		draw_set_transform(Vector2.ZERO)
		preload("res://scripts/night_art.gd").draw(self,c,motion,bob,clock)
	elif c.species in Art.SHAPES:
		var face: float = c.attack_facing if c.windup>0 or c.swing>0 else (-1.0 if c.velocity.x<0 else 1.0)
		if not wet:
			draw_rect(Rect2(-14,3,28,6),Color("51342b66"))
		var kick := hit_pose(c.flash)*pose
		if c.species=="skipper":
			if not c.charge.is_zero_approx():
				face = c.attack_facing
				kick *= Vector2(1.14,0.86)
				bob = 0
			elif c.windup>0:
				bob = 0
			else:
				bob += roundf(2*sin(clock*11))
		elif c.species=="leech" and c.velocity.length_squared()>1:
			kick.x += 0.08*sin(clock*17)
		draw_set_transform(motion,0,Vector2(face,1)*kick)
		var flash := smoothstep(0.36,0.5,c.flash)
		draw_body(c.species+("_cursed" if cursed else ""),8+bob,Color.WHITE.lerp(Color(5,5,5),flash),wet)
	else:
		draw_set_transform(motion,0,hit_pose(c.flash))
		if not wet:
			draw_rect(Rect2(-16,4,32,7),Color("51342b77"))
		var walking: bool = c.velocity.length()>1
		bob = roundf(sin(clock*18)) if walking else roundf(sin(clock*3.8))
		var blink := not walking and fmod(clock,3.7)<0.13
		var sway := roundf(sin(clock*3.8+0.7)*1.5)
		var skin := body_texture(c.species,color,blink,cursed,c.flash>0.42,wet)
		# Animate leaves, torso and feet separately without repainting every pixel.
		draw_texture_rect_region(skin,Rect2(-15+sway,-16+bob,30,6),Rect2(0,0,15,3))
		draw_texture_rect_region(skin,Rect2(-15,-10+bob,30,14),Rect2(0,3,15,7))
		draw_texture_rect_region(skin,Rect2(-15,4,30,4),Rect2(0,10,15,2))
	if wet and not boss:
		draw_set_transform(motion)
		var drift := roundf(sin(clock*5)*2)
		for side in [-1,1]:
			draw_rect(Rect2(side*(12+drift)-4,2,8,2),Color("bae2b6bb"))
			draw_rect(Rect2(side*(16-drift)-3,5,5,1),Color("94c6a9aa"))
	if c.trait_mask!=0:
		draw_set_transform(motion)
		if c.has_trait(c.Traits.Kind.EMBER):
			c.Traits.blaze(self,c,clock,bob,true)
		c.Traits.adorn(self,c,clock,bob)
	draw_set_transform(Vector2.ZERO)
	if c.origin=="wave" and c.trait_mask==0:
		for side in [-1,1]:
			draw_line(Vector2(side*21,-23),Vector2(side*18,-19),Color("ffbe70"),2)

static var skins := {}

static func body_texture(species: String,color: Color,blink: bool,cursed: bool,flash: bool,wet: bool) -> Texture2D:
	var variant := int(blink)+2*int(cursed)+4*int(flash)+8*int(wet)
	if not skins.has(species):
		skins[species] = {}
	if not skins[species].has(variant):
		var pixels := Image.create(15,12,false,Image.FORMAT_RGBA8)
		for y in BODY.size():
			for x in BODY[y].length():
				var key: String = BODY[y][x]
				if key != ".":
					var tint := Color(COLORS["b" if blink and key=="y" else key])
					if species!="briar" and key in ["o","h","r","a"]:
						tint = color.darkened(0.35 if key in ["a","r"] else 0.0)
					if cursed:
						tint = Art.monochrome(tint)
					if flash:
						tint = tint.lightened(0.4) if cursed else Color.WHITE
					if wet and y>=9:
						tint = tint.lerp(Color("70b29c"),0.45)
						tint.a = 0.68-(y-9)*0.2
					pixels.set_pixel(x,y,tint)
		skins[species][variant] = ImageTexture.create_from_image(pixels)
	return skins[species][variant]

static var echoes := {}

static func silhouette(id: String) -> Texture2D:
	if not echoes.has(id):
		var pixels: Image
		if id in Art.SHAPES:
			pixels = Art.sprite(id).get_image()
			for y in pixels.get_height():
				for x in pixels.get_width():
					if pixels.get_pixel(x,y).a>0:
						pixels.set_pixel(x,y,Color.WHITE)
		else:
			pixels = Image.create(23,12,false,Image.FORMAT_RGBA8)
			for y in BODY.size():
				for x in BODY[y].length():
					if BODY[y][x]!=".":
						pixels.set_pixel(x+4,y,Color.WHITE)
		echoes[id] = ImageTexture.create_from_image(pixels)
	return echoes[id]

func afterimages(offset: Vector2,bob: float) -> void:
	var tex := silhouette(creature.species)
	var facing: float = creature.attack_facing if creature.windup>0 or creature.swing>0 else (-1.0 if creature.velocity.x<0 else 1.0)
	var pulse := fmod(clock*1.8,1.0)
	var fiery: bool = creature.has_trait(creature.Traits.Kind.EMBER)
	var center := Vector2(0,8+bob-tex.get_height())
	for i: int in [1,0]:
		var age := (i+pulse)*0.5
		var lag := Vector2.ZERO
		if not trail.is_empty():
			lag = (trail[mini(roundi(age*5),trail.size()-1)]-creature.position)/scale.x
		var expansion := Vector2(1.36+age*0.58,1.22+age*0.48) if fiery else Vector2.ONE*(1.07+age*0.42)
		var extent := (tex.get_size()*2*expansion).round()
		var corner := (center+lag-offset*age-extent*0.5).round()
		extent.x *= facing
		draw_texture_rect(tex,Rect2(corner,extent),false,Color("69fff0",0.65*(1-age)))

func draw_body(id: String,foot: float,tint: Color,wet: bool) -> void:
	if not wet:
		Art.draw(self,id,Vector2(0,foot),Vector2(2,2),tint)
		return
	var texture := Art.sprite(id)
	var size := texture.get_size()
	Atlas.wet_sprite(self,texture,Rect2(-size.x,foot-size.y*2,size.x*2,size.y*2),Rect2(Vector2.ZERO,size),tint,2)

func draw_status() -> void:
	var c := creature
	var boss: bool = c.boss!=null
	if c.grass_time>0 or c.position.distance_squared_to(c.get_parent().player.position)>(2400000 if c.boss else 1100000):
		return
	var max_hp: float = c.life.maximum
	if boss:
		bars.draw_set_transform(Vector2(0,-60-preload("res://scripts/guardian_view.gd").label_shift(c)))
	if not boss:
		var lift := 13 if not c.special.is_empty() else 9 if c.species=="frost_maw" else 0
		if c.species in ["mottle","skipper","axolotl"]:
			lift = 12 if c.species=="mottle" and c.windup>0 else 6
		if c.trait_mask!=0:
			lift += 13 if c.has_trait(c.Traits.Kind.EMBER) else 9 if c.has_trait(c.Traits.Kind.FRENZIED) or c.has_trait(c.Traits.Kind.VOLATILE) else 4
		bars.draw_set_transform(Vector2(0,-lift))
	if not boss and (c.trait_mask!=0 or c.alerted or c.life.current < max_hp):
		bars.draw_rect(Rect2(-17,-24,34,5),Color("512442"))
		bars.draw_rect(Rect2(-16,-23,32*c.life.current/max_hp,3),Color("ff725e"))
	if c.windup > 0:
		if boss:
			bars.draw_set_transform(Vector2(59,-14))
		bars.draw_rect(Rect2(-2,-40,4,9),Color("ffe28c"))
		bars.draw_rect(Rect2(-2,-29,4,3),Color("ffe28c"))
