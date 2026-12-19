extends Resource

@export_range(0.01, 10000) var cycle_seconds: float = 600.0
@export_range(0.01, 10000) var fade_seconds: float = 20.0
@export_range(0.01, 10000) var health_max: float = 100.0
@export_range(0.01, 10000) var hunger_max: float = 100.0
@export_range(0, 10000) var idle_percent: float = 2.0
@export_range(0, 10000) var moving_percent: float = 4.0
@export_range(0.01, 10000) var hunger_interval: float = 30.0
@export_range(0.01, 10000) var starvation_per_second: float = 2.0
@export_range(0.01, 10000) var warning_seconds: float = 5.0
@export_range(0.01, 10000) var light_radius: float = 170.0
@export_range(0.01, 10000) var reach: float = 88.0
@export_range(0, 10000) var initial_fuel: float = 720.0
@export_range(0.01, 10000) var wood_seconds: float = 120.0
@export_range(0.01, 10000) var capacity: float = 1200.0
@export_range(0.01, 10000) var debug_speed: float = 20.0

func night_seconds(day: int) -> float:
	# Day 1 is 30% night. Add two percentage points a day through day 11.
	return cycle_seconds*clampi(30+2*(day-1),30,50)/100.0
