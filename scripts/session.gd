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
	return player.global_position.distance_to(fire.global_position)

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	var down: bool = state.health<=0 and get_parent().online
	if down:
		state.health = 100
	state.sheltered = down or $"../Garden".in_light(player.position)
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
