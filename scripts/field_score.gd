extends Node

# Only this player plays music. Always fade to silence before swapping its stream.
const TRACKS := {
	"idle":preload("res://assets/music/idle.wav"),
	"mire":preload("res://assets/music/mire.wav"),
	"frost":preload("res://assets/music/frost.wav"),
	"cinder":preload("res://assets/music/cinder.wav"),
	"night":preload("res://assets/music/night.wav"),
	"combat":preload("res://assets/music/combat.wav"),
	"stag":preload("res://assets/music/stag.wav"),
	"queen":preload("res://assets/music/queen.wav"),
	"maw":preload("res://assets/music/maw.wav"),
}
const BIOMES := ["mire","frost","cinder"]
const LEVEL := 0.19
var music := AudioStreamPlayer.new()
var current := ""
var gain := 0.0
var battle_hold := 0.0
var poll := 0.0
var wanted := ""
@onready var arena := $"../Combat"
@onready var wild := $"../Wilderness"
@onready var journal := $"../Journal"

func _ready() -> void:
	music.bus = "Music"
	music.name = "Music"
	add_child(music)
	arena.attacked.connect(on_action)
	$"../Waves".launched_wave.connect(func() -> void:
		if not wild.Atlas.in_cave(arena.player.position):
			arena.attacked.emit("wave_call"))

func on_action(cue: String) -> void:
	if cue in ["claw","ice_hit","quill","growl","thump"]:
		battle_hold = 3.5

func select_track() -> String:
	if journal.startup or $"../Awakening".active or arena.survival.health<=0:
		return ""
	var point: Vector2 = arena.player.position
	for actor in arena.enemies:
		if actor.boss:
			if wild.Atlas.inside(actor,point) and (actor.alerted or actor.flash>0 or not actor.boss.move.is_empty()):
				return actor.species
		elif not actor.neutral() and actor.origin!="retreat" and point.distance_to(actor.position)<335:
			if actor.alerted or actor.attached or actor.windup>0 or actor.flash>0:
				battle_hold = 3.5
	if battle_hold>0:
		return "combat"
	if wild.Atlas.in_cave(point):
		return "frost"
	if arena.survival.night:
		return "night"
	for i in BIOMES.size():
		if wild.in_region(point,i):
			return BIOMES[i]
	return "idle"

func _process(delta: float) -> void:
	if journal.startup or $"../Awakening".active:
		battle_hold = 0
		wanted = ""
		poll = 0
	else:
		battle_hold = maxf(0,battle_hold-delta)
		poll -= delta
		if poll<=0:
			poll = 0.12
			wanted = select_track()
	transition(delta)

func transition(delta: float) -> void:
	if current!=wanted:
		gain = move_toward(gain,0,delta/0.65)
		if gain<=0:
			music.stop()
			current = wanted
			if not current.is_empty():
				var loop: AudioStreamWAV = TRACKS[current].duplicate()
				loop.loop_end = roundi(loop.get_length()*loop.mix_rate)
				loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
				music.stream = loop
				music.volume_db = -80
				if DisplayServer.get_name()!="headless":
					music.play()
	elif current!="":
		gain = move_toward(gain,1,delta/1.15)
	music.volume_db = linear_to_db(maxf(0.0001,smoothstep(0,1,gain)*LEVEL))
