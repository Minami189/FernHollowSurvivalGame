extends RefCounted

const FILE := "user://multiplayer_names.cfg"
const Explore = preload("res://scripts/exploration.gd")
const Check = preload("res://scripts/save_check.gd")
const LIFE := ["items","health","hunger","exposure","cause"]
const FIELD := ["party","armor","selected","discovery","learned","planted_once","summoned_once","chest"]
const TRIALS := ["levels","offers","reviewed"]
var world_id := Crypto.new().generate_random_bytes(16).hex_encode()
var accounts := {}
var dawn := {}

static func valid_name(value: String) -> bool:
	return value.length()>=1 and value.length()<=16 and ("_"+value).is_valid_ascii_identifier()

static func last_name() -> String:
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	return cfg.get_value("player","name","")

static func remember(value: String) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) in [OK,ERR_FILE_NOT_FOUND]:
		cfg.set_value("player","name",value)
		cfg.save(FILE)

# A fresh invite or IP does not change the identity of a world.
static func ticket(server: String,username: String) -> String:
	if server.length()!=32 or not server.is_valid_hex_number(false) or not valid_name(username):
		return ""
	var cfg := ConfigFile.new()
	if cfg.load(FILE) not in [OK,ERR_FILE_NOT_FOUND]:
		return ""
	var key := username.to_lower()
	if not cfg.has_section_key(server,key):
		cfg.set_value(server,key,Crypto.new().generate_random_bytes(32).hex_encode())
		if cfg.save(FILE)!=OK:
			return ""
	return cfg.get_value(server,key)

func load_from(data: Dictionary) -> void:
	world_id = data.get("world_id",world_id)
	accounts = data.get("guests",{})
	dawn = data.get("guest_dawn",{})

func store_in(data: Dictionary) -> void:
	data.world_id = world_id
	data.guests = accounts
	data.guest_dawn = dawn

func morning() -> void:
	dawn.clear()
	for key in accounts:
		dawn[key] = accounts[key].state.duplicate(true)

func rollback() -> void:
	for key in accounts:
		var restored: Dictionary = dawn.get(key,{}).duplicate(true)
		if not restored.is_empty() and restored.life.health<=0:
			restored.life.health = 1.0
			restored.life.cause = ""
		accounts[key].state = restored

static func capture(net: Node) -> Dictionary:
	var f = net.f
	var trials = net.c.trials
	var life: Dictionary = net.c.survival.snapshot()
	for key in life.keys():
		if key not in LIFE:
			life.erase(key)
	return {"life":life,"position":net.hero.position,"dashed":net.hero.has_dashed,
		"cover":net.journal.exploration.cover.compress(),
		"field":{"party":net.garden.party_snapshot(),"armor":f.armor,"selected":f.selected,
			"read_items":f.read_items,"discovery":f.crafting.discovered,"learned":f.learned,"planted_once":f.planted_once,
			"summoned_once":f.summoned_once,"chest":f.legacy_chest.snapshot(),"containers":f.storage_snapshot()},
		"trials":{"levels":trials.levels,"offers":trials.offers,"reviewed":trials.reviewed}}

# Only copy character fields. A guest must never replace the host's day,
# world drops, enemies, buildings, or other players' profiles.
static func apply(data: Dictionary,state: Dictionary) -> void:
	for key in LIFE:
		data.life[key] = state.life[key]
	data.field.read_items = state.field.get("read_items",{})
	data.field.containers = state.field.get("containers",{})
	for key in FIELD:
		data.field[key] = state.field[key]
	for key in TRIALS:
		data.trials[key] = state.trials[key]
	data.hero.position = state.position
	data.has_dashed = state.dashed
	data.map_cover = state.cover.decompress(Explore.COUNT)

static func acceptable(state: Dictionary,check: RefCounted) -> bool:
	if not Check.like(state,{"position":Vector2.ZERO,"dashed":false,"cover":PackedByteArray(),"life":{},"field":{},"trials":{}}):
		return false
	if not state.life.has_all(LIFE) or not state.field.has_all(FIELD) or not state.trials.has_all(TRIALS):
		return false
	if not state.life.health is float or not is_finite(state.life.health) or state.life.health<0 or not state.field.selected is int:
		return false
	var sample: Dictionary = check.initial.duplicate()
	for key in ["hero","life","field","trials"]:
		sample[key] = sample[key].duplicate()
	apply(sample,state)
	sample.life.health = maxf(1,sample.life.health)
	return check.valid(sample)
