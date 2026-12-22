extends Node

const SONGS := [
	preload("res://assets/sounds/song0.wav"),
	preload("res://assets/sounds/song1.wav"),
	preload("res://assets/sounds/song2.wav")
]
@export_range(-60,0) var bird_db := -27.0
@export_range(0,12) var distance_falloff_db := 7.0
@export var minimum_gap := 2.5
@export var maximum_gap := 7.5
@export_range(-60,0) var woodland_db := -19.0
var woodland := AudioStreamPlayer.new()
var birds := AudioStreamPlayer.new()
var random := RandomNumberGenerator.new()
var delay := 1.5
var last := -1

func _ready() -> void:
	birds.bus = "Game"
	woodland.bus = "Game"
	add_child(birds)
	add_child(woodland)
	var recording := preload("res://assets/sounds/woodland.ogg")
	recording.loop = true
	woodland.stream = recording
	woodland.volume_db = woodland_db
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	birds.volume_db = bird_db

func _process(delta: float) -> void:
	if $"../Session".state.night:
		if woodland.playing:
			woodland.stop()
		if birds.playing:
			birds.stop()
		return
	if not woodland.playing:
		woodland.play(random.randf_range(0, woodland.stream.get_length()))
	delay -= delta
	if delay <= 0:
		last = (last+random.randi_range(1,SONGS.size()-1))%SONGS.size()
		birds.stream = SONGS[last]
		birds.pitch_scale = random.randf_range(0.87,1.09)
		birds.volume_db = bird_db - distance_falloff_db * sqrt(random.randf())
		birds.play()
		delay = random.randf_range(minimum_gap,maximum_gap)

func _exit_tree() -> void:
	woodland.stop()
	birds.stop()
