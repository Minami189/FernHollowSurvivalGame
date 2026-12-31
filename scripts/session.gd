extends Node

const Survival = preload("res://scripts/survival.gd")
var state := Survival.new(preload("res://data/survival.tres"))
var speed := 1.0
@onready var player: CharacterBody2D = $"../Player"
@onready var fire: Node2D = $"../Campfire"

func _ready() -> void:
	state.guard = $"../Garden".protect_player
	state.darkness_hit.connect(func() -> void:
		player.stun_time = maxf(0.2,player.stun_time)
		player.recoil = -player.aim*320
		$"../Foraging".cancel_use())

func distance() -> float:
	return player.global_position.distance_to(fire.global_position) if fire.visible else INF

func hearth() -> Node2D:
	var closest: Node2D = fire if fire.visible else null
	var best := distance()
	for plant in $"../Garden".plants:
		if plant.kind=="fire_kit" and plant.position.distance_to(player.position)<best:
			best = plant.position.distance_to(player.position)
			closest = plant
	return closest

func fire_point() -> Vector2:
	var node := hearth()
	return node.position if node else Vector2.INF

func fire_fuel() -> float:
	var node := hearth()
	return state.fuel if node==fire else (node.fuel if node else 0.0)

func hearth_at(point: Vector2) -> Node2D:
	if not point.is_finite():
		return hearth()
	if fire.visible and fire.position==point:
		return fire
	for plant in $"../Garden".plants:
		if plant.kind=="fire_kit" and plant.position==point:
			return plant
	return null

func stoke(point := Vector2.INF) -> bool:
	var node := hearth_at(point)
	if node==fire:
		return state.refuel(distance())
	if not node or node.position.distance_to(player.position)>state.tuning.reach or node.fuel>=state.tuning.capacity or not state.bag.spend("wood",1):
		return false
	node.fuel = minf(state.tuning.capacity,node.fuel+state.tuning.wood_seconds)
	return true

func dismantle() -> void:
	if not fire.visible:
		return
	var kit := preload("res://scripts/pack.gd").make("fire_kit")
	kit.stored_fuel = float(state.fuel)
	fire.hide()
	state.fuel = 0
	$"../Garden".cancel()
	$"../Foraging".spawn_drop(kit,fire.position)

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	var down: bool = state.health<=0 and get_parent().online
	if down:
		state.health = 100
	state.sheltered = down or preload("res://scripts/atlas.gd").in_cave(player.position) or $"../Garden".in_light(player.position)
	state.advance(delta * speed, player.get_real_velocity().length_squared() > 0.01, distance())
	if down:
		state.health = 0
	if state.health <= 0 and not get_parent().online:
		get_tree().paused = true

func _unhandled_key_input(event: InputEvent) -> void:
	if get_parent().online or not event.is_pressed() or event.is_echo():
		return
	if state.health <= 0:
		if event.is_action_pressed("restart_run"):
			get_tree().paused = false
			$"../Journal".restart()
		return
	if event.is_action_pressed("pause_run"):
		get_tree().paused = not get_tree().paused
	if get_tree().paused or not get_parent().testing_enabled():
		return
	if event.keycode == KEY_B or event.keycode == KEY_N:
		state.night = event.keycode == KEY_N
		state.elapsed = 0
		state.exposure = 0
	if event.keycode == KEY_T:
		speed = state.tuning.debug_speed if speed == 1 else 1.0
