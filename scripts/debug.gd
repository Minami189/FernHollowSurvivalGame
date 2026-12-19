extends CanvasLayer

@onready var player := $"../Player" as CharacterBody2D

func _ready() -> void:
	visible = false
	set_process(get_parent().testing_enabled())
	var background := StyleBoxFlat.new()
	background.bg_color = Color("06191fea")
	background.set_content_margin_all(6)
	$Readout.add_theme_stylebox_override("normal", background)

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("toggle_debug"):
		visible = not visible
	if visible:
		$Readout.text = "  FERN HOLLOW    /    %d FPS    •    %s    •    %d px/s  \n  WASD  Move     Mouse  Aim     Space  Dash     F3  Hide    N  Night    B  Day    T  Speed  " % [
			Engine.get_frames_per_second(), Vector2i(player.position), player.get_real_velocity().length()]
