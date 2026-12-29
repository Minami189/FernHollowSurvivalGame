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
			creature.windup = maxf(0.0001,creature.windup-delta)
		creature.flash = maxf(0,creature.flash-delta)
	if DisplayServer.get_name()!="headless" and creature.velocity.length()>1:
		call_delay -= delta
		if call_delay <= 0:
			voice.pitch_scale = random.randf_range(0.76,1.1)
			voice.play()
			call_delay = random.randf_range(2.4,5.5)
	queue_redraw()
	bars.queue_redraw()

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
	if (c.windup>0 or c.swing>0) and not c.attached:
		var progress: float = 1.0-c.windup/c.stats.windup
		var release: float = 1.0-c.swing/0.24
		motion = direction*(-5*progress if c.windup>0 else 8*sin(release*PI))
		if c.species in ["mottle","skipper"]:
			var length: float = c.stats.reach/unit_scale
			var width := (17.0 if c.species=="mottle" else 20.0)/unit_scale
			var hue := Color("de9aff") if c.species=="mottle" else Color("81ecff")
			var tip := direction*length
			var side := direction.orthogonal()*width
			if c.windup>0:
				draw_colored_polygon(PackedVector2Array([-side,side,tip+side,tip-side]),Color(hue,0.18))
				for sign_dir in [-1,1]:
					draw_line(side*sign_dir,tip+side*sign_dir,hue,1)
					draw_line(tip-direction*11+side*sign_dir*0.65,tip,hue,2)
				draw_line(Vector2.ZERO,tip*progress,hue,3)
			elif c.species=="mottle":
				draw_line(Vector2.ZERO,tip,Color(hue,1-release),12*(1-release)+2)
				draw_line(Vector2.ZERO,tip,Color.WHITE,2)
			else:
				draw_line(-direction*25,Vector2.ZERO,hue,5)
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
	var color := Color(Atlas.FAUNA[c.species][8])
	var boss: bool = c.species in Atlas.BOSSES
	if boss:
		preload("res://scripts/guardian_view.gd").paint(self,c,clock)
	elif c.species in Art.SHAPES:
		var bob := roundf(sin(clock*(17 if c.velocity.length()>0 else 4))*(2 if c.species=="frost_maw" else 1))
		var face: float = c.attack_facing if c.windup>0 or c.swing>0 else (-1.0 if c.velocity.x<0 else 1.0)
		if not wet:
			draw_rect(Rect2(-14,3,28,6),Color("51342b66"))
		draw_set_transform(motion,0,Vector2(face,1))
		draw_body(c.species,8+bob,Color(32,32,32) if c.flash>0 else Color.WHITE,wet)
	else:
		for side in [-1,1]:
			if c.species =="skipper":
				var y := -13+roundf(sin(clock*14)*3)
				draw_rect(Rect2(side*17-6,y,12,9),color.darkened(0.5))
				draw_rect(Rect2(side*17-5,y+1,10,6),color.lightened(0.4))
			elif c.species =="mottle":
				var h := 7
				draw_rect(Rect2(side*11-2,-12-h,5,h+6),Color("ffe6ad"))
				draw_rect(Rect2(side*14-2,-11-h,5,4),Color("e9b670"))
		if not wet:
			draw_rect(Rect2(-16,4,32,7),Color("51342b77"))
		var walking: bool = c.velocity.length()>1
		var bob := roundf(sin(clock*18)) if walking else roundf(sin(clock*3.8))
		var blink := not walking and fmod(clock,3.7)<0.13
		var sway := roundf(sin(clock*3.8+0.7)*1.5)
		for y in BODY.size():
			for x in BODY[y].length():
				var key: String = BODY[y][x]
				if key != ".":
					var shift := sway if y<3 else 0.0
					var rise := bob if y<10 else 0.0
					var tint := Color(COLORS["b" if blink and key=="y" else key])
					if c.species!="briar" and key in ["o","h","r","a"]:
						tint = color.darkened(0.35 if key in ["a","r"] else 0.0)
					if c.flash>0:
						tint = Color.WHITE
					if wet and y>=9:
						tint = tint.lerp(Color("70b29c"),0.45)
						tint.a = 0.68-(y-9)*0.2
					draw_rect(Rect2(x*2-15+shift,y*2-16+rise,2,2),tint)
	if wet and not boss:
		draw_set_transform(motion)
		var drift := roundf(sin(clock*5)*2)
		for side in [-1,1]:
			draw_rect(Rect2(side*(12+drift)-4,2,8,2),Color("bae2b6bb"))
			draw_rect(Rect2(side*(16-drift)-3,5,5,1),Color("94c6a9aa"))
	draw_set_transform(Vector2.ZERO)
	if c.origin=="wave":
		for side in [-1,1]:
			draw_line(Vector2(side*21,-23),Vector2(side*18,-19),Color("ffbe70"),2)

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
	var max_hp: float = c.stats.health
	if boss:
		bars.draw_set_transform(Vector2(0,-60-preload("res://scripts/guardian_view.gd").label_shift(c)))
	if c.species=="frost_maw":
		bars.draw_set_transform(Vector2(0,-9))
	if not boss and (c.alerted or c.life.current < max_hp):
		bars.draw_rect(Rect2(-17,-24,34,5),Color("512442"))
		bars.draw_rect(Rect2(-16,-23,32*c.life.current/max_hp,3),Color("ff725e"))
	if c.windup > 0:
		if boss:
			bars.draw_set_transform(Vector2(59,-14))
		bars.draw_rect(Rect2(-2,-40,4,9),Color("ffe28c"))
		bars.draw_rect(Rect2(-2,-29,4,3),Color("ffe28c"))
