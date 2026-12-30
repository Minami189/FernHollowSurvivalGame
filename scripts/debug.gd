extends CanvasLayer

@onready var player := $"../Player" as CharacterBody2D

func _ready() -> void:
	visible = false
	RenderingServer.frame_post_draw.connect(record_frame)
	var background := StyleBoxFlat.new()
	background.bg_color = Color("06191fea")
	background.set_content_margin_all(6)
	$Readout.add_theme_stylebox_override("normal", background)

var last_us := 0
var refresh_us := 0
var samples := PackedInt64Array()
var elapsed_us := 0

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug"):
		visible = not visible

func record_frame() -> void:
	if not visible:
		last_us = 0
		return
	var now := Time.get_ticks_usec()
	if not last_us:
		samples.clear()
		elapsed_us = 0
		last_us = now
		return
	var interval := now-last_us
	last_us = now
	samples.append(interval)
	elapsed_us += interval
	while samples.size()>1 and elapsed_us-samples[0]>=1000000:
		elapsed_us -= samples[0]
		samples.remove_at(0)
	if now<refresh_us or elapsed_us<=0:
		return
	refresh_us = now+200000
	var sorted := samples.duplicate()
	sorted.sort()
	var p99 := sorted[ceili(sorted.size()*0.99)-1]
	$Readout.text = "  FERN HOLLOW   •   %.0f FPS   •   %.1f ms avg   •   %.1f ms p99   •   %.1f ms worst   •   %d Hz physics  \n  %s   •   %d px/s     F3 Hide  " % [
		samples.size()*1000000.0/elapsed_us,elapsed_us*0.001/samples.size(),p99*0.001,sorted[-1]*0.001,
		Engine.physics_ticks_per_second,Vector2i(player.position),player.get_real_velocity().length()]
	var net := get_parent().get_node_or_null("Coop")
	if net!=null and net.ready_to_play:
		$Readout.text += "   "+net.ping_text()
	if get_parent().testing_enabled():
		$Readout.text += "   N Night   B Day   T Speed"
