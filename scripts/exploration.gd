extends RefCounted

const Atlas = preload("res://scripts/atlas.gd")
const CELL := 20
const SIZE := Vector2i(400,192)
const COUNT := SIZE.x*SIZE.y
const RADIUS := 20
var cover := PackedByteArray()
var last := Vector2i(-1,-1)
var texture: ImageTexture
var explored := 0

func _init() -> void:
	cover.resize(COUNT)
	cover.fill(255)

func cell(point: Vector2) -> Vector2i:
	return Vector2i(((point-Atlas.BOUNDS.position)/CELL).floor()).clamp(Vector2i.ZERO,SIZE-Vector2i.ONE)

func visit(point: Vector2) -> void:
	var center := cell(point)
	if center==last:
		return
	last = center
	for y in range(maxi(0,center.y-RADIUS),mini(SIZE.y,center.y+RADIUS+1)):
		for x in range(maxi(0,center.x-RADIUS),mini(SIZE.x,center.x+RADIUS+1)):
			var index := y*SIZE.x+x
			if cover[index]==0:
				continue
			var distance := center.distance_to(Vector2i(x,y))
			var opacity := roundi(255*smoothstep(14, RADIUS, distance))
			if opacity<cover[index]:
				if cover[index]>=128 and opacity<128:
					explored += 1
				cover[index] = opacity
				texture = null

func known(point: Vector2) -> bool:
	var p := cell(point)
	return cover[p.y*SIZE.x+p.x]<128

func restore(saved: PackedByteArray,point: Vector2) -> void:
	last = Vector2i(-1,-1)
	texture = null
	if saved.size()==COUNT:
		cover = saved.duplicate()
	else:
		cover.fill(255)
	explored = 0
	for value in cover:
		if value<128:
			explored += 1
	visit(point)

func fog() -> ImageTexture:
	if texture==null:
		var image := Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)
		var clouds := FastNoiseLite.new()
		clouds.frequency = 0.029
		clouds.fractal_octaves = 4
		for y in SIZE.y:
			for x in SIZE.x:
				var tone := Color("211c20").lerp(Color("403534"),0.5+clouds.get_noise_2d(x,y)*0.5)
				tone.a = cover[y*SIZE.x+x]/255.0
				image.set_pixel(x,y,tone)
		texture = ImageTexture.create_from_image(image)
	return texture
