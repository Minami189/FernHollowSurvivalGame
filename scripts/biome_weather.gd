extends RefCounted

const Atlas = preload("res://scripts/atlas.gd")
const WARNING := 1.35
const RADIUS := 76.0
var timer := 9.0
var cracks := []
var cold := false
var rng := RandomNumberGenerator.new()

var storm_left := 0.0
var snow := false
var exposed := 0.0
var stacks := 0
var frozen := 0.0
var sheltered := false

func stack(c: Node2D) -> void:
	if frozen>0 or c.survival.health<=0:
		return
	stacks += 1
	c.get_node("../Effects").cold_stack()
	if stacks==3:
		frozen = 1.2
		exposed = 0
		c.field.cancel_use()
		c.player.stun_time = maxf(c.player.stun_time,frozen)
		c.player.immobilized = true
		c.survival.damage(20,"Frozen solid")

func winter(c: Node2D,delta: float,zone: int) -> void:
	var p: Vector2 = c.player.position
	snow = zone==1 and not Atlas.in_cave(p)
	if c.coop==null or c.coop.host:
		# Two weather fronts each day, offset by day to vary their arrival.
		var clock: float = c.survival.elapsed+(600-c.survival.duration() if c.survival.night else 0)
		var start := 68.0+posmod(c.survival.day*79,132)
		storm_left = maxf(0,52.0-fposmod(clock-start,300))
	var session = c.field.session
	sheltered = false
	if zone==1:
		sheltered = session.distance()<=150 and c.survival.fuel>0
		for plant in c.garden.plants:
			if plant.kind=="fire_kit" and plant.fuel>0 and plant.position.distance_to(p)<=150:
				sheltered = true
				break
	if c.survival.health<=0:
		frozen = 0
		stacks = 0
	if frozen>0:
		frozen = maxf(0,frozen-delta)
		if frozen<=0.00001:
			frozen = 0
			stacks = 0
	elif zone!=1 or sheltered:
		stacks = 0
	if snow and storm_left>0 and not sheltered and frozen<=0 and c.survival.health>0:
		exposed += delta
		if exposed>=9.99999:
			exposed = maxf(0,exposed-10)
			stack(c)
	else:
		exposed = 0
	c.player.frost_slow = stacks>=2 or (snow and storm_left>0)
	c.player.immobilized = frozen>0 or c.halls.sealing
	if c.player.immobilized:
		c.player.stun_time = maxf(c.player.stun_time,0.04)

const Art = preload("res://scripts/botanical_art.gd")

func draw_frost(v: Control) -> void:
	var p: Vector2 = v.session.player.get_global_transform_with_canvas().origin.round()
	var time := Time.get_ticks_msec()*0.001
	for i in stacks*5:
		var phase := fposmod(i*0.618+time*0.72,1)
		var mote := p+Vector2(26*sin(i*3.7+time),5-60*phase)
		v.draw_rect(Rect2(mote.round(),Vector2(3,3)),Color(0.69,0.98,1,sin(PI*phase)))
	if frozen>0:
		v.draw_rect(Rect2(Vector2.ZERO,v.size),Color("81deff39"))
		Art.draw(v,"ice_shell",p+Vector2(0,6),Vector2(2.5,2.5),Color(1,1,1,0.56))
		v.stamp(p.x-55,p.y-60,"Frozen",Color("d5ffff"),110)
	for i in 3:
		var at := p+Vector2((i-1)*14,19)
		Art.draw(v,"flake",at,Vector2.ONE,Color.WHITE if i<stacks else Color("33445da8"))

func overlay(v: Control) -> void:
	var storm := snow and storm_left>0
	if snow:
		var t := Time.get_ticks_msec()*0.001
		if storm:
			v.draw_rect(Rect2(Vector2.ZERO,v.size),Color("b0def431"))
		for i in (360 if storm else 86):
			var fall := t*(48+i%7*13)*(1.8 if storm else 1.0)
			var drift := fall*(1.6 if storm else 0.24)+14*sin(t*1.6+i)
			var p := Vector2(fposmod(i*311.4-drift,v.size.x),fposmod(i*i*43.77+fall,v.size.y)).round()
			v.draw_line(p,p+Vector2(-6 if storm else -1,2+i%3),Color(1,1,1,0.46+0.1*(i%5)),1+i%2)
	if stacks>0:
		draw_frost(v)
	if stacks or storm:
		var text := "Slowed" if stacks==2 else "Chilled"
		if storm:
			text = "Sheltered" if sheltered else "Blizzard  %ds" % ceili(10-exposed)
		if frozen>0:
			text = "Frozen"
		Art.draw(v,"flake",Vector2(26,101))
		v.stamp(42,96,text+"   "+str(stacks)+"/3",Color("c3faff"))

func tick(c: Node2D,delta: float) -> void:
	var hero: CharacterBody2D = c.player
	var zone := Atlas.region(hero.position)
	cold = zone==1 and c.field.bag.total("wrap")==0
	hero.chilled = cold
	winter(c,delta,zone)
	var host: bool = c.coop==null or c.coop.host
	var shake: float = c.get_node("../Effects").impacts.kick
	if host:
		timer -= delta
		if timer<=0:
			timer = rng.randf_range(12,26)
			var targets: Array = [hero] if c.coop==null else c.coop.live_players()
			for body in targets:
				if Atlas.region(body.position)==2 and not cracks.any(func(q: Dictionary) -> bool: return q.point.distance_to(body.position)<RADIUS*2):
					cracks.append({"point":body.position,"left":WARNING})
	for i in range(cracks.size()-1,-1,-1):
		var q: Dictionary = cracks[i]
		var before: float = q.left
		q.left -= delta
		if zone==2 and hero.position.distance_to(q.point)<640:
			shake = maxf(shake,4.0 if absf(q.left)<0.22 else 1.4)
		if host and before>0 and q.left<=0:
			var targets: Array = [hero] if c.coop==null else c.coop.live_players()
			for body in targets:
				if body.position.distance_to(q.point)>RADIUS:
					continue
				if body!=hero:
					c.coop.damage(body,16.0,q.point,"Cinder quake",true)
				elif hero.dash_left<=0 and hero.shield_time<=0:
					c.hurt_player(16,q.point,"Cinder quake")
		if q.left< -0.32:
			cracks.remove_at(i)
	var t := Time.get_ticks_msec()*0.054
	var pan := Vector2.ZERO
	if Atlas.in_cave(hero.position):
		var fang := c.get_node_or_null("queen")
		if fang:
			var offset: Vector2 = fang.position-hero.position
			pan.y = clampf(offset.y*0.52,-102,72)*(1.0-smoothstep(270,480,offset.length()))
	if c.halls.sealing and is_instance_valid(c.halls.focus):
		var intro: float = c.halls.focus.boss.room.state.intro
		pan += (c.halls.focus.position-hero.position)*0.12*sin(PI*intro/c.halls.INTRO)
	hero.get_node("Camera").offset = (pan+Vector2(sin(t),cos(t*1.4))*shake).round()

func draw(canvas: Node2D) -> void:
	for q in cracks:
		var p: Vector2 = q.point
		var burst: bool = q.left<=0
		var scale := clampf(1.0-q.left/WARNING,0.0,1.0)
		canvas.draw_circle(p,RADIUS,Color("ff692c99" if burst else "762d2f66"))
		canvas.draw_arc(p,RADIUS,0,TAU,36,Color("ffcb62"),2)
		for i in 7:
			var v := Vector2.RIGHT.rotated(i*TAU/7)
			var line := PackedVector2Array([p,p+v.rotated(0.28)*20*scale,p+v*42*scale,p+v.rotated(-0.18)*70*scale])
			canvas.draw_polyline(line,Color("62312b"),8)
			canvas.draw_polyline(line,Color("ffed86" if burst else "ffa343"),5 if burst else 2)
