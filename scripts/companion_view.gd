extends RefCounted

const Art = preload("res://scripts/botanical_art.gd")

static var halo: GradientTexture2D

static func light_halo() -> GradientTexture2D:
	if halo == null:
		halo = GradientTexture2D.new()
		halo.fill = GradientTexture2D.FILL_RADIAL
		halo.fill_from = Vector2(0.5,0.5)
		halo.fill_to = Vector2(1.0,0.5)
		halo.gradient = Gradient.new()
		halo.gradient.offsets = PackedFloat32Array([0.0,0.38,1.0])
		halo.gradient.colors = PackedColorArray([Color("ffed6b80"),Color("ffed6b49"),Color("ffed6b00")])
	return halo

static func paint(pet: CharacterBody2D) -> void:
	var t: float = pet.clock
	var id: String = pet.kind
	var flying: bool = id in ["melon","bell","flare","reed","balm","witch","ghost"]
	var bob := roundf(sin(t*(6 if flying else 16 if pet.velocity.length()>1 else 3))*(2 if flying else 1))
	var foot := Vector2(0,bob+(-5 if flying else 5))
	var center := foot-Vector2(0,13)
	var hue := Color(pet.Atlas.HYBRIDS[id].color if id in pet.Atlas.HYBRIDS else pet.Atlas.FLORA[id][5])
	var wet: bool = pet.Atlas.wading(pet.position)
	if not wet:
		pet.draw_rect(Rect2(-12,1,24,5),Color("40292766"))
	if id=="pumpkin" and pet.garden.order!=2:
		for enemy in pet.garden.arena.enemies:
			if enemy.boss or enemy.position.distance_to(pet.position)>160 or not enemy.alerted:
				continue
			var badge: Vector2 = enemy.position-pet.position+Vector2(-2,-38+roundf(sin(t*6)))
			pet.draw_rect(Rect2(badge-Vector2.ONE,Vector2(6,14)),Color("743629"))
			pet.draw_rect(Rect2(badge,Vector2(4,7)),Color("ffbf49"))
			pet.draw_rect(Rect2(badge+Vector2(0,9),Vector2(4,3)),Color("fff2a7"))
	if id in ["light_plant","flare"]:
		var span := Vector2.ONE*(35.0+sin(t*4)*2.0)
		pet.draw_texture_rect(light_halo(),Rect2(center-span,span*2),false)
		for i in 4:
			var drift := Vector2(sin(i*13+t)*19,14-fmod(i*7+t*10,34))
			pet.draw_rect(Rect2(center+drift.round(),Vector2(3,3)),Color("fffbac"))
	if id=="flare" and pet.remaining>0:
		var target: Vector2 = pet.mark-pet.position+Vector2(0,-35)
		pet.draw_circle(target,14,Color("ffc52755"))
		pet.draw_circle(target,7,Color("ffff9d"))
		pet.draw_arc(target,11,-PI/2,-PI/2+TAU*pet.remaining/2,18,Color.WHITE,2)
		pet.draw_arc(pet.mark-pet.position,110,0,TAU,48,Color("ffdb7577"),2)
	if id=="witch" and pet.remaining>0:
		var end: Vector2 = pet.beam_end()-pet.position-Vector2(0,10)
		pet.draw_line(center,end,Color("b351ee77"),10)
		pet.draw_line(center,end,Color("fabc4b"),5)
		pet.draw_line(center,end,Color("fff8c1"),2)
		for i in 8:
			var spark := center.lerp(end,fposmod(t*1.6+i/8.0,1))
			pet.draw_rect(Rect2(spark.round()+Vector2(-1,roundf(sin(t*17+i*3)*5)),Vector2(3,3)),Color("fffab2"))
	if pet.flash>0:
		var pos: Vector2 = pet.mark-pet.position if id in ["flare","ghost"] else Vector2.ZERO
		var progress: float = 1.0-pet.flash/(0.42 if id=="flare" else 0.36)
		var radius: float = (pet.BELL_RADIUS if id=="ghost" else (110 if id=="flare" else 84))*progress
		pet.draw_circle(pos,radius,Color(hue,(0.09 if id=="ghost" else 0.22)*(1-progress)))
		pet.draw_arc(pos,radius,0,TAU,32,Color(hue.lightened(0.4),1-progress),3)
	if pet.tracer>0:
		if id=="bell":
			if pet.bolts.size()>1:
				preload("res://scripts/storm_strike.gd").bolt(pet,pet.bolts[1]-pet.position,pet.tracer)
			for i in range(1,pet.bolts.size()):
				var a: Vector2 = pet.bolts[i-1]-pet.position-Vector2(0,15)
				var b: Vector2 = pet.bolts[i]-pet.position-Vector2(0,15)
				var points := PackedVector2Array([a])
				for j in range(1,7):
					points.append(a.lerp(b,j/7.0)+a.direction_to(b).orthogonal()*sin(j*4+t*45)*6)
				points.append(b)
				pet.draw_polyline(points,Color("7350c5"),5)
				pet.draw_polyline(points,Color("c0fffe"),2)
		else:
			var end: Vector2 = pet.goal-pet.position-Vector2(0,10)
			var tip := center.lerp(end,1-pet.tracer/0.16)
			pet.draw_line(tip,tip.lerp(center,0.3),hue,2)
			pet.draw_circle(tip,3,Color("281e33") if id=="melon" else hue)
	var turn := 0.0
	if id=="burr" and pet.remaining>0:
		turn = snappedf(t*20,PI/4)
	if id=="coal" and pet.remaining>0:
		for i in 6:
			pet.draw_rect(Rect2(center+Vector2(sin(i*2+t*8)*11,5-fmod(t*42+i*7,23)),Vector2(3,4)),Color("ff8c29") if i%2 else Color("ffeb67"))
	pet.draw_set_transform(center,turn,Vector2(pet.facing,1))
	if wet and not flying:
		var sprite := Art.sprite("ally_"+id)
		var extent := sprite.get_size()
		pet.Atlas.wet_sprite(pet,sprite,Rect2(-extent.x,13-2*extent.y,2*extent.x,2*extent.y),Rect2(Vector2.ZERO,extent),Color.WHITE,8)
		pet.draw_set_transform(Vector2.ZERO)
		pet.Atlas.waterline(pet,12)
	else:
		Art.draw(pet,"ally_"+id,Vector2(0,13))
	pet.draw_set_transform(Vector2.ZERO)
	if pet.hp<pet.maximum:
		pet.draw_rect(Rect2(-13,-46,26,5),Color("3b2434"))
		pet.draw_rect(Rect2(-12,-45,24*pet.hp/pet.maximum,3),Color("a0ee91"))
