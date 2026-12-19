extends Node2D

const Icons = preload("res://scripts/icons.gd")

func tile(x: int,y: int,w: int,h: int,tint: String) -> void:
	draw_rect(Rect2(x,y,w,h),Color(tint))

func _draw() -> void:
	draw_set_transform(Vector2.ZERO,0,Vector2(2,2))
	tile(-33,-9,67,16,"40342a57")
	# Cracked foundation, plaster walls and copper roof.
	tile(-30,-32,60,35,"493935")
	tile(-28,-30,56,28,"cca578")
	tile(-27,-28,54,21,"f3d59d")
	tile(-30,-6,60,7,"706359")
	for i in 6:
		tile(-29+i*10,-5,9,3,"ac9780")
	for x in [-28,-11,9,26]:
		tile(x,-30,3,27,"80503a")
		tile(x,-26,1,21,"ac7450")
	for x in [-23,14]:
		tile(x,-23,10,14,"543f32")
		tile(x+1,-22,8,11,"325355")
		tile(x+2,-21,5,7,"87b79b")
		tile(x+4,-22,1,11,"654634")
		tile(x,-17,10,1,"654634")
		tile(x-1,-10,12,2,"a16a49")
	# The western rafters have collapsed. The surviving tiles sag toward the breach.
	for i in 8:
		var w := 34-i*2
		var left: int = -w+[0,2,4,14,12,11,9,8][i]
		var roof_y := -31-i*2
		tile(left,roof_y,w-left,4,"403b31")
		tile(left+1,roof_y,w-left-2,2,"496156" if i%2 else "70806a")
		for x in range(left+2,w-2,6):
			tile(x,roof_y,1,2,"334d43")
	tile(-11,-47,31,3,"364f47")
	tile(-9,-47,28,1,"94a67e")
	for i in 14:
		tile(-31+i,-29-i,3,3,"4b392b")
		tile(-30+i,-29-i,1,2,"ac8152")
	for x in [-24,-19,-13]:
		tile(x,-39,2,9,"654933")
		tile(x,-38,1,6,"97724d")
	tile(13,-55,5,14,"463c37")
	tile(14,-53,3,11,"9c6040")
	tile(12,-55,5,2,"674334")
	tile(19,-48,5,7,"473731")
	tile(20,-47,3,5,"88583d")
	# Enamel flask sign and moss hanging over the eaves.
	tile(-7,-44,14,14,"463c37")
	tile(-6,-43,12,12,"254948")
	tile(-3,-42,6,1,"f7e8b8")
	tile(-2,-41,4,5,"f7e8b8")
	tile(-3,-37,6,2,"f7e8b8")
	tile(-4,-35,8,3,"f7e8b8")
	tile(-3,-35,6,2,"50bf96")
	for x in [-30,-27,-23,-20,9,18,21,25]:
		tile(x,-34,4,8+absi(x)%11,"59652e")
		tile(x,-34,3,3,"9eac4e")
	tile(-8,-25,16,23,"483230")
	tile(-7,-23,14,19,"2a3837")
	tile(-12,-3,24,6,"755743")
	tile(-10,2,20,3,"bc996e")
	tile(-7,-9,14,8,"49635d")
	tile(-8,-10,16,2,"9eae87")
	# Exposed brick, boarded window, broken pane and fallen masonry.
	for i in 10:
		tile(11+i/2,-28+i,2,2,"806345")
		tile(-16-i/3,-15+i,1,2,"71543e")
		tile(-25+i,-14-i/2,3,3,"4e392a")
		tile(-25+i,-14-i/2,2,1,"c58c59")
	for brick in [Vector2i(-27,-7),Vector2i(-22,-7),Vector2i(-26,-9),Vector2i(22,-9),Vector2i(18,-7),Vector2i(23,-7)]:
		tile(brick.x,brick.y,4,2,"99563e")
	tile(15,-21,3,4,"223432")
	tile(16,-19,4,3,"223432")
	tile(20,-16,2,3,"203936")
	for i in 12:
		var x := -37+i*3 if i<7 else 3+i*3
		var y := -3+(i*7)%11
		tile(x,y,5,3,"4e4436")
		tile(x,y,4,1,"b79c77")
	for x in [-32,-29,-19,22,26,30]:
		tile(x,-5,3,7,"53602c")
		tile(x+1,-8,1,6,"97aa46")
	if not $"../Foraging".core_taken:
		tile(-6,-11,12,2,"87ffd3")
		draw_set_transform(Vector2(0,-30))
		Icons.paint(self,"lab_core")
		draw_rect(Rect2(12,-41,2,8),Color("fff4ac"))
		draw_rect(Rect2(9,-38,8,2),Color("fff4ac"))
