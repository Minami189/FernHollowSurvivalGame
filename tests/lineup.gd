extends SceneTree

const Atlas = preload("res://scripts/atlas.gd")
const Art = preload("res://scripts/botanical_art.gd")
var canvas := Node2D.new()

func _initialize() -> void:
	run.call_deferred()

func label(point: Vector2,words: String,size: int,tint: String) -> void:
	canvas.draw_string(ThemeDB.fallback_font,point-Vector2(115,0),words,HORIZONTAL_ALIGNMENT_CENTER,230,size,Color(tint))

func draw() -> void:
	canvas.draw_rect(Rect2(0,0,960,540),Color("2f2628"))
	for i in 12:
		var x := 120+240*(i%4)
		var y := 180*floori(i/4.0)
		if i==0:
			label(Vector2(x,y+54),"FERN HOLLOW",13,"dfaf65")
			label(Vector2(x,y+93),"Companions",26,"fff0c9")
			label(Vector2(x,y+129),"Plant  ×  Creature",14,"bfca88")
			continue
		var id: String = Atlas.FLORA.keys()[i-1]
		var info: Array = Atlas.FLORA[id]
		var ink := Color(info[5])
		canvas.draw_rect(Rect2(x-117,y+3,234,174),Color("393032").lerp(ink,0.075))
		canvas.draw_rect(Rect2(x-27,y+103,54,6),Color("251e22"))
		Art.draw(canvas,"ally_"+id,Vector2(x,y+106),Vector2(5,5))
		label(Vector2(x,y+135),info[4],18,"fff0cd")
		label(Vector2(x,y+157),info[0]+" × "+Atlas.FAUNA[info[3]][0],13,"e2c79e")

func run() -> void:
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	canvas.draw.connect(draw)
	root.add_child(canvas)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://Companions.png")
	quit()
