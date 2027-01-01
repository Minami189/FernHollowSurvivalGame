extends Node2D

const Player = preload("res://scripts/player.gd")
const COAT := [
	".....bbbbbb....",
	"....bwwhhhab...",
	"...bwhhhhaab...",
	"...bhhaaaasb...",
	"...bppprrrrb...",
	".bbwwhhhhhhabb.",
	"bhhhhaaaaaaaasb",
	".bbssssssssbbb.",
	"..bsaffffffsb..",
	"..bshbfffbfsb..",
	"..bsaafffaasb..",
	"...brppppprb...",
	"...btrrrrptb...",
	"...btvgggvvb...",
	"...btvgggvtb...",
	"...btaashttb...",
	"...bbttbttbb..."
]
const PALETTE := {
	"a": Color("dc9552"), "h": Color("ffcc70"), "w": Color("fff0ac"),
	"b": Color("352331"), "g": Color("64c4a0"), "t": Color("254350"),
	"p": Color("ff6942"), "r": Color("ab3332"), "s":Color("82402f"),
	"f":Color("ffd19d"),"v":Color("358784")
}
@onready var player: Player = get_parent()
const Icons = preload("res://scripts/icons.gd")
@onready var field := $"../../Foraging"
var peer_state := {}
var wake := -1.0
var ripple := 0.0
var stride := 0.0
var walking := false
var motion := preload("res://scripts/remote_motion.gd").new()
var remote_swing := 0.0
var last_tick := -1

func receive_pose(a: Dictionary) -> void:
	peer_state = a
	if a.tick==last_tick:
		return
	last_tick = a.tick
	motion.push(last_tick,a.pos)
	remote_swing = a.swing

func _process(delta: float) -> void:
	ripple = fmod(ripple+delta*4,TAU)
	var speed := player.get_real_velocity().length()
	if not peer_state.is_empty():
		if not motion.ticks.is_empty():
			position = motion.advance(delta)-player.position
			speed = motion.velocity.length()
		remote_swing = maxf(0.0,remote_swing-delta)
		player.aim = player.aim.slerp(peer_state.aim,1.0-exp(-delta*32.0))
	if peer_state.is_empty():
		position = Vector2.ZERO
	if peer_state.get("riding",player.riding):
		position.y -= 15+roundf(sin(ripple*2))
	walking = speed>1.0 and not peer_state.get("riding",player.riding)
	stride = fmod(stride+delta*speed/10.5,TAU)
	queue_redraw()

func grass_shield(front: bool,left: float) -> void:
	var age := Player.SHIELD_SECONDS-left
	var growth := smoothstep(0.0,0.16,age)*smoothstep(0.0,0.23,left)
	var base := Vector2(0,5)
	for i in 17:
		var angle := TAU*i/17+age*2.7
		if (sin(angle)>0)!=front:
			continue
		var root := base+Vector2(16*cos(angle),5*sin(angle))
		var height := (24+9*cos(i*7.4)+4*sin(age*9+i))*growth
		if front:
			height *= 0.53+0.43*absf(cos(angle))
		var bend := (cos(angle)*6+4*sin(angle+age*6))*growth
		var shade := Color("3b8745") if front else Color("2c683e")
		for outline in [true,false]:
			for j in 12:
				var u := j/11.0
				var point := (root+Vector2(bend*u*u,-height*u)).snapped(Vector2(2,2))
				var width := 2 if j>8 else 4
				var rect := Rect2(point-Vector2(width/2.0,0),Vector2(width,4))
				if outline:
					draw_rect(rect.grow(1),Color("244832"))
				else:
					draw_rect(rect,shade if j<6 else Color("92d74c") if j<10 else Color("e0ff89"))
	if front:
		for i in 7:
			var phase := fposmod(age*1.15+i/7.0,1.0)
			var leaf := Vector2(22*sin(i*2.4+age*4),3-42*phase).round()
			draw_rect(Rect2(leaf,Vector2(3,3)),Color("f1ffa7",sin(PI*phase)*growth))

const GRAVE := [
	".....kkkkk.....",
	"...kklllllkk...",
	"..klwwwwwwlsk..",
	"..kwlllllllsk..",
	".klmmmmmmlmsdk.",
	".klmmmdmmmlsdk.",
	".klmmdhdmmlsdk.",
	".klmdhhhdmlsdk.",
	".klmmdhdmmlsdk.",
	".klmmmdmmmlsdk.",
	".klmmmmmmmlsdk.",
	".klmsssssmlsdk.",
	".klmmmmmmmlsdk.",
	".klmlmmmmslsdk.",
	".kgmllmmssmsdk.",
	"kkggssssssgggkk",
	"kllggllllglggsk",
	"ksmmmmmmmsmssdk",
	".kkkkkkkkkkkkk."
]
const STONE := {"k":"47352e","w":"fff3cd","l":"cfc9a9","m":"aaa58e","s":"817b72","d":"625756","g":"87934b","h":"ffe4a0"}

func grave() -> void:
	draw_rect(Rect2(-18,-2,36,7),Color("382b2566"))
	for y in GRAVE.size():
		for x in GRAVE[y].length():
			var pixel: String = GRAVE[y][x]
			if pixel!=".":
				draw_rect(Rect2(x*2-15,y*2-34,2,2),Color(STONE[pixel]))
	var glow := Vector2(0,-40+roundf(sin(ripple)*2))
	draw_circle(glow,4,Color("ffdf8833"))
	draw_rect(Rect2(glow-Vector2.ONE,Vector2(2,2)),Color("fff4c2"))

func _draw() -> void:
	if field.network()!=null and peer_state.get("hp",field.session.state.health)<=0:
		grave()
		return
	var effects: Vector3 = peer_state.get("effects",Vector3(player.shield_time,player.grass_time,0))
	if effects.x>0:
		grass_shield(false,effects.x)
	if effects.y>0:
		preload("res://scripts/botanical_art.gd").draw(self,"grass",Vector2(0,6))
		if effects.x>0:
			grass_shield(true,effects.x)
		return
	if player.slow_time>0:
		draw_arc(Vector2.ZERO,15,0,TAU,12,Color("baff73"),2)
	if wake>=0 and wake<2.03:
		sleeping()
		return
	var step := roundf(sin(stride) * 2) if walking else 0.0
	draw_set_transform(Vector2.ZERO, 0, Vector2(2,2))
	var wet := Player.Atlas.wading(player.position)
	if wet:
		for side in [-1,1]:
			var dx: float = roundf(sin(ripple+stride*0.3))*side
			draw_rect(Rect2(side*8+dx-3,0,6,1),Color("c6e694"))
			draw_rect(Rect2(side*10+dx-2,1,4,1),Color("9dd7a3"))
			draw_rect(Rect2(side*7+dx-3,3,5,1),Color("9dd7a3"))
			if step!=0:
				draw_rect(Rect2(side*12+dx,step*side-3,1,2),Color("e4ffcd"))
	else:
		draw_rect(Rect2(-8,1,16,5), Color("54452f77"))
	if wake>=0:
		var rise := smoothstep(2.03,2.82,wake)
		draw_set_transform(Vector2(0,7*(1-rise)),0,Vector2(2,1.3+rise*0.7))
	var trail := -1 if player.aim.x>0 else 1
	var bob := -1 if (walking and absf(step)<1 or not walking and sin(ripple*0.48)>0.78) else 0
	for side in [-1,1]:
		var lift: float = step*side
		var foot := Vector2(side*3-2,1+lift)
		if wet:
			draw_rect(Rect2(side*3-2,1,4,3),Color("224d5180"))
		else:
			draw_rect(Rect2(foot,Vector2(4,5)),PALETTE.b)
			draw_rect(Rect2(foot+Vector2(1,1),Vector2(2,2)),PALETTE.t)
			draw_rect(Rect2(foot+Vector2(1,3),Vector2(3,1)),PALETTE.s)
			draw_rect(Rect2(foot+Vector2(2,3),Vector2(1,1)),PALETTE.a)
		var arm := Vector2(side*5-1,-5+roundf(-lift*0.55)+bob)
		draw_rect(Rect2(arm,Vector2(3,6)),PALETTE.b)
		draw_rect(Rect2(arm+Vector2(0,1),Vector2(2,2)),PALETTE.v)
		draw_rect(Rect2(arm+Vector2(1,4),Vector2(1,1)),PALETTE.f)
	for i in 9:
		var y := roundf(sin(i*0.55-ripple*1.4)*(1.0 if walking else 0.55))-5+bob+floorf(i/6.0)
		draw_rect(Rect2((4+i)*trail,y,1,3),PALETTE.r)
		draw_rect(Rect2((4+i)*trail,y,1,1),PALETTE.p)
	var blink := ripple>6.02 and not walking
	var away := player.aim.y < -0.78
	for y in COAT.size():
		for x in COAT[y].length():
			var key: String = COAT[y][x]
			if key==".":
				continue
			if away and y in [8,9,10] and key!="." and x>=4 and x<=10:
				key = "s" if (x+y)%4!=0 else "b"
			elif y==9 and x in [5,9] and blink:
				key = "s"
			var lean := -trail if y<11 and absf(player.aim.x)>0.6 else 0
			if away and y in [13,14,15] and x>=5 and x<=9:
				key = "a" if y==13 or (y==14 and x==7) else "s"
			draw_rect(Rect2(x-7+lean,y-15+bob,1,1),PALETTE[key])
	if wake>=0:
		return
	if wet:
		draw_rect(Rect2(-5,1,10,1),Color("bde3a5"))
	if player.stun_time>0:
		for i in 3:
			var a := ripple*2+i*TAU/3
			draw_rect(Rect2(roundf(8*cos(a)),-18+roundf(2*sin(a)),2,2),Color("ffdc61"))
	if peer_state.get("gear",field.armor>0):
		draw_set_transform(Vector2(0,-1))
		preload("res://scripts/botanical_art.gd").draw(self,"pumpkin_armor",Vector2(0,6),Vector2(2.55,2))
	var slot: Dictionary = field.bag.slots[field.selected]
	if not peer_state.is_empty():
		if peer_state.held!="":
			hold(peer_state.held,step)
		return
	if field.reload_recipe!=null:
		var progress: float = 1.0-field.use_left/field.RELOAD_TIME
		draw_set_transform(Vector2(12,-10),-0.6+0.22*sin(progress*TAU*3))
		preload("res://scripts/icons.gd").paint(self,slot.id)
		draw_set_transform(Vector2(10,6-15*fmod(progress*3,1.0)),0,Vector2.ONE*0.52)
		preload("res://scripts/icons.gd").paint(self,field.reload_recipe.costs.keys()[0])
		draw_set_transform(Vector2.ZERO)
		draw_arc(Vector2(0,-45),7,-PI/2,TAU*progress-PI/2,28,Color("ffe192"),3)
	elif field.use_left>0 and not slot.is_empty():
		var t: float = 1.0-field.use_left/field.use_duration
		var bite := sin(PI*t)
		draw_set_transform(Vector2(17-13*bite,-9-9*bite+sin(t*TAU*3)*2),-bite*0.5,Vector2.ONE*(0.8-0.35*t))
		preload("res://scripts/icons.gd").paint(self,slot.id)
		draw_set_transform(Vector2.ZERO)
		draw_arc(Vector2(0,-45),6,-PI/2,TAU*t-PI/2,20,Color("ffe192"),2)
		for i in 4:
			draw_rect(Rect2(6+i*3,-17+fmod(t*24+4*i,14),2,2),Color("ffdf8a"))
	elif not slot.is_empty():
		hold(slot.id,step)
	draw_set_transform(Vector2.ZERO,0,Vector2(2,2))
	for i in player.dash_bars:
		var ready := 1.0 - player.cooldown_left * 7.0 / (player.settings.cooldown*player.dash_bars)
		draw_rect(Rect2(i * 3 - player.dash_bars*1.5,9,2,1), PALETTE.g if ready+0.00001 >= float(i+1)/player.dash_bars else PALETTE.b)
	draw_set_transform(Vector2.ZERO)
	if effects.x>0:
		grass_shield(true,effects.x)
	var tip := player.aim * 43
	for side in [-1, 1]:
		var end: Vector2 = tip - player.aim * 8 + player.aim.orthogonal() * side * 6
		draw_line(tip, end, PALETTE.b, 5)
		draw_line(tip, end, PALETTE.w, 2)


func sleeping() -> void:
	var breath := roundf(sin(wake*4))
	var lift := roundf(smoothstep(1.55,2.03,wake)*6)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*2)
	draw_rect(Rect2(-15,1,30,5),Color("54452f77"))
	# Boots, folded cloak and scarf.
	draw_rect(Rect2(-3,-6+breath,14,10),PALETTE.b)
	draw_rect(Rect2(5,-8+breath,6,2),PALETTE.b)
	draw_rect(Rect2(6,-7+breath,4,2),PALETTE.g)
	draw_rect(Rect2(10,-3,6,7),PALETTE.b)
	draw_rect(Rect2(13,-5,3,4),PALETTE.b)
	draw_rect(Rect2(13,-3,2,4),PALETTE.a)
	draw_rect(Rect2(-1,-5+breath,11,8),PALETTE.t)
	draw_rect(Rect2(7,0,2,3),PALETTE.b)
	draw_rect(Rect2(9,-2,3,2),PALETTE.g)
	draw_rect(Rect2(0,-5+breath,9,2),PALETTE.g)
	draw_rect(Rect2(-6,-6,6,10),PALETTE.r)
	draw_rect(Rect2(-6,-5,7,3),PALETTE.p)
	draw_rect(Rect2(-2,0,5,3),PALETTE.a)
	draw_rect(Rect2(-15,1,12,3),PALETTE.r)
	draw_set_transform(Vector2(-18,-lift*2),0,Vector2.ONE*2)
	draw_rect(Rect2(-6,-7,12,8),PALETTE.b)
	draw_rect(Rect2(-4,-8,8,11),PALETTE.b)
	draw_rect(Rect2(-4,-10,8,3),PALETTE.b)
	draw_rect(Rect2(-5,-7,10,7),PALETTE.h)
	draw_rect(Rect2(-4,0,8,2),PALETTE.a)
	draw_rect(Rect2(-4,-9,8,4),PALETTE.w)
	draw_rect(Rect2(-5,-5,10,2),PALETTE.p)
	for x in [-3,2]:
		var shut := wake<1.36 or (wake>1.54 and wake<1.67)
		draw_rect(Rect2(x,-2,2,1 if shut else 2),PALETTE.b)
	if wake<1.36:
		draw_string(ThemeDB.fallback_font,Vector2(-7,-13-roundf(wake*4)),"z",HORIZONTAL_ALIGNMENT_LEFT,-1,9,Color("fff3c9"))

func hold(id: String,step: float) -> void:
	var side := 1.0 if player.aim.x>=0 else -1.0
	var hand := Vector2(side*12,-6+step*0.5)
	var angle := clampf(player.aim.y*0.5,-0.5,0.5)*side
	var item: Resource = field.Pack.CATALOG[id]
	var weapon: bool = item.damage>0 or id=="pick"
	if id in ["sword","ice_sabre","pike","thorn"]:
		var combat := $"../../Combat"
		var heading := player.aim.angle()-0.6*side
		var length := 36.0 if id=="sword" else 58.0 if id=="pike" else 42.0
		if (combat.slash if peer_state.is_empty() else remote_swing)>0:
			var t: float = 1-(combat.slash if peer_state.is_empty() else remote_swing)/0.24
			if id=="pike":
				heading = (player.aim.angle() if not peer_state.is_empty() else combat.angle)
				hand = Vector2.RIGHT.rotated(heading)*(10.0+sin(minf(1.0,t*1.35)*PI)*26.0)
			else:
				heading = (player.aim.angle() if not peer_state.is_empty() else combat.angle)+lerpf(-combat.spread,combat.spread,minf(1,t*1.45))
				hand = Vector2.RIGHT.rotated(heading)*13
		var along := Vector2.RIGHT.rotated(heading)
		draw_set_transform(hand+along*length*0.46,heading+PI/4,Vector2.ONE*length/(30 if id=="thorn" else 20))
		Icons.paint(self,id)
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(hand-Vector2(4,3),Vector2(8,7)),PALETTE.b)
		draw_rect(Rect2(hand-Vector2(2,1),Vector2(5,4)),PALETTE.h)
		return
	if weapon:
		var combat := $"../../Combat"
		if item.ammo_capacity>0:
			var kick := clampf((combat.attack_time if peer_state.is_empty() else remote_swing)/0.24,0,1)
			var strength := 7.0 if id in ["thornburst","splinter","ice_blaster"] else 3.0
			if id in ["thornburst","splinter"] and kick>0.48:
				var muzzle: Vector2 = player.aim*29-Vector2(0,6)
				for i in range(-3,4):
					var ray: Vector2 = player.aim.rotated(i*0.23)
					var flash_tip: Vector2 = muzzle+ray*((1.0-kick)*54+9-abs(i)*2)
					draw_line(flash_tip-ray*8,flash_tip,Color(1,0.8,0.36,kick),3)
				draw_rect(Rect2(muzzle-Vector2.ONE*4,Vector2.ONE*8),Color(1,0.95,0.8,kick))
			hand -= player.aim*strength*kick*kick
			angle -= side*strength*0.035*kick*kick
		elif (combat.slash if peer_state.is_empty() else remote_swing)>0:
			angle += side*(1.1-(combat.slash if peer_state.is_empty() else remote_swing)*11)
	var grip := Vector2(6*side,-6) if weapon else Vector2(3*side,-3)
	if Icons.separate_hand_art(id):
		draw_set_transform(hand+grip.rotated(angle),angle,Vector2(side,1)*(0.94 if weapon else Icons.HAND_SCALE))
		Icons.paint(self,id)
	else:
		# Keep small pickups visible above the fingers, at their world size.
		var lift := maxf(5,Icons.pickup_rect(id).size.y*0.4)
		draw_set_transform(hand+Vector2(3*side,-lift).rotated(angle),angle,Vector2(side,1))
		Icons.pickup(self,id,false)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(hand-Vector2(4,3),Vector2(8,7)),PALETTE.b)
	draw_rect(Rect2(hand-Vector2(2,1),Vector2(5,4)),PALETTE.h)
