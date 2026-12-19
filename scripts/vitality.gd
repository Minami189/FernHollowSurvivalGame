extends RefCounted

enum Team { PLAYER, WILD }
var team: Team
var maximum: float
var current: float

func _init(side: Team, capacity: float) -> void:
	team = side
	maximum = capacity
	current = maximum

func hit(source: Team, amount: float) -> bool:
	if source == team or amount <= 0 or current <= 0:
		return false
	current = maxf(0.0,current-amount)
	return true
