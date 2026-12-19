extends Resource

@export var ammo_capacity := 0
@export var damage := 0.0
@export var interval := 0.0
@export var reach := 0.0
@export var travel_speed := 0.0
@export var arc_degrees := 0.0

@export var id: String
@export var title: String
@export var stack_limit: int = 20
@export var durability: int = 0
@export var nutrition: float = 0
@export var tool: String
@export var strikes: int = 1
@export var yield_count: int = 1
@export_range(1,30) var regrow_days := 1
@export var repair: Dictionary = {}
