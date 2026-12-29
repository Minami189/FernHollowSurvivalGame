extends Node2D

const Art = preload("res://scripts/botanical_art.gd")
const Hud = preload("res://scripts/hud_art.gd")
const Icons = preload("res://scripts/icons.gd")
@onready var field = $"../Foraging"
var clock := 0.0

func _process(delta: float) -> void:
	if global_position.distance_squared_to(field.player.position)<900000:
		clock += delta
		queue_redraw()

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
	Art.draw(self,"cook_janzel",Vector2(-38,-4+roundf(sin(clock*2.6))))
	Art.draw(self,"cook_friendslee",Vector2(37,-4+roundf(sin(clock*2.3+2))))
	for x in [-57,47]:
		draw_rect(Rect2(x,-8,9,15),Color("593127"))
	draw_rect(Rect2(-62,-14,124,17),Color("512c26"))
	draw_rect(Rect2(-60,-12,120,8),Color("d79050"))
	draw_rect(Rect2(-60,-12,120,2),Color("f4c179"))
	draw_rect(Rect2(-60,-2,120,3),Color("965033"))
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
