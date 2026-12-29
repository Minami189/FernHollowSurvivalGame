extends RefCounted

# All coordinates are on the same two-unit pixel grid as the field sprites.
static func block(c: CanvasItem,x: int,y: int,w: int,h: int,color: String) -> void:
	c.draw_rect(Rect2(x,y,w,h),Color(color))

static func paint(c: Node2D,kind: String,vertical: bool,opened: bool) -> void:
	if kind in ["wood_floor","stone_floor"]:
		var wood := kind=="wood_floor"
		if vertical:
			c.draw_set_transform(Vector2.ZERO,PI/2)
		block(c,-20,-20,40,40,"69412e" if wood else "525463")
		var h := 8 if wood else 10
		var seed_value := absi(int(c.position.x/40)+int(c.position.y/40)*7)
		for row in range(40/h):
			var y := row*h-20
			var seam := 6+((row*7+seed_value)%14)*2
			for x in [0,seam]:
				var w: int = (seam if x==0 else 40-x)-2
				var shade: int = (seed_value+row+int(x))%3
				block(c,x-20,y,w,h-2,["ad7048","bc8053","a86844"][shade] if wood else ["898993","969498","828593"][shade])
				block(c,x-20,y,w,2,"e2aa6c" if wood else "bbb8ad")
				if w>=12:
					block(c,x-18,y+4,6 if wood else 4,2,"945433" if wood else "717581")
		c.draw_set_transform(Vector2.ZERO)
		return
	var door := kind=="door_kit"
	block(c,-20,-4,40,14,"38251b60")
	if vertical:
		block(c,-10,-20,20,40,"38251b60")
		for side in [-1,1]:
			var neighbor = c.get_parent().panels.get(c.position+Vector2(side*40,0))
			if neighbor and neighbor.angle==0 and neighbor.fuel==0:
				var left := 4 if side==1 else -20
				block(c,left,-28,16,36,"49292a")
				for offset in [0,8]:
					block(c,left+offset,-26,6,30,"ae683d")
					block(c,left+offset,-24,2,24,"d59050")
				for y in [-24,-6]:
					block(c,left,y,16,6,"693828")
					block(c,left,y,16,2,"da9554")
	if not opened:
		if vertical:
			block(c,-8,-42,16,66,"49292a")
			for y in range(-40,20,10):
				block(c,-6,y,12,8,"925033" if door else "ae6a42")
				block(c,-6,y,4,8,"d99152")
			block(c,-4,-42,6,40,"edb46a")
			if door:
				block(c,0,-16,6,6,"ffdb6d")
		else:
			block(c,-20,-28,40,36,"49292a")
			for x in range(-20,20,8):
				block(c,x,-26,6,30,"934831" if door else "ae683d")
				block(c,x,-24,2,24,"d59050")
				block(c,x,-18+absi(x)%6,2,6,"885033")
			for y in [-24,-6]:
				block(c,-20,y,40,6,"693828")
				block(c,-20,y,40,2,"da9554")
			if door:
				for j in 10:
					block(c,-12+j*2,-8-j*2,6,4,"743b27")
				block(c,8,-16,6,6,"562b23")
				block(c,8,-16,4,4,"ffda6e")
	for side in [-1,1]:
		var x: int = -4 if vertical else side*16-4
		var y: int = side*16 if vertical else 0
		block(c,x,y-32,8,40,"4b2b27")
		block(c,x+2,y-30,4,34,"955834")
		block(c,x,y-32,8,6,"d99554")
		block(c,x+2,y-32,4,2,"ffcf84")
		block(c,x,y,8,6,"77727a")
		block(c,x,y,6,2,"b7b6aa")
	if opened:
		block(c,-4,-14,8,4,"ffe594")
