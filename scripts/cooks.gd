extends Node2D

const Art = preload("res://scripts/botanical_art.gd")
const Hud = preload("res://scripts/hud_art.gd")
const Icons = preload("res://scripts/icons.gd")
@onready var field = $"../Foraging"
var clock := 0.0

const LINES := [preload("res://assets/sounds/janzel.mp3"),preload("res://assets/sounds/friendslee.mp3")]
const EXIT_TIME := 2.4
var departure := -1.0
var voice := AudioStreamPlayer.new()
var speaker := 0

func _ready() -> void:
	voice.bus = "Game"
	voice.volume_db = -5
	add_child(voice)
	voice.finished.connect(_next_line)
	field.crafting.gourmet.request_ingredients.connect(_speak)
	field.crafting.gourmet.rewarded.connect(_leave)

func _speak() -> void:
	if voice.playing or field.crafting.gourmet.found:
		return
	speaker = 0
	voice.stream = LINES[0]
	voice.play()

func _next_line() -> void:
	if speaker==0 and not field.crafting.gourmet.found:
		speaker = 1
		voice.stream = LINES[1]
		voice.play()

func _leave() -> void:
	voice.stop()
	if global_position.distance_to(field.player.position)<650:
		departure = 0.0
		$"../Effects".world_sound("boil",global_position,false)
	queue_redraw()

func _process(delta: float) -> void:
	var distance := global_position.distance_to(field.player.position)
	if voice.playing:
		voice.volume_db = -5-30*smoothstep(100,430,distance)
		if distance>430:
			voice.stop()
	if departure>=0:
		if not field.crafting.gourmet.found:
			departure = -1.0
		else:
			for start in [0.45,1.08]:
				if departure<start and departure+delta>=start:
					$"../Effects".world_sound("dash",global_position,false)
			departure += delta
			if departure>=EXIT_TIME:
				departure = -1.0
		queue_redraw()
	if distance<950:
		clock += delta
		queue_redraw()

func _portal() -> void:
	var opening := smoothstep(0,0.45,departure)*(1.0-smoothstep(1.9,EXIT_TIME,departure))
	var radius := roundf(27*opening)
	if radius<1:
		return
	var center := Vector2(0,-50)
	# Concentric, stepped rings and two spirals winding into the dark center.
	for ink in ["512b68","ae69ce","ffdaff","704ab0","24183e"]:
		for y in range(-int(radius),int(radius)+1,2):
			var half := roundf(sqrt(maxf(0,radius*radius-y*y)))
			draw_rect(Rect2(center+Vector2(-half,y),Vector2(half*2,2)),Color(ink))
		radius = maxf(0,radius-2)
	for i in 64:
		var t := (i%32)/32.0
		var angle := t*5.4-departure*6+PI*floori(i/32.0)
		var pos := center+Vector2.from_angle(angle)*t*radius
		draw_rect(Rect2(pos.round(),Vector2(2,2)),Color("7f54c9") if t<0.6 else Color("78e8eb"))
	for i in 12:
		var pos := center+Vector2.from_angle(i*TAU/12+departure*2)*(31+4*sin(i+departure*7))*opening
		draw_rect(Rect2(pos.round(),Vector2(2,2)),Color("fff0b5"))

func _cook(id: String,x: float,start: float,idle: float) -> void:
	if departure<0:
		if not field.crafting.gourmet.found:
			Art.draw(self,id,Vector2(x,-4+roundf(idle)))
		return
	var t := clampf((departure-start)/0.8,0,1)
	if t>=1:
		return
	var scale := 2*(1.0-smoothstep(0.55,1,t))
	var feet := Vector2(x,-4).lerp(Vector2(0,-50),t)
	feet.y -= 29*sin(PI*t)
	Art.draw(self,id,feet.round(),Vector2.ONE*scale)

func _draw() -> void:
	var pot = field.crafting.gourmet
	var ready_meal: bool = not pot.found and pot.simmer==0
	draw_rect(Rect2(-60,-18,120,29),Color("40312c60"))
	draw_rect(Rect2(-51,-22,102,36),Color("71362a"))
	draw_rect(Rect2(-49,-20,98,32),Color("bc6040"))
	for y in [-18,8]:
		draw_rect(Rect2(-49,y,98,2),Color("ffc979"))
	for x in range(-48,49,8):
		draw_rect(Rect2(x,14,4,2),Color("e9bc76"))
	if departure>=0:
		_portal()
	_cook("cook_janzel",-38,0.45,sin(clock*2.6))
	_cook("cook_friendslee",37,1.08,sin(clock*2.3+2))
	for x in [-57,47]:
		draw_rect(Rect2(x,-8,9,15),Color("593127"))
	draw_rect(Rect2(-62,-14,124,17),Color("512c26"))
	draw_rect(Rect2(-60,-12,120,8),Color("d79050"))
	draw_rect(Rect2(-60,-12,120,2),Color("f4c179"))
	draw_rect(Rect2(-60,-2,120,3),Color("965033"))
	if pot.found:
		return
	Hud.glyph(self,"book",Vector2(33,-9),2)
	draw_set_transform(Vector2(-35,-10),0,Vector2.ONE*0.6)
	Icons.paint(self,"berries")
	draw_set_transform(Vector2(0,-16))
	Icons.paint(self,"glazed_boar" if ready_meal else "kitchen_kit")
	draw_set_transform(Vector2.ZERO)
	if not ready_meal:
		for i in 3:
			var t := fposmod(clock*(1.4 if pot.simmer>0 else 0.52)+i/3.0,1.0)
			draw_rect(Rect2(roundf(-7+5*i+sin(6*t)*3),roundf(-27-17*t),4,4),Color(1,0.94,0.82,(1.0-t)*0.8))
	if not pot.found and pot.quest_distance(field.player.position)>field.station_reach:
		Hud.label(self,Vector2(0,-60+roundf(2*sin(clock*3))),"!" if pot.simmer<0 else "..." if pot.simmer>0 else "✓",Color("ffdc77"),19)
