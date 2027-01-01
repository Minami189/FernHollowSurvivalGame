extends Node2D

static func fanfare() -> AudioStreamWAV:
	var music := AudioStreamWAV.new()
	music.format = AudioStreamWAV.FORMAT_16_BITS
	music.mix_rate = 22050
	var notes := [392.0,493.88,587.33,783.99,987.77,1174.66]
	var pcm := PackedByteArray()
	pcm.resize(2*music.mix_rate*2)
	for sample in music.mix_rate*2:
		var t := float(sample)/music.mix_rate
		var value := 0.0
		for i in notes.size():
			var age := t-i*0.118
			if age<0:
				break
			var angle: float = age*TAU*notes[i]
			value += (sin(angle)+0.22*sin(angle*2)+0.12*sin(angle*3))*minf(1,age*120)*exp(-age*4.6)
		pcm.encode_s16(sample*2,roundi(clampf(value*6300,-32767,32767)))
	music.data = pcm
	return music

static func spirit_bell() -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var pcm := PackedByteArray()
	pcm.resize(sound.mix_rate*2)
	for i in sound.mix_rate:
		var t := float(i)/sound.mix_rate
		var a := TAU*830*t
		var value := sin(a)+0.42*sin(2.73*a)*exp(-5*t)+0.24*sin(4.18*a)*exp(-12*t)
		pcm.encode_s16(2*i,roundi(8200*value*minf(1,t*280)*exp(-6*t)))
	sound.data = pcm
	return sound

# One soft, sweeping pulse per half-second of channeling. Its tail
# fades before the next pulse so interrupted beams need no loop cleanup.
static func beam_pulse() -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var pcm := PackedByteArray()
	var samples := int(sound.mix_rate*0.48)
	pcm.resize(samples*2)
	var phase := 0.0
	for i in samples:
		var t := float(i)/sound.mix_rate
		phase += TAU*(235.0+390.0*exp(-t*22)+13*sin(TAU*9*t))/sound.mix_rate
		var envelope := smoothstep(0,0.012,t)*(1.0-smoothstep(0.27,0.48,t))
		var shimmer := sin(phase+0.7*sin(phase*2.03))+0.24*sin(phase*3.94)
		pcm.encode_s16(i*2,roundi(4900*shimmer*envelope*(0.8+0.2*sin(TAU*32*t))))
	sound.data = pcm
	return sound

const ALLY_PITCH := {"hound_roll":0.76,"coal_bite":1.38,"sun_cast":1.24,"shell_hit":0.72,"silk_reflect":1.55}
# Short, dry impacts. Door hinges bend in opposite directions and latch
# at different ends of the swing.
static func structure_sound(kind: String) -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var rng := RandomNumberGenerator.new()
	rng.seed = 619
	var pcm := PackedByteArray()
	var hinge := kind.begins_with("door")
	var rock := kind=="masonry_hit"
	pcm.resize(2*roundi(sound.mix_rate*(0.36 if hinge else 0.24)))
	var noise := 0.0
	for i in range(pcm.size()/2):
		var t := float(i)/sound.mix_rate
		noise = lerpf(noise,rng.randf_range(-1,1),0.65 if rock else 0.32)
		var age := t-0.21 if kind=="door_close" else t
		var value := 0.0
		if age>=0:
			var phase := TAU*age
			value = (sin(phase*(105 if rock else 154))+0.48*sin(phase*(713 if rock else 337)))*exp(-26*age)
			value += noise*2.5*exp(-age*(31 if rock else 73))
			value *= minf(1,age*900)
		if hinge and t<0.23:
			var pitch := 265+360*t if kind=="door_open" else 418-340*t
			var squeak := sin(TAU*t*pitch+0.45*sin(145*t))
			value = value*0.68+(0.24*squeak+noise*0.32)*sin(PI*t/0.23)
		pcm.encode_s16(i*2,roundi(clampf(value*8500,-32767,32767)))
	sound.data = pcm
	return sound

# Short, deterministic layers. Generate once, never on the firing frame.
static func weapon_sound(kind: String) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var pcm := PackedByteArray()
	pcm.resize(2*roundi(wav.mix_rate*0.49))
	var rng := RandomNumberGenerator.new()
	rng.seed = 231
	var low := 0.0
	for i in range(pcm.size()/2):
		var t := float(i)/wav.mix_rate
		var noise := rng.randf_range(-1,1)
		low = lerpf(low,noise,0.12)
		var value := 0.0
		match kind:
			"blast":
				var click := maxf(t-0.155,0)
				value = (sin(TAU*t*(122-260*t))+4*low)*exp(-16*t)+noise*exp(-42*t)
				if click>0:
					value += (0.55*noise+0.36*sin(2390*click))*exp(-55*click)
			"jet":
				value = (4*low+0.25*noise+0.18*sin(402*t+low))*sin(PI*t/0.49)*(0.8+0.18*sin(55*t))
			"charge":
				value = (sin(TAU*t*(890+980*t))+0.4*sin(9180*t))*exp(-13*t)*0.44
			"fracture":
				value = (noise-low)*exp(-20*t)
				for n in 5:
					var age := t-0.017*n
					if age>0:
						value += sin((8090+n*1864)*age)*0.25*exp(-17*age)
		pcm.encode_s16(i*2,roundi(clampf(value*minf(1,t*800)*11000,-32767,32767)))
	wav.data = pcm
	return wav

static var SOUNDS := {
	"burr_cast":weapon_sound("blast"),
	"fire_jet":weapon_sound("jet"),
	"ice_ready":weapon_sound("charge"),
	"ice_break":weapon_sound("fracture"),
	"door_open":structure_sound("door_open"),
	"door_close":structure_sound("door_close"),
	"timber_hit":structure_sound("timber_hit"),
	"masonry_hit":structure_sound("masonry_hit"),
	"witch_beam":beam_pulse(),
	"hound_roll":preload("res://assets/sounds/dash.wav"),
	"coal_bite":preload("res://assets/sounds/claw.wav"),
	"sun_cast":preload("res://assets/sounds/bud_charge.wav"),
	"shell_hit":preload("res://assets/sounds/burr_snap.wav"),
	"bell_ghost":spirit_bell(),
	"silk_reflect":spirit_bell(),
	"trumpet":preload("res://assets/sounds/trumpet.wav"),
	"wolf_rage":preload("res://assets/sounds/wolf_rage.wav"),
	"frost":preload("res://assets/sounds/frost.wav"),
	"blizzard":preload("res://assets/sounds/blizzard.wav"),
	"hurt":preload("res://assets/sounds/hurt.wav"),
	"victory":fanfare(),
	"wave_call": preload("res://assets/music/wave_call.wav"),
	"fire": preload("res://assets/sounds/fire.wav"),
	"eat": preload("res://assets/sounds/eat.wav"),
	"claw": preload("res://assets/sounds/claw.wav"),
	"ice_hit": preload("res://assets/sounds/ice_hit.wav"),
	"quill": preload("res://assets/sounds/quill.wav"),
	"whisper": preload("res://assets/sounds/whisper.wav"),
	"growl": preload("res://assets/sounds/growl.wav"),
	"bud_charge": preload("res://assets/sounds/bud_charge.wav"),
	"seed_pop": preload("res://assets/sounds/seed_pop.wav"),
	"thunder": preload("res://assets/sounds/thunder.wav"),
	"burr_snap": preload("res://assets/sounds/burr_snap.wav"),
	"entangle": preload("res://assets/sounds/entangle.wav"),
	"grass_spell": preload("res://assets/sounds/grass_spell.wav"),
	"thump": preload("res://assets/sounds/thump.wav"),
	"sling_cast": preload("res://assets/sounds/sling_cast.wav"),
	"seed_cast": preload("res://assets/sounds/seed_cast.wav"),
	"splinter_cast": preload("res://assets/sounds/splinter_cast.wav"),
	"ice_cast": preload("res://assets/sounds/ice_cast.wav"),
	"flame_cast": preload("res://assets/sounds/flame_cast.wav"),
	"dash": preload("res://assets/sounds/dash.wav"),
	"enemy_hit": preload("res://assets/sounds/enemy_hit.wav"),
	"spore": preload("res://assets/sounds/spore.wav"),
	"swing": preload("res://assets/sounds/swing.wav"),
	"grass": preload("res://assets/sounds/grass.wav"),
	"wade": preload("res://assets/sounds/wade0.wav"),
	"dirt": preload("res://assets/sounds/dirt.wav"),
	"boil": preload("res://assets/sounds/boil.wav"),
	"saw": preload("res://assets/sounds/saw.wav"),
	"wood": preload("res://assets/sounds/wood.wav"),
	"stone": preload("res://assets/sounds/stone.wav"),
	"pickup": preload("res://assets/sounds/pickup.wav"),
	"discover": preload("res://assets/sounds/discover.wav"),
	"wilt": preload("res://assets/sounds/wilt.wav"),
	"sprout": preload("res://assets/sounds/sprout.wav"),
	"puff": preload("res://assets/sounds/puff.wav"),
	"vine": preload("res://assets/sounds/vine.wav"),
	"berries": preload("res://assets/sounds/berries.wav")
}
static var GRASS_STEPS := [
	SOUNDS.grass,
	preload("res://assets/sounds/grass1.wav"),
	preload("res://assets/sounds/grass2.wav"),
	preload("res://assets/sounds/grass3.wav"),
	preload("res://assets/sounds/grass4.wav"),
	preload("res://assets/sounds/grass5.wav"),
]
static var WADE_STEPS := [
	SOUNDS.wade,
	preload("res://assets/sounds/wade1.wav"),
	preload("res://assets/sounds/wade2.wav"),
	preload("res://assets/sounds/wade3.wav")
]
var wade_index := [0,2]
var grass_index := 0
const COLORS := {
	"wood": ["8e4b29","e5a253","ffe4a0"],
	"stone": ["645b63","bcb7a9","fff3c9"],
	"vine": ["41662c","92c14e","cde475"],
	"berries": ["628338","cc3948","ff9080"]
}
@export_range(-40,0) var volume_db := -5.0
@export_range(0,8) var shake_pixels := 4.0
const SHAKE_TIME := 0.17
var voices: Dictionary = {}
var remote_voices := {}
var remote_step := 0
var healing := {}
const HEAL_TIME := 0.92
var particles: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var shake_left := 0.0
var shaking := ""
var offset := Vector2.ZERO
@onready var field := $"../Foraging"

var impacts := preload("res://scripts/impact_fx.gd").new()

func _ready() -> void:
	add_child(impacts)
	$"../Session".state.hurt.connect(player_sound.bind("hurt"))
	$"../Session".state.healed.connect(_heal.bind($"../Player"))
	$"../Session".state.darkness_hit.connect(func() -> void:
		_sound("growl",-4)
		_sound("claw",3))
	$"../Garden".healed.connect(_heal)
	$"../Player".dashed.connect(player_sound.bind("dash"))
	$"../Combat".attacked.connect(player_sound)
	$"../Garden".plant_effect.connect(_plant_effect)
	process_physics_priority = 2
	field.collected.connect(func(_id: String,_count: int,fresh: bool,_recipes: PackedStringArray) -> void:
		_sound("discover" if fresh else "pickup"))
	field.struck.connect(_on_struck)
	field.processed.connect(_on_processed)
	for kind in SOUNDS:
		var voice := AudioStreamPlayer.new()
		voice.bus = "Game"
		voice.stream = SOUNDS[kind]
		if kind in ["growl","claw"]:
			voice.process_mode = Node.PROCESS_MODE_ALWAYS
		voice.max_polyphony = 3 if kind=="frost" else 2
		voice.name = kind
		add_child(voice)
		voices[kind] = voice
		if kind in PLAYER_CUES:
			var other := voice.duplicate() as AudioStreamPlayer
			other.name = "Remote_"+kind
			add_child(other)
			remote_voices[kind] = other
	set_process(false)

func _exit_tree() -> void:
	for voice in voices.values()+remote_voices.values():
		voice.stop()

func fracture(point: Vector2) -> void:
	impacts.burst(point,Vector2.ZERO,0)
	world_sound("ice_break",point,false)

func silk_flash(point: Vector2) -> void:
	_plant_effect("silk_reflect",point+Vector2.UP*6,Color("73ffcf"))

func _plant_effect(cue: String, point: Vector2, tint: Color) -> void:
	var distance := point.distance_to(field.player.position)
	if distance>=620 or DisplayServer.get_name()=="headless":
		return
	var voice: AudioStreamPlayer = voices[cue]
	# Group simultaneous area hits into a single sound.
	if cue=="silk_reflect" or not voice.playing or voice.get_playback_position()>0.08:
		_sound(cue,linear_to_db(1.0-smoothstep(80.0,620.0,distance)))
	if cue in ["bud_charge","witch_beam","hound_roll","coal_bite","sun_cast"]:
		return
	var leaves := cue in ["grass_spell","entangle"]
	var count := 16 if leaves else 9
	for i in count:
		var direction := Vector2.RIGHT.rotated(TAU*i/count)
		var velocity := direction*rng.randf_range(35,90)+Vector2(0,-100 if leaves else -68)
		var color := tint.lightened(0.42) if i%2==0 else tint
		if leaves:
			color = Color("c9f663") if i%2==0 else Color("62b849")
		particles.append({"bubble":false,"time":0.0,"life":rng.randf_range(0.26,0.46),
			"start":point+Vector2(0,-8),"velocity":velocity,"color":color,"size":5 if leaves else 3})
	set_process(true)
	queue_redraw()

func distance_gain(point: Vector2) -> float:
	return 1.0-smoothstep(80.0,620.0,point.distance_to(field.player.position))

const WEAPON_CUES := ["burr_cast","ice_ready","ice_cast","ice_break","flame_cast"]
const PLAYER_CUES := ["dash","hurt","grass","dirt","wade","swing","spore","sling_cast","seed_cast","splinter_cast","burr_cast","ice_ready","ice_cast","flame_cast","eat","fire","boil","saw","thump"]
func player_sound(kind: String) -> void:
	_sound(kind)
	var net = field.network()
	if kind in PLAYER_CUES and net!=null and net.ready_to_play and not net.dedicated:
		if kind in WEAPON_CUES:
			net.weapon_cue(kind,field.player.position)
		elif net.host:
			net.send_world_sound(kind,field.player.position)
		else:
			net.relay_player_sound.rpc_id(1,net.revision,kind)

func world_sound(kind: String,point: Vector2,broadcast := true) -> void:
	var net = field.network()
	if broadcast and net!=null and net.host:
		net.send_world_sound(kind,point)
	var gain := distance_gain(point)
	if kind=="defeat":
		if gain>0:
			particles.append({"bubble":false,"ghost":true,"start":point,"life":1.18,"time":0.0})
			set_process(true)
		kind = "enemy_hit"
	if gain>0:
		_sound(kind,linear_to_db(gain),not broadcast and remote_voices.has(kind))

var last_impact_ms := -100

func _sound(kind: String, attenuation := 0.0, remote := false) -> void:
	if DisplayServer.get_name()=="headless":
		return
	if kind=="enemy_hit":
		# Group shotgun pellets and cleaves after distance filtering on each listener.
		var now := Time.get_ticks_msec()
		if now-last_impact_ms<75:
			return
		last_impact_ms = now
	var voice: AudioStreamPlayer = remote_voices[kind] if remote else voices[kind]
	if kind=="wade":
		var channel := int(remote)
		voice.stream = WADE_STEPS[wade_index[channel]]
		wade_index[channel] = (wade_index[channel]+1)%WADE_STEPS.size()
	elif remote and kind=="grass":
		voice.stream = GRASS_STEPS[remote_step]
		remote_step = (remote_step+1)%GRASS_STEPS.size()
	elif kind == "grass":
		voice.stream = GRASS_STEPS[grass_index]
		grass_index = (grass_index + 1) % GRASS_STEPS.size()
	voice.pitch_scale = 1.0 if kind=="wolf_rage" else rng.randf_range(0.95,1.05)
	voice.volume_db = volume_db + attenuation - (8.0 if kind in ["hurt","grass","dirt","wade"] else 0.0)
	if kind in ["dash","wave_call","claw","quill","ice_hit","fire","eat"]:
		voice.volume_db -= 5
	if kind in ["wilt","sprout","puff"]:
		voice.pitch_scale = 1.0
		voice.volume_db -= 6
		if kind=="wilt" and voice.playing:
			return
	if kind=="enemy_hit":
		voice.pitch_scale = rng.randf_range(0.84,1.13)
		voice.volume_db -= 5
	elif kind=="flame_cast":
		_sound("fire_jet",attenuation-4)
		voice.pitch_scale = rng.randf_range(0.97,1.0)
		voice.volume_db -= 7
	elif kind.ends_with("_cast"):
		voice.volume_db -= 4
	if kind in ALLY_PITCH:
		voice.pitch_scale *= ALLY_PITCH[kind]
		voice.volume_db -= 5
	if kind == "thump":
		voice.volume_db -= 10
	voice.play()

@export var stride_length := 48.0
var walked := 0.0

var last_exposure := 0.0

var storm_gain := 0.0

func cold_stack() -> void:
	_sound("frost",-4)

func update_blizzard(delta: float) -> void:
	var weather = $"../Combat".weather
	var active: bool = weather.snow and weather.storm_left>0
	var voice: AudioStreamPlayer = voices.blizzard
	if not active and storm_gain==0:
		return
	storm_gain = move_toward(storm_gain,1.0 if active else 0.0,delta/1.2)
	if storm_gain<=0:
		voice.stop()
		return
	voice.volume_db = volume_db-10+linear_to_db(storm_gain)
	if not voice.playing and DisplayServer.get_name()!="headless":
		voice.play()

func _physics_process(delta: float) -> void:
	update_blizzard(delta)
	var exposure: float = field.session.state.exposure
	if exposure>0 and (last_exposure<=0 or exposure<last_exposure):
		_sound("whisper",-6)
	elif exposure<=0 and last_exposure>0:
		voices.whisper.stop()
	last_exposure = exposure
	var speed: float = field.player.get_real_velocity().length()
	if speed < 1 or speed > (field.player.settings.walk_speed + field.player.speed_bonus)*field.player.party_speed_multiplier() + 1:
		walked = 0
		return
	walked += speed * delta
	if walked >= stride_length:
		walked -= stride_length
		player_sound(get_parent().surface_at(field.player.position))

func _on_processed(kind: String) -> void:
	player_sound(kind)
	if kind == "boil":
		for i in 15:
			particles.append({"bubble":true,"time":-i*0.048,"life":rng.randf_range(0.38,0.61),
				"start":Vector2(rng.randf_range(-13,13),0),"size":rng.randf_range(2,5)})
		set_process(true)

func _on_struck(key: String) -> void:
	var site: Dictionary = field.sites[key]
	var kind: String = site.id
	world_sound(kind,site.pos)
	shaking = key
	shake_left = SHAKE_TIME
	var center: Vector2 = site.pos + Vector2(0,-14)
	if kind == "wood":
		center += Vector2(0,-9)
	for i in 12:
		var speed := Vector2(rng.randf_range(-110,110),rng.randf_range(-165,-55))
		particles.append({"bubble":false,"time":0.0,"life":rng.randf_range(0.27,0.48),
			"start":center,"velocity":speed,"color":Color(COLORS[kind][i%3]),"size":rng.randi_range(2,5)})
	set_process(true)
	queue_redraw()

var petal_wait := 0.0
func petals(center: Vector2,kind: String) -> void:
	if petal_wait>0:
		return
	petal_wait = 0.7
	var tint := Color("ff7198") if kind=="balm" else Color("85e8fa")
	for i in 12:
		var heading := Vector2.RIGHT.rotated(TAU*i/12)
		particles.append({"bubble":false,"petal":true,"time":-0.02*i,"life":0.94,
			"start":center+heading*15-Vector2(0,10),"velocity":heading*24-Vector2(0,78),
			"color":tint.lightened(0.32 if i%2 else 0.0),"size":5})
	set_process(true)

func _heal(target: Node2D) -> void:
	# Limit continuous regeneration to a single rising cluster per recipient.
	if not healing.has(target):
		healing[target] = 0.0
		set_process(true)
		queue_redraw()

func draw_heals() -> void:
	for target in healing:
		if not is_instance_valid(target) or not target.is_inside_tree():
			continue
		var center: Vector2 = to_local(target.global_position)
		var age: float = healing[target]/HEAL_TIME
		for i in 3:
			var t := (age-i*0.13)/0.74
			if t<=0 or t>=1:
				continue
			var alpha := smoothstep(0,0.14,t)*(1-smoothstep(0.58,1,t))
			var dx := float([-15,13,0][i])+sin(t*5+i*2)*4
			var point := (center+Vector2(dx,-9-43*t-i*3)).round()
			var r := 5 if i==0 else 4
			for border in [1,0]:
				var hue := Color("24503e") if border else Color("8affae")
				hue.a = alpha
				draw_rect(Rect2(point-Vector2(r,1.5),Vector2(2*r,3)).grow(border),hue)
				draw_rect(Rect2(point-Vector2(1.5,r),Vector2(3,2*r)).grow(border),hue)
			draw_rect(Rect2(point-Vector2.ONE,Vector2(2,2)),Color("f6ffcf",alpha))
			draw_rect(Rect2(point+Vector2(5,-6),Vector2(2,2)),Color("c1ffad",alpha))

func _process(delta: float) -> void:
	petal_wait = maxf(0,petal_wait-delta)
	for target in healing.keys():
		healing[target] += delta
		if not is_instance_valid(target) or healing[target]>=HEAL_TIME:
			healing.erase(target)
	if shake_left > 0:
		shake_left = maxf(0,shake_left-delta)
		var weight := shake_left / SHAKE_TIME
		offset = (Vector2(sin(weight*TAU*2.5),cos(weight*TAU*2)*0.4) * shake_pixels * weight).round()
		var scene := get_parent()
		if scene.scenery.has(shaking):
			scene.scenery[shaking].position = scene.obstacles[shaking].position + offset
		if shake_left == 0:
			shaking = ""
		field.queue_redraw()
		get_parent().get_node("Terrain").queue_redraw()
	for i in range(particles.size()-1,-1,-1):
		particles[i].time += delta
		if particles[i].time >= particles[i].life:
			particles.remove_at(i)
	queue_redraw()
	if particles.is_empty() and healing.is_empty() and shake_left == 0:
		set_process(false)

func shift(key: String) -> Vector2:
	return offset if key == shaking else Vector2.ZERO

func bubbles(canvas: CanvasItem, base: Vector2) -> void:
	for particle in particles:
		if not particle.bubble or particle.time < 0:
			continue
		var age: float = particle.time / particle.life
		var p: Vector2 = base + particle.start + Vector2(4*sin(age*6+particle.size),-age*44)
		var radius: float = particle.size*(0.5+age)
		if age < 0.86:
			canvas.draw_circle(p.round(),radius,Color("4bd4a976"))
			canvas.draw_arc(p.round(),radius,0,TAU,10,Color("a7ffce"),1.5)
			canvas.draw_rect(Rect2(p.round()-Vector2(1,2),Vector2(2,2)),Color.WHITE)
		else:
			for side in 4:
				var dir := Vector2.RIGHT.rotated(side*PI/2)
				canvas.draw_rect(Rect2((p+dir*radius*1.4).round(),Vector2(2,2)),Color("94ffdc"))

func _draw() -> void:
	draw_heals()
	if field.lab_position.is_finite():
		bubbles(self,field.lab_position+Vector2(0,-36))
	for particle in particles:
		if particle.bubble or particle.time<0:
			continue
		var t: float = particle.time
		if particle.has("ghost"):
			var fade := 0.87*(1.0-smoothstep(0.42,1.18,t))
			draw_set_transform((particle.start+Vector2(sin(t*7)*5,-12-t*48)).round())
			var pale := Color("caf8e9",fade)
			draw_rect(Rect2(-6,-8,12,3),pale)
			draw_rect(Rect2(-8,-5,16,11),pale)
			for x in [-6,0,6]:
				draw_rect(Rect2(x-2,6,4,2+roundf(sin(t*9+x)*1.5)),pale)
			for x in [-4,2]:
				draw_rect(Rect2(x,-3,2,4),Color("385152",fade))
			continue
		var point: Vector2 = particle.start + particle.velocity*t + Vector2(0,(46 if particle.has("petal") else 370)*t*t)
		var color: Color = particle.color
		color.a = 1.0-smoothstep(0.6,1.0,t/particle.life)
		draw_set_transform(point.round(),t*particle.velocity.x*0.15)
		draw_rect(Rect2(0,0,particle.size,2),color)
		if particle.has("petal"):
			draw_rect(Rect2(1,-1,3,4),color)
			draw_rect(Rect2(1,-1,2,1),color.lightened(0.5))
