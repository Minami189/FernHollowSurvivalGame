extends RefCounted

const WARNING := 0.36
const FLASH := 0.24
const RADIUS := 24.0
const REACH := 480.0

static func sparks(canvas: Node2D, point: Vector2, progress: float) -> void:
	for i in 4:
		var spark := point+Vector2((i%2)*13-7,-fmod(progress*83+i*20,80))
		canvas.draw_rect(Rect2(spark.round(),Vector2(2,7)),Color("b6fcff"))

static func bolt(canvas: Node2D, point: Vector2, left: float) -> void:
	var points := PackedVector2Array([point])
	var frame := int(left*24)
	for i in range(1,10):
		points.append(point+Vector2([8,-5,3,-11,7][(i+frame)%5],-i*15))
	canvas.draw_polyline(points,Color("5968e9a3"),9)
	canvas.draw_polyline(points,Color("76eaff"),5)
	canvas.draw_polyline(points,Color("faffed"),2)
	canvas.draw_arc(point,17,0,TAU,16,Color("99f9ff"),2)

static func paint(canvas: Node2D, point: Vector2, age: float) -> void:
	if age>=WARNING:
		bolt(canvas,point,WARNING+FLASH-age)
		return
	var progress := age/WARNING
	canvas.draw_circle(point,RADIUS,Color("409eff40"))
	canvas.draw_arc(point,RADIUS,0,TAU,28,Color("ff806a"),2)
	if progress>0:
		canvas.draw_arc(point,RADIUS,-PI/2,TAU*progress-PI/2,28,Color("ffe28c"),3)
	sparks(canvas,point,progress)
