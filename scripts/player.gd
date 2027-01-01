extends CharacterBody2D

const MotionSettings = preload("res://scripts/motion_settings.gd")

@export var settings: MotionSettings
const Atlas = preload("res://scripts/atlas.gd")
var stun_time := 0.0
const SHIELD_SECONDS := 5.0
const HART_COOLDOWN := 20.0
var hart_cooldown := 0.0
var shield_time := 0.0
var grass_time := 0.0
var slow_time := 0.0
var pollen := false
var recoil := Vector2.ZERO
var aim := Vector2.RIGHT
var frost_slow := false
var immobilized := false
var chilled := false
var dash_bars := 7
var speed_bonus := 0
var riding := false
signal dashed
const DASH_COST := 3
# Time needed to refill missing segments, stored in the existing save field.
var cooldown_left := 0.0
var dash_left := 0.0
var dash_rate := 0.4
var has_dashed := false
var _dash_direction := Vector2.ZERO

# Called once per physics tick by the active controller.
func party_speed_multiplier() -> float:
	return 1.1 if riding else 1.0

func advance(delta: float, movement: Vector2, facing: Vector2, dash: bool) -> void:
	hart_cooldown = maxf(0,hart_cooldown-delta)
	if hart_cooldown<0.000001:
		hart_cooldown = 0.0
	shield_time = maxf(0,shield_time-delta)
	if shield_time<0.000001:
		shield_time = 0.0
	grass_time = maxf(0,grass_time-delta)
	slow_time = maxf(0,slow_time-delta)
	if stun_time>0:
		stun_time = maxf(0,stun_time-delta)
		if stun_time<0.000001:
			stun_time = 0.0
		movement = Vector2.ZERO
		dash = false
		dash_left = 0
	if grass_time>0 or immobilized:
		velocity = Vector2.ZERO
		dash_left = 0
		recoil = Vector2.ZERO
		return
	if slow_time>0:
		movement *= 0.55
	elif pollen:
		movement *= 0.75
	if not facing.is_zero_approx():
		aim = facing.normalized()
	var cost := settings.cooldown*DASH_COST/7.0
	if dash and cooldown_left+cost<=settings.cooldown*dash_bars/7.0+0.00001 and dash_left<=0.00001:
		_dash_direction = aim if movement.is_zero_approx() else movement.normalized()
		has_dashed = true
		dashed.emit()
		dash_left = settings.dash_duration
		cooldown_left = minf(settings.cooldown*dash_bars/7.0,cooldown_left+cost)
	var burst := minf(delta, dash_left)
	# Exposure gradually ties up three bars. At least one dodge can recover.
	var reserve := settings.cooldown*3.0/7.0 if chilled else 0.0
	cooldown_left = move_toward(cooldown_left,reserve,(delta-burst)*(0.055 if cooldown_left<reserve else dash_rate))
	dash_left = maxf(0.0, dash_left - burst)
	velocity = movement.limit_length() * (settings.walk_speed+speed_bonus) * (0.9 if Atlas.wading(position) else 1.0)
	velocity *= party_speed_multiplier()
	if burst > 0.0:
		velocity = velocity.lerp(_dash_direction * settings.dash_speed, burst / delta)
	if frost_slow:
		velocity *= 0.7
	velocity += recoil
	recoil = recoil.move_toward(Vector2.ZERO,1600.0*delta)
	move_and_slide()
