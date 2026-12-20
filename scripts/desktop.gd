extends Node

const Player = preload("res://scripts/player.gd")
@onready var player: Player = get_parent()
@onready var cursor := get_viewport().get_mouse_position()

var wait_for_release := false

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		cursor = event.position

func _physics_process(delta: float) -> void:
	if $"../Avatar".wake>=0 or $"../../Session".state.health<=0 or $"../../Overlay/Guide".page!=0:
		return
	if wait_for_release and not Input.is_action_pressed("dash") and not Input.is_action_just_pressed("dash"):
		wait_for_release = false
	var field := $"../../Foraging"
	var typing: bool = (field.network()!=null and field.network().menu.opened) or field.opened and ($"../../Overlay/Recipes".filters.editing if field.crafting_open else $"../../Overlay/PackUI".filters.editing)
	var movement := Vector2.ZERO if typing or (field.use_left>0 and field.reload_recipe==null) else Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if field.reload_recipe!=null:
		movement *= 0.4
	elif $"../../Combat".attack_time>0:
		movement *= 0.7
	var target := player.get_canvas_transform().affine_inverse() * cursor
	player.advance(delta, movement, target - player.global_position, field.use_left<=0 and not wait_for_release and not typing and Input.is_action_just_pressed("dash"))
