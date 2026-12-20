extends RefCounted

# A short playback buffer in the sender's physics ticks. Never use packet
# arrival intervals as walking speed. Two arrivals can share a render frame.
const LAG := 4.0
const MAX_LEAD := 2.0
const TELEPORT := 112.0
var samples: Array[Vector2] = []
var ticks: Array[int] = []
var cursor := 0.0
var rate := 1.0
var point := Vector2.ZERO
var velocity := Vector2.ZERO

func reset() -> void:
	samples.clear()
	ticks.clear()
	velocity = Vector2.ZERO

func push(tick: int,p: Vector2) -> void:
	if not ticks.is_empty():
		if tick<=ticks.back():
			return
		if tick-ticks.back()>18 or samples.back().distance_squared_to(p)>TELEPORT*TELEPORT:
			reset()
	if ticks.is_empty():
		cursor = tick-LAG
		point = p
		rate = 1.0
	else:
		var drift := tick-LAG-cursor
		# Ease the playback clock back into sync without rewinding a frame.
		rate = clampf(1.0+drift*0.025,0.92,1.08)
		cursor = maxf(cursor,tick-10.0)
	ticks.append(tick)
	samples.append(p)
	if ticks.size()>12:
		ticks.pop_front()
		samples.pop_front()

func advance(delta: float) -> Vector2:
	if ticks.is_empty() or delta<=0:
		return point
	cursor = minf(cursor+delta*Engine.physics_ticks_per_second*rate,ticks.back()+MAX_LEAD)
	while ticks.size()>2 and ticks[1]<=cursor:
		ticks.pop_front()
		samples.pop_front()
	var old := point
	if ticks.size()>=2:
		var fraction := maxf(0.0,(cursor-ticks[0])/(ticks[1]-ticks[0]))
		point = samples[0].lerp(samples[1],fraction)
	velocity = (point-old)/delta
	return point
