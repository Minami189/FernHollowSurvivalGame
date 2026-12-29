extends RefCounted

# All coordinates are on the same two-unit pixel grid as the field sprites.
static func block(c: CanvasItem,x: int,y: int,w: int,h: int,color: String) -> void:
	c.draw_rect(Rect2(x,y,w,h),Color(color))

static func paint(c: Node2D,kind: String,vertical: bool,opened: bool) -> void:
	if kind in ["wood_floor","stone_floor"]:
		var wood := kind=="wood_floor"
		block(c,-20,-20,40,40,"69412e" if wood else "525463")
		var h := 8 if wood else 10
		var seed_value := absi(int(c.position.x/40)+int(c.position.y/40)*7)
		for row in range(40/h):
			var y := row*h-20
			var height := h-2
			var seam := 6+posmod(row*7+seed_value,14)*2
			for x in [0,seam]:
				var start: int = -20 if x==0 else seam-20
				var w: int = (seam-20 if x==0 else 20)-start-2
				var shade := posmod(seed_value+row+int(x),3)
				block(c,start,y,w,height,["ad7048","bc8053","a86844"][shade] if wood else ["898993","969498","828593"][shade])
				block(c,start,y,w,2,"e2aa6c" if wood else "bbb8ad")
				if w>=12 and height>=6:
					block(c,start+2,y+4,6 if wood else 4,2,"945433" if wood else "717581")
		return
	if kind=="stone_wall":
		masonry(c,vertical)
		return
	var door := kind=="door_kit"
	var turn: int = c.bend
	if not vertical:
		block(c,-20,-4,40,14,"38251b60")
	if vertical:
		block(c,-10,-20 if turn!=1 else -6,20,28 if turn else 40,"38251b60")
		for side in [-1,1]:
			if not opened and (c.branches & (1 if side==-1 else 2))!=0:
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
			var top := -28 if turn==1 else -44
			var bottom := 8 if turn==-1 else 20
			block(c,-8,top,16,bottom-top,"49292a")
			for y in range(top+2,bottom-6,10):
				block(c,-6,y,12,8,"925033" if door else "ae6a42")
				block(c,-6,y,4,8,"d99152")
			block(c,-4,top,6,bottom-top-24,"edb46a")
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
		var y: int = side*16 if vertical and (turn==0 or turn==side) else 0
		block(c,x,y-32,8,40,"4b2b27")
		block(c,x+2,y-30,4,34,"955834")
		block(c,x,y-32,8,6,"d99554")
		block(c,x+2,y-32,4,2,"ffcf84")
		block(c,x,y,8,6,"77727a")
		block(c,x,y,6,2,"b7b6aa")
	if opened:
		block(c,-4,-14,8,4,"ffe594")
	elif not door:
		cap(c,vertical,false)

# The top surface is displaced 22 units above the footprint. Adjacent
# north-south tiles meet at -42 and -2, including across a turn.
static func cap(c: Node2D,vertical: bool,stone: bool) -> void:
	var dark := "493e40" if stone else "522e25"
	var light := "c2b5a2" if stone else "ecad63"
	var mid := "998e86" if stone else "b97140"
	var x0 := -20 if not vertical or c.branches & 1 else -6
	var x1 := 20 if not vertical or c.branches & 2 else 6
	var top := -42 if vertical and c.bend!=1 else -28
	var bottom := -2 if vertical and c.bend!=-1 else -16
	block(c,x0,-28,x1-x0,12,dark)
	if vertical:
		block(c,-8,top,16,bottom-top,dark)
		block(c,-6,top,12,bottom-top,mid)
		block(c,-6,top,2,bottom-top,light)
		for y in [-40,-32,-14,-4]:
			if y>top and y<bottom-2:
				block(c,-6,y,12,2,dark)
	if not vertical or c.branches:
		block(c,x0,-26,x1-x0,8,mid)
		block(c,x0,-26,x1-x0,2,light)
		for x in [-20,-8,6,18]:
			if x>=x0 and x<x1:
				block(c,x,-26,2,8,dark)
				if stone:
					block(c,x+2,-24,2,2,"b1a393")
	if vertical and c.branches:
		block(c,-4,-26,8,8,mid)
		block(c,-4,-26,2,8,light)
		block(c,-4,-26,8,2,light)

static func masonry(c: Node2D,vertical: bool) -> void:
	var x0 := -20 if not vertical or c.branches & 1 else -6
	var x1 := 20 if not vertical or c.branches & 2 else 6
	var seed_value := absi(roundi(c.position.x/40)*7+roundi(c.position.y/40)*3)
	block(c,x0,2,x1-x0,10,"34242555")
	block(c,x0,-18,x1-x0,26,"44383b")
	for row in 3:
		var y := -16+row*8
		for i in range(-1,3):
			var x := -20+i*14+row%2*6
			var start := maxi(x,x0)
			var width := mini(x+12,x1)-start
			if width<2:
				continue
			var tone := (seed_value+row*3+i+4)%4
			block(c,start,y,width,6,["847572","776b6c","706265","90817a"][tone])
			block(c,start,y,mini(6,width),2,"a09184")
			if tone==1 and width>=8:
				block(c,start+4,y+4,4,2,"5c5055")
	if vertical and c.bend!=-1:
		block(c,-8,-10,16,30,"463b3e")
		block(c,-4,-6,8,26,"746766")
	cap(c,vertical,true)
