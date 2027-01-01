extends Node

const Player = preload("res://scripts/player.gd")
@onready var player: Player = get_parent()
@onready var cursor := get_viewport().get_mouse_position()

var wait_for_release := false
var touch: Control

func movement_input() -> Vector2:
	if touch and not touch.movement.is_zero_approx():
		return touch.movement
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")

func interacting() -> bool:
	return Input.is_key_pressed(KEY_F) or (touch!=null and touch.interact_id>=0)

var destination := Vector2.INF
var reach := 0.0
var pending := Callable()
var tool := ""
var slot := -1
var route := PackedVector2Array()
var retry := 0.0
var stalled := 0.0
var last_position := Vector2.ZERO

func stop_walk() -> void:
	pending = Callable()
	route.clear()
	destination = Vector2.INF

func approach(point: Vector2,radius: float,action: Callable) -> void:
	stop_walk()
	if player.position.distance_to(point)<=radius:
		action.call()
		return
	var field := $"../../Foraging"
	slot = field.selected
	tool = field.bag.slots[slot].get("id","")
	destination = point
	reach = radius
	pending = action
	last_position = player.position
	stalled = 0.0
	retry = 0.0

func walk_to_action(delta: float,field: Node) -> Vector2:
	if not pending.is_valid() or field.selected!=slot or field.bag.slots[slot].get("id","")!=tool:
		stop_walk()
		return Vector2.ZERO
	if player.stun_time>0 or player.immobilized or player.grass_time>0 or player.dash_left>0:
		return Vector2.ZERO
	if player.position.distance_to(destination)<=reach-3:
		var action := pending
		stop_walk()
		action.call()
		return Vector2.ZERO
	stalled += delta
	if player.position.distance_to(last_position)>10:
		last_position = player.position
		stalled = 0
	if stalled>1.25:
		field.tell("Can't reach that spot")
		stop_walk()
		return Vector2.ZERO
	retry -= delta
	if retry<=0:
		route = $"../../Combat".path(player.position,destination)
		retry = 0.45
	while not route.is_empty() and player.position.distance_to(route[0])<6:
		route.remove_at(0)
	return player.position.direction_to(destination if route.is_empty() else route[0])

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed or event is InputEventKey and event.pressed and not event.echo:
		stop_walk()
	if event is InputEventMouseMotion:
		cursor = event.position

func _physics_process(delta: float) -> void:
	if $"../Avatar".wake>=0 or $"../../Session".state.health<=0 or $"../../Overlay/Guide".page!=0:
		stop_walk()
		return
	if wait_for_release and not Input.is_action_pressed("dash") and not Input.is_action_just_pressed("dash"):
		wait_for_release = false
	var field := $"../../Foraging"
	var typing: bool = (field.network()!=null and field.network().menu.opened) or field.opened and ($"../../Overlay/Recipes".filters.editing if field.crafting_open else $"../../Overlay/PackUI".filters.editing)
	var movement := Vector2.ZERO if typing or (field.use_left>0 and field.reload_recipe==null) else movement_input()
	var dash := Input.is_action_just_pressed("dash")
	if touch:
		dash = touch.take_dash() or dash
	if destination.is_finite():
		if not movement.is_zero_approx() or typing or field.opened or field.use_left>0 or dash:
			stop_walk()
		else:
			movement = walk_to_action(delta,field)
	if field.reload_recipe!=null:
		movement *= 0.4
	elif $"../../Combat".attack_time>0:
		movement *= 0.7
	var facing := player.get_canvas_transform().affine_inverse() * cursor - player.global_position
	if touch:
		facing = touch.facing(movement)
	player.advance(delta, movement, facing, field.use_left<=0 and not wait_for_release and not typing and dash)
