extends RefCounted

const Atlas = preload("res://scripts/atlas.gd")
const WARNING := 1.35
const RADIUS := 76.0
var timer := 9.0
var cracks := []
var cold := false
var rng := RandomNumberGenerator.new()

func tick(c: Node2D,delta: float) -> void:
	var hero: CharacterBody2D = c.player
	var zone := Atlas.region(hero.position)
	cold = zone==1 and c.field.bag.total("wrap")==0
	hero.chilled = cold
	var host: bool = c.coop==null or c.coop.host
	var shake := 0.0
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
	hero.get_node("Camera").offset = (Vector2(sin(t),cos(t*1.4))*shake).round()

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
