extends RefCounted

# A short playback buffer in the sender's physics ticks. Never use packet
# arrival intervals as walking speed. Two arrivals can share a render frame.
# Start with two ticks on stable links. Add cushion on late/bunched packets.
const LAG := 2.0
var delay := LAG
var elapsed_ticks := 0.0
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
	delay = LAG
	elapsed_ticks = 0.0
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
		var spacing: int = tick-ticks.back()
		var jitter := absf(elapsed_ticks-spacing)
		var target := clampf(minf(spacing,3)+jitter*1.5,LAG,6.0)
		delay = lerpf(delay,target,0.3 if target>delay else 0.055)
		var drift := tick-delay-cursor
		# Ease the playback clock back into sync without rewinding a frame.
		rate = clampf(1.0+drift*0.025,0.92,1.08)
		cursor = maxf(cursor,tick-10.0)
	elapsed_ticks = 0.0
	ticks.append(tick)
	samples.append(p)
	if ticks.size()>12:
		ticks.pop_front()
		samples.pop_front()

func advance(delta: float) -> Vector2:
	if ticks.is_empty() or delta<=0:
		return point
	elapsed_ticks += delta*Engine.physics_ticks_per_second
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
