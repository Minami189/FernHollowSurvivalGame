extends SubViewport

const Atlas = preload("res://scripts/atlas.gd")
const Forest = preload("res://scenes/main.tscn")
const TONES := [Color("367179"),Color("1e2d54"),Color("321f30"),Color("425a31")]
const EDGES := [Color("80b29d"),Color("a6ecfc"),Color("bd602e"),Color("81984b")]
var scene: Node2D
var model: RefCounted
var ground: Texture2D
var painter: Node2D

func _init() -> void:
	size = Vector2i(1138,668)
	disable_3d = true
	world_2d = World2D.new()
	canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	render_target_update_mode = SubViewport.UPDATE_ONCE

func rebuild(source: RefCounted,texture: Texture2D) -> void:
	model = source
	ground = texture
	if scene!=null:
		scene.free()
	scene = Forest.instantiate()
	scene.editing = true
	scene.play_intro = false
	scene.get_node("Foraging").layout_seed = 407
	scene.get_node("Player/Camera").enabled = false
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(scene)
	if ground!=preload("res://assets/woodlands.png"):
		for tile in scene.get_node("Terrain").get_children():
			tile.texture = ResourceLoader.load(tile.texture.resource_path,"Texture2D",ResourceLoader.CACHE_MODE_REPLACE)
	for node in scene.find_children("*","Node",true,false):
		node.process_mode = Node.PROCESS_MODE_INHERIT
		if node is CanvasLayer:
			node.hide()
	scene.get_node("Score").music.stop()
	painter = Node2D.new()
	painter.z_index = -2
	scene.add_child(painter)
	painter.draw.connect(paint_changes)
	render_target_update_mode = SubViewport.UPDATE_ONCE

func focus(at: Vector2,factor: float) -> void:
	var view := Transform2D(0,Vector2.ONE*factor,0,Vector2(size)/2-at*factor)
	if view!=canvas_transform:
		canvas_transform = view
		scene.get_node("Waters").hero = painter
		painter.position = at
		painter.queue_redraw()
		scene.get_node("Waters").queue_redraw()
		render_target_update_mode = SubViewport.UPDATE_ONCE

func grass(p: Vector2) -> Color:
	if p.x<Atlas.bank(0,p.y):
		return Color("75813f")
	return [Color("99a45e"),Color("cfdee9"),Color("ad7544")][Atlas.region(p)]

func stroke(points: Array,radius: float,color: Color) -> void:
	if points.size()>1:
		painter.draw_polyline(PackedVector2Array(points),color,2*radius)
	for p in points:
		painter.draw_circle(p,radius,color)

func paint_changes() -> void:
	painter.draw_set_transform(-painter.position)
	var saved: Dictionary = model.saved
	var data: Dictionary = model.data
	if data.POOLS!=saved.POOLS or data.SPANS!=saved.SPANS:
		for pool in saved.POOLS:
			if pool not in data.POOLS:
				var p := Vector2(pool[0],pool[1])
				painter.draw_set_transform(p-painter.position,0,Vector2(pool[2]+50,pool[3]*1.35+60))
				painter.draw_circle(Vector2.ZERO,1,grass(p))
		painter.draw_set_transform(-painter.position)
		for i in model.water.banks.size():
			painter.draw_rect(model.water.banks[i],Color("87ab7a") if model.water.slots[i]>=0 else TONES[model.water.tones[i]])
	if saved.TRAILS!=data.TRAILS:
		for line in saved.TRAILS:
			if line not in data.TRAILS:
				stroke(line,43,grass(line[0]))
		for line in data.TRAILS:
			if line not in saved.TRAILS:
				stroke(line,34,Color("d9a374"))
	if saved.LAIRS!=data.LAIRS:
		for i in 3:
			if saved.LAIRS[i]!=data.LAIRS[i]:
				painter.draw_circle(saved.LAIRS[i],560,grass(saved.LAIRS[i]))
				var ring := PackedVector2Array()
				for j in 90:
					var a := j*TAU/90
					ring.append(data.LAIRS[i]+Vector2.RIGHT.rotated(a)*Atlas.rim(Atlas.BOSSES[i],a))
				painter.draw_colored_polygon(ring,[Color("407b63"),Color("385a83"),Color("854034")][i])
	var water := []
	for mark in data.PAINT:
		if mark in saved.PAINT:
			continue
		if mark[1]<0:
			paint_water(water)
			water.clear()
			stroke(mark[2],mark[0],grass(mark[2][0]))
		else:
			water.append(mark)
	paint_water(water)

func paint_water(marks: Array) -> void:
	for layer in 3:
		for mark in marks:
			var tone: int = mark[1]
			var colors := [Color("d2bc77") if tone==0 else EDGES[tone].darkened(0.25),EDGES[tone],TONES[tone]]
			stroke(mark[2],maxf(6,mark[0]-layer*8),colors[layer])
	var rng := RandomNumberGenerator.new()
	rng.seed = 1024
	for mark in marks:
		for p in mark[2]:
			for i in maxi(1,mark[0]/24):
				var v: Vector2 = p+Vector2.RIGHT.rotated(rng.randf()*TAU)*rng.randf()*(mark[0]-20)
				painter.draw_rect(Rect2(v.round(),Vector2(rng.randi_range(4,15),2)),Color("d6ffee44"))
