extends Node2D

# One visual per target per burst, independent of pellet and damage simulation.
const LIMIT := 28
var hits: Array[Dictionary] = []
var kick := 0.0

func _ready() -> void:
	z_index = 3
	set_process(false)

func burst(point: Vector2, direction: Vector2, amount: float, target := 0) -> void:
	if (target and amount<=0) or DisplayServer.get_name()=="headless" or not get_viewport_rect().grow(120).has_point(get_canvas_transform()*point):
		return
	var ice := amount==0
	if target:
		for previous in hits:
			if previous.target==target and previous.age<0.085:
				previous.amount += amount
				if previous.amount>=20:
					kick = 2
				return
	if ice or amount>=20:
		kick = 2
	if hits.size()>=LIMIT:
		hits.pop_front()
	hits.append({"point":point,"angle":direction.angle(),"age":0.0,"amount":amount,"target":target})
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	kick = maxf(0,kick-22*delta)
	for i in range(hits.size()-1,-1,-1):
		hits[i].age += delta
		if hits[i].age>=0.56:
			hits.remove_at(i)
	queue_redraw()
	if hits.is_empty():
		set_process(false)

func _draw() -> void:
	var font := ThemeDB.fallback_font
	for hit in hits:
		var t: float = hit.age
		var point: Vector2 = hit.point
		var ice: bool = hit.amount==0
		var heavy: bool = hit.amount>=20
		var count := 14 if ice else 8 if heavy else 5
		if t<0.23:
			var u := 1.0-pow(1.0-t/0.23,2)
			for i in count:
				var angle: float = hit.angle+(TAU*i/count if ice else -1.15+2.3*i/(count-1))
				var ray := Vector2.RIGHT.rotated(angle)
				var tip := point+ray*(4+u*(26+13*(i%3))*(1.55 if ice else 1.0))+Vector2(0,u*u*9)
				var hue := Color("87ecff") if ice else Color("ff9e44")
				if i%2:
					hue = Color("fff9dc")
				hue.a = 1-u*u
				draw_line((tip-ray*(12-9*u)).round(),tip.round(),hue,3 if heavy or ice else 2)
		if ice:
			continue
		var label := str(roundi(hit.amount))
		var pos := point+Vector2(cos(hit.angle)*t*25,-14-34*t-13*sin(minf(1,t*3.5)*PI))
		var tint := Color("ffda68") if heavy else Color("fff6db")
		tint.a = 1-smoothstep(0.32,0.56,t)
		var size := 19 if heavy else 14
		pos = (pos-Vector2(32,0)).round()
		draw_string_outline(font,pos,label,HORIZONTAL_ALIGNMENT_CENTER,64,size,4,Color(0.16,0.09,0.11,tint.a))
		draw_string(font,pos,label,HORIZONTAL_ALIGNMENT_CENTER,64,size,tint)
