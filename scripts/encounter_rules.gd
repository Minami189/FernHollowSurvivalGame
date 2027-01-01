extends Resource

# No run state belongs here. Both directors can share this configuration.
@export_group("Wilderness")
@export var camp_radius := 640.0
@export var grace_seconds := 15.0
@export var starting_roamers := 18
@export var extra_per_day := 4
@export var wild_cap := 62
@export var roaming_weights := {"briar":43.0,"skipper":16.0,"mottle":13.0,"quiller":28.0}
@export var den_count := 12
@export var grove_plants := 2
@export var scattered_plants := 96
@export_range(0.0,1.0) var outer_bias := 0.78
@export_group("Night")
@export var warning_seconds := 12.0
@export var initial_waves := 2
@export var max_waves := 3
@export var attackers_per_wave := 2
@export var group_cap := 16
@export var active_cap := 30
@export var spawn_radius := 640.0
@export var retreat_seconds := 9.0
# Species omitted from these tables default to weight 1.
@export var ranged_variants := {}
@export var opening_weights := {"briar":7.0,"skipper":1.0,"mottle":0.0}
@export var late_weights := {"briar":5.0,"skipper":2.4,"mottle":1.6,"quiller":2.0}

func roamer(pool: Array,rng: RandomNumberGenerator) -> String:
	var weights := PackedFloat32Array()
	for id in pool:
		weights.append(roaming_weights.get(id,1.0))
	return pool[rng.rand_weighted(weights)]

func population(day: int,night: bool) -> int:
	return mini(wild_cap,starting_roamers+(day-1)*extra_per_day+(6 if night else 0))

func wave_count(day: int) -> int:
	return mini(max_waves,initial_waves+floori((day-1)/5.0))

func strength(day: int,index: int) -> int:
	return mini(group_cap,attackers_per_wave+day-1+index-(1 if day in [2,3] and index==0 else 0))

func interval(day: int) -> float:
	return maxf(3.0,10.0-(day-1)*0.75)

func wave_species(pool: Array,day: int,index: int,rng: RandomNumberGenerator) -> String:
	var weights := PackedFloat32Array()
	var progress := clampf((day-1+index)/6.0,0,1)
	for id in pool:
		weights.append(lerpf(opening_weights.get(id,1.0),late_weights.get(id,1.0),progress))
	return pool[rng.rand_weighted(weights)]
