extends Node2D

var time := 0.0

func _process(delta: float) -> void:
	time += delta
	queue_redraw()

func _draw() -> void:
	var session := get_node_or_null("../Session")
	if session==null:
		session = get_node("../../Session")
	paint(self,session.state.fuel,time)

static func paint(canvas: Node2D,fuel: float,clock: float) -> void:
	canvas.draw_set_transform(Vector2.ZERO, 0, Vector2(2,2))
	canvas.draw_rect(Rect2(-11,-2,22,7), Color("100d27"))
	for i in 10:
		var angle := TAU * i / 10
		var p := Vector2(roundf(9*cos(angle)), roundf(4*sin(angle)))
		canvas.draw_rect(Rect2(p-Vector2(2,1),Vector2(4,3)), Color("514465"))
		canvas.draw_rect(Rect2(p-Vector2(2,2),Vector2(3,2)), Color("a69494"))
	for side in [-1,1]:
		canvas.draw_line(Vector2(6*side,-3), Vector2(-6*side,2), Color("a35440"), 3)
	if fuel <= 0:
		return
	for x in range(-6,7):
		var height: float = 13 - abs(x) * 1.4 + sin(x*1.5 + clock*9)*2
		for i in 3:
			var h := maxi(1,roundi(height*(1-0.3*i)))
			canvas.draw_rect(Rect2(x,-h,1,h+1),Color(["ff365a","ff8828","fff298"][i]))
	for i in 5:
		canvas.draw_rect(Rect2(roundf(sin(clock*3+i)*5),-10-floorf(fmod(clock*12+i*4,20)),1,1),Color("ffcc72"))
