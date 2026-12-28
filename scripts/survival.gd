extends RefCounted

const Settings = preload("res://scripts/survival_settings.gd")
signal healed
signal hurt
signal lost_hp(amount: float)
signal darkness_hit
var guard: Callable
var tuning: Settings
var day := 1
var night := false
var elapsed := 0.0
const Vitality = preload("res://scripts/vitality.gd")
var life: Vitality
var health: float:
	get: return life.current
	set(value): life.current = clampf(value,0,life.maximum)
var hunger: float
var fuel: float
const Pack = preload("res://scripts/pack.gd")
var bag := Pack.new()
var wood: int:
	get: return bag.total("wood")
var exposure := 0.0
var cause := ""

func _init(config: Settings) -> void:
	tuning = config
	life = Vitality.new(Vitality.Team.PLAYER,tuning.health_max)
	hunger = tuning.hunger_max
	fuel = minf(tuning.initial_fuel, tuning.capacity)

func heal(amount: float) -> void:
	if amount>0 and health>0 and health<life.maximum:
		health += amount
		healed.emit()

func damage(amount: float,reason: String) -> bool:
	if health<=0 or amount<=0 or (guard.is_valid() and guard.call()):
		return false
	var before := health
	if not life.hit(Vitality.Team.WILD,amount):
		return false
	hurt.emit()
	lost_hp.emit(before-health)
	if health<=0:
		cause = reason
	return true

func refuel(distance: float) -> bool:
	if health <= 0 or distance > tuning.reach or wood <= 0 or fuel >= tuning.capacity:
		return false
	bag.spend("wood",1)
	fuel = minf(tuning.capacity, fuel + tuning.wood_seconds)
	return true

var sheltered := false

func safe(distance: float) -> bool:
	return sheltered or not night or (fuel > 0 and distance <= tuning.light_radius)

func night_share() -> float:
	return tuning.night_seconds(day)/tuning.cycle_seconds

func duration() -> float:
	var dark := tuning.night_seconds(day)
	return dark if night else tuning.cycle_seconds-dark

func advance(seconds: float, moving: bool, distance: float) -> void:
	# Split at boundaries so a partial tick of darkness never counts as a full one.
	while seconds > 0.0 and health > 0:
		var step := minf(seconds, maxf(0,duration()-elapsed))
		if fuel > 0:
			step = minf(step, fuel)
		if safe(distance):
			exposure = 0.0
		else:
			step = minf(step, tuning.warning_seconds - exposure)
			exposure += step
		_feed(step, moving)
		fuel = maxf(0, fuel - step)
		elapsed += step
		seconds -= step
		if exposure >= tuning.warning_seconds - 0.000001:
			exposure = 0.0
			if damage(50,"Lost in darkness"):
				darkness_hit.emit()
		if elapsed >= duration() - 0.000001:
			elapsed = 0
			night = not night
			if not night:
				day += 1
				exposure = 0

func _feed(step: float, moving: bool) -> void:
	var rate := tuning.moving_percent if moving else tuning.idle_percent
	var drain := tuning.hunger_max * rate / (100.0 * tuning.hunger_interval)
	var starving := step if hunger <= 0 else 0.0
	if drain > 0:
		starving = maxf(0, step - hunger / drain)
	hunger = maxf(0, hunger - drain * step)
	damage(starving*tuning.starvation_per_second,"Starvation")

func snapshot() -> Dictionary:
	return {"day": day, "night": night, "elapsed": elapsed, "health": health,
		"hunger": hunger, "fuel": fuel, "items": bag.snapshot(), "exposure": exposure, "cause": cause}

func restore(state: Dictionary) -> void:
	for key in snapshot():
		if key == "items":
			bag.restore_slots(state.items)
		else:
			set(key, state[key])
