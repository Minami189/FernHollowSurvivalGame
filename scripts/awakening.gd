extends CanvasLayer

const DURATION := 3.25
@onready var avatar := $"../Player/Avatar"
@onready var session := $"../Session"
@onready var overlay := $"../Overlay"
var elapsed := 0.0
var veil: ColorRect
var prompt: Label

var active := false

func _ready() -> void:
	set_process(false)
	set_process_input(false)
	hide()
	if get_parent().play_intro:
		begin()

func begin() -> void:
	active = true
	elapsed = 0.0
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)
	set_process_input(true)
	show()
	if not veil:
		veil = ColorRect.new()
		prompt = Label.new()
		add_child(veil)
		add_child(prompt)
	prompt.modulate.a = 0
	avatar.queue_redraw()
	overlay.hide()
	session.process_mode = Node.PROCESS_MODE_DISABLED
	overlay.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().paused = true
	avatar.wake = 0
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color("181529")
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.text = "Tap to wake up" if get_parent().touch_enabled else "Space   •   Wake up"
	prompt.modulate = Color("ffedc2",0)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	prompt.offset_top = -58
	prompt.offset_bottom = -10

func _process(delta: float) -> void:
	if not active:
		return
	elapsed += delta
	veil.color.a = 1.0-smoothstep(0.0,1.6,elapsed)
	prompt.modulate.a = smoothstep(0.55,1.2,elapsed)*(1.0-smoothstep(2.2,2.8,elapsed))
	avatar.wake = elapsed
	avatar.queue_redraw()
	if elapsed>=DURATION:
		finish()

func _input(event: InputEvent) -> void:
	if active and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SPACE:
		get_viewport().set_input_as_handled()
		finish()

func finish() -> void:
	active = false
	set_process(false)
	set_process_input(false)
	hide()
	$"../Player/Desktop".wait_for_release = true
	avatar.wake = -1
	avatar.queue_redraw()
	session.process_mode = Node.PROCESS_MODE_ALWAYS
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	overlay.show()
	get_tree().paused = false
