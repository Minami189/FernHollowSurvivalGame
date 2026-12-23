extends RefCounted

# Last stroke wins. Store one horizontal span per scan line, not a body per dab.
const STEP := 12
var rows := {}
var bounds := Rect2()

func _init(strokes: Array) -> void:
	for stroke in strokes:
		var radius: int = stroke[0]
		for point in stroke[2]:
			for y in range(floori((point.y-radius)/STEP)*STEP,ceili(point.y+radius),STEP):
				var dy: float = y+STEP*0.5-point.y
				if absf(dy)>=radius:
					continue
				var width := roundi(sqrt(radius*radius-dy*dy))
				var left := roundi(point.x)-width
				var right := roundi(point.x)+width
				if right<=left:
					continue
				var row: Array = rows.get(y,[])
				var next := []
				var tone: int = stroke[1]
				for span in row:
					if span.y<left or span.x>right:
						next.append(span)
					elif span.z==tone:
						left = mini(left,span.x)
						right = maxi(right,span.y)
					else:
						if span.x<left:
							next.append(Vector3i(span.x,left,span.z))
						if span.y>right:
							next.append(Vector3i(right,span.y,span.z))
				next.append(Vector3i(left,right,tone))
				rows[y] = next
				var box := Rect2(left,y,right-left,STEP)
				bounds = bounds.merge(box) if bounds.has_area() else box

func apply(water: StaticBody2D) -> void:
	for y in rows:
		for span in rows[y]:
			if span.z>=0:
				water.strip(Rect2(span.x,y,span.y-span.x,STEP),-1,span.z)

func cut(water: StaticBody2D,box: Rect2,slot: int,tone: int) -> void:
	if slot>=0 or not bounds.intersects(box):
		water.strip(box,slot,tone)
		return
	var pieces := [box]
	for y in range(floori(box.position.y/STEP)*STEP,ceili(box.end.y),STEP):
		for span in rows.get(y,[]):
			var brush := Rect2(span.x,y,span.y-span.x,STEP)
			for i in range(pieces.size()-1,-1,-1):
				var part: Rect2 = pieces[i]
				var overlap := part.intersection(brush)
				if not overlap.has_area():
					continue
				pieces.remove_at(i)
				if part.position.y<overlap.position.y:
					pieces.append(Rect2(part.position,Vector2(part.size.x,overlap.position.y-part.position.y)))
				if part.end.y>overlap.end.y:
					pieces.append(Rect2(part.position.x,overlap.end.y,part.size.x,part.end.y-overlap.end.y))
				if part.position.x<overlap.position.x:
					pieces.append(Rect2(part.position.x,overlap.position.y,overlap.position.x-part.position.x,overlap.size.y))
				if part.end.x>overlap.end.x:
					pieces.append(Rect2(overlap.end.x,overlap.position.y,part.end.x-overlap.end.x,overlap.size.y))
	for part in pieces:
		if part.size.x>0.01 and part.size.y>0.01:
			water.strip(part,slot,tone)
