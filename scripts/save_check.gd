extends RefCounted

const Pack = preload("res://scripts/pack.gd")
const Atlas = preload("res://scripts/atlas.gd")
const Guardian = preload("res://scripts/guardian.gd")
var initial: Dictionary
var capacity: int

static func like(value: Variant,model: Dictionary) -> bool:
	if not value is Dictionary or not value.has_all(model.keys()):
		return false
	for key in model:
		if typeof(value[key])!=typeof(model[key]) and not (typeof(value[key]) in [TYPE_INT,TYPE_FLOAT] and typeof(model[key]) in [TYPE_INT,TYPE_FLOAT]):
			return false
	return true

static func matches_row(row: Variant,types: Array) -> bool:
	if not row is Array or row.size()!=types.size():
		return false
	for i in types.size():
		if typeof(row[i])!=types[i]:
			return false
	return true

static func item(stack: Variant) -> bool:
	const I = preload("res://scripts/implants.gd")
	if not stack is Dictionary or not stack.get("xp",0) is int or not stack.get("mods",[]) is Array or not stack.get("serial",0) is int:
		return false
	if typeof(stack.get("implant_rest",0)) not in [TYPE_INT,TYPE_FLOAT]:
		return false
	if stack.has("implant") and (not I.PLANTS.has(stack.implant) or I.level(stack)<1):
		return false
	if stack.get("mods",[]).size()>maxi(0,I.level(stack)-1):
		return false
	for id in stack.get("mods",[]):
		if not id is String or (id!="" and not I.allows(stack.get("implant",""),id)):
			return false
	if stack.has("track_until") and (not stack.track_until is float or not is_finite(stack.track_until) or (stack.get("target_plant","") not in Atlas.FLORA and stack.get("target_plant","") not in Atlas.TRACKABLE)):
		return false
	if stack.has("stored_fuel") and (stack.get("id") not in ["post","fire_kit"] or not stack.stored_fuel is float or not is_finite(stack.stored_fuel) or stack.stored_fuel<0 or not stack.get("post_on",true) is bool):
		return false
	if stack.has("plant_life") and (not stack.plant_life is float or not is_finite(stack.plant_life) or stack.plant_life<0):
		return false
	if stack.has("pet_ready_at"):
		if not stack.pet_ready_at is float or not is_finite(stack.pet_ready_at) or stack.pet_ready_at<0 or not str(stack.get("id","")).begins_with("ally_"):
			return false
	if stack is Dictionary and stack.has("ally_hp"):
		if not like(stack,{"ally_hp":0.0,"ally_max":0.0,"ally_rest":0.0}) or not (stack.ally_hp>0 and stack.ally_hp<=stack.ally_max and stack.ally_rest>=0):
			return false
	return like(stack,Pack.make("stick")) and stack.id in Pack.CATALOG and stack.count>0 and stack.count<=Pack.CATALOG[stack.id].stack_limit and stack.ammo>=0 and stack.durability>=0

static func cast_valid(record: Variant,depth := 0) -> bool:
	if depth>2 or not record is Dictionary or not record.has_all(Guardian.STATE) or not record.has_all(["rng","extras"]):
		return false
	var model := Guardian.new().snapshot()
	model.erase("room")
	if record.has("room") and not like(record.room,Guardian.Events.new().state):
		return false
	if not like(record,model):
		return false
	if record.pending!="" and not Guardian.MOVES.has(record.pending):
		return false
	if record.move!="" and not Guardian.MOVES.has(record.move):
		return false
	if not record.extras is Array or not record.volleys is Array:
		return false
	for wave in record.volleys:
		if not wave is Dictionary or not wave.has_all(["kind","origin","distance","rays","hit"]) or not Guardian.SHOTS.has(wave.kind):
			return false
	for extra in record.extras:
		if not cast_valid(extra,depth+1):
			return false
	return true

func valid(data: Variant) -> bool:
	var required := initial.duplicate()
	required.erase("map_cover")
	required.erase("has_dashed")
	required.erase("trials")
	required.erase("fire_present")
	if data is Dictionary and not data.get("fire_present",true) is bool:
		return false
	if not data is Dictionary or not data.get("has_dashed",false) is bool:
		return false
	if not like(data,required) or data.area!="forest":
		return false
	if data.has("campfire") and (not data.campfire is Vector2 or not Atlas.BOUNDS.has_point(data.campfire)):
		return false
	if data.has("trials") and not preload("res://scripts/trials.gd").valid(data.trials):
		return false
	if data.has("map_cover") and (not data.map_cover is PackedByteArray or data.map_cover.size()!=preload("res://scripts/exploration.gd").COUNT):
		return false
	for key in ["life","hero","field","combat"]:
		var model_fields: Dictionary = initial[key].duplicate()
		model_fields.erase("read_items")
		model_fields.erase("wilting")
		model_fields.erase("gourmet")
		model_fields.erase("containers")
		if not like(data[key],model_fields):
			return false
	var life: Dictionary = data.life
	var field: Dictionary = data.field
	if field.has("gourmet"):
		if not like(field.gourmet,{"found":false,"known":{}}):
			return false
		var timer = field.gourmet.get("simmer",-1.0)
		if not field.gourmet.get("asked",false) is bool or not timer is float or not is_finite(timer) or timer< -1 or timer>Pack.Gourmet.TIME:
			return false
		for id in field.gourmet.known:
			if id not in Pack.Gourmet.DISHES or not field.gourmet.known[id] is int:
				return false
	var combat: Dictionary = data.combat
	if not preload("res://scripts/barrage.gd").valid(combat.get("fans",[])):
		return false
	if not life.health>0 or life.day<1 or not is_finite(life.elapsed) or life.elapsed<0 or not Atlas.playable(data.hero.position):
		return false
	if life.items.size()!=initial.life.items.size() or field.chest.size()!=initial.field.chest.size() or field.selected<0 or field.selected>=Pack.BAR:
		return false
	if not field.get("containers",{}) is Dictionary:
		return false
	for key in field.get("containers",{}):
		var slots = field.containers[key]
		if not key is String or key=="" or not slots is Array or slots.size()!=(Pack.BOX_SIZE if key.begins_with(Pack.BOX_PREFIX) else Pack.STORAGE):
			return false
		for entry in slots:
			if entry!={} and (not item(entry) or (key.begins_with(Pack.BOX_PREFIX) and not Pack.extract(entry.id))):
				return false
	for stack in life.items+field.chest:
		if stack!={} and not item(stack):
			return false
	if not field.get("wilting",[]) is Array:
		return false
	for row in field.get("wilting",[]):
		if not like(row,{"left":0.0,"kind":"","point":Vector2.ZERO,"drop":false}) or row.kind not in Atlas.FLORA:
			return false
	for key in field.drops:
		var drop: Variant = field.drops[key]
		if not key is String or not key.is_valid_int() or not drop is Dictionary or not drop.has_all(["pos","item","wait_life"]) or not item(drop.item) or int(key)>=field.next:
			return false
	if field.bridges.size()!=initial.field.bridges.size() or field.bosses.size()!=initial.field.bosses.size():
		return false
	var old_grass: bool = field.sites.size()==initial.field.sites.size()-6
	if not old_grass and field.sites.size()!=initial.field.sites.size():
		return false
	for key in initial.field.sites:
		if old_grass and key in ["vine3","vine4","vine5","vine6","vine7","vine8"]:
			continue
		var site: Variant = field.sites.get(key)
		if not like(site,initial.field.sites[key]) or site.id!=initial.field.sites[key].id:
			return false
	for row in field.garden:
		var types := [TYPE_STRING,TYPE_VECTOR2,TYPE_BOOL,TYPE_FLOAT,TYPE_FLOAT,TYPE_FLOAT,TYPE_FLOAT,TYPE_VECTOR2,TYPE_FLOAT,TYPE_DICTIONARY]
		if row is Array and row.size()>=11:
			types.append(TYPE_BOOL)
		if row is Array and row.size()>=12:
			types.append(TYPE_FLOAT)
			if not row[11] is float or not is_finite(row[11]) or row[11]<=0 or row[11]>preload("res://scripts/plant.gd").PRODUCTION_INTERVAL:
				return false
		if row is Array and row.size()==13 and row[0] in Atlas.FLORA and row[2]==false:
			if not row[12] is float or not is_finite(row[12]) or row[12]<=0:
				return false
			types.append(TYPE_FLOAT)
		if row is Array and row.size()==13 and row[0] in Atlas.CONTAINERS:
			types.append(TYPE_STRING)
		if row is Array and row.size() in [13,14] and row[0]=="post":
			types.append(TYPE_BOOL)
			if row.size()==14:
				if not row[13] is Vector2 or not Atlas.BOUNDS.has_point(row[13]) or row[13]==row[1]:
					return false
				types.append(TYPE_VECTOR2)
		if not matches_row(row,types) or not like(row[9],initial.field.garden[0][9]) or row[0] not in preload("res://scripts/plant.gd").HP or not Atlas.BOUNDS.has_point(row[1]):
			return false
	if not field.get("read_items",{}) is Dictionary:
		return false
	var party: Dictionary = field.party
	# Older saves did not have a shared Hart cooldown.
	var model: Dictionary = initial.field.party.duplicate()
	model.erase("hart_cooldown")
	model.erase("mount")
	if typeof(party.get("hart_cooldown",0.0)) not in [TYPE_FLOAT,TYPE_INT]:
		return false
	if not like(party,model) or party.pets.size()>capacity+preload("res://scripts/trials.gd").slots(data.get("trials",{}).get("levels",{})) or party.order<0 or party.order>2:
		return false
	var ids := {}
	for row in party.pets:
		if not matches_row(row,[TYPE_STRING,TYPE_VECTOR2,TYPE_VECTOR2,TYPE_FLOAT,TYPE_FLOAT,TYPE_STRING,TYPE_PACKED_VECTOR2_ARRAY,TYPE_FLOAT,TYPE_DICTIONARY]) or not like(row[8],{"focus":"","remaining":0.0,"pulse":0.0,"mark":Vector2.ZERO}) or row[0] not in Atlas.ROLES or ids.has(row[5]) or not row[3]>0:
			return false
		if not row[5].begins_with("Companion") or row[5].substr(9).to_int()>party.serial:
			return false
		ids[row[5]] = true
	var wild_model: Dictionary = initial.combat.wild.duplicate()
	wild_model.erase("regrowth")
	wild_model.erase("giant_day")
	wild_model.erase("giants_spawned")
	for key in ["giant_day","giants_spawned"]:
		if not combat.wild.get(key,0) is int or combat.wild.get(key,0)<0:
			return false
	wild_model.erase("rose_seeded") # Optional for journeys created before the guaranteed rose.
	var wave_model: Dictionary = initial.combat.waves.duplicate()
	for key in ["scout","quiet","peer"]:
		wave_model.erase(key)
	var scout = combat.waves.get("scout",{})
	if not scout is Dictionary or (scout.has("day") and not like(scout,{"day":1,"point":Vector2.ZERO,"done":true})) or not scout.get("hunt",Vector2.ZERO) is Vector2:
		return false
	if scout.has("lure") and (not like(scout,{"lure":Vector2.ZERO,"until":0.0}) or not Atlas.BOUNDS.has_point(scout.lure)):
		return false
	if not combat.waves.get("peer",0) is int or not combat.waves.get("quiet",0.0) is float:
		return false
	if not like(combat.waves,wave_model) or not like(combat.wild,wild_model):
		return false
	if not combat.wild.get("regrowth",[]) is Array:
		return false
	for seed in combat.wild.get("regrowth",[]):
		if not like(seed,{"kind":"","pos":Vector2.ZERO,"day":1}) or seed.kind not in Atlas.FLORA or not Atlas.BOUNDS.has_point(seed.pos):
			return false
	if not combat.waves.pending.is_empty() and combat.waves.sectors.is_empty():
		return false
	for sector in combat.waves.sectors:
		if not sector is int or sector<0 or sector>=8:
			return false
	for kind in combat.waves.pending:
		if kind not in Atlas.FAUNA:
			return false
	for den in combat.wild.dens:
		if not like(den,preload("res://scripts/den_cycle.gd").create(Vector2.ZERO,"",1)) or den.species not in Atlas.WILD+Atlas.REGIONAL or den.hp<0 or den.hp>200 or not Atlas.BOUNDS.has_point(den.pos) or not Atlas.BOUNDS.has_point(den.shore):
			return false
	for id in combat.wild.pit_days.values():
		if not id is int or id<0 or id>=combat.wild.dens.size() or combat.wild.dens[id].species!="axolotl":
			return false
	for key in combat.actors:
		if not key is String or key=="" or key.validate_node_name()!=key:
			return false
		var actor: Variant = combat.actors[key]
		if not actor is Dictionary or actor.get("species") not in Atlas.FAUNA or not actor.has_all(["route","repath","velocity","boss","origin","den","retreat","reach","warning","recovery","position","home","hp","alerted","windup","target","rest","idle","waypoint","returning","random"]):
			return false
		var actor_model: Dictionary = initial.combat.actors.values()[0].duplicate()
		actor_model.erase("trait_mask")
		if not preload("res://scripts/night_traits.gd").valid(actor.get("trait_mask",0)):
			return false
		if not actor.get("trait_id",0) in preload("res://scripts/night_traits.gd").Kind.values():
			return false
		actor_model.erase("hp_cap")
		actor_model.erase("pursuit_left")
		if not like(actor,actor_model) or not actor.get("launch_point",actor.position) is Vector2:
			return false
		if actor.has("special"):
			var info = actor.special
			if not like(info,{"face":Vector2.ZERO,"distract":0.0,"scan":0.0,"mark":Vector2.INF,"wait":0.0}):
				return false
			match actor.species:
				"gardener":
					if not like(info,{"left":0.0,"buds":[],"bloom":0.0}) or info.buds.size()>2:
						return false
					for bud in info.buds:
						if not bud is Vector2 or not info.get("vertical") is bool:
							return false
				"lantern_moth":
					if not like(info,{"left":0.0,"patch":Vector2.ZERO}):
						return false
				"piper":
					if not like(info,{"call":0.0,"escort":""}) or info.escort!=info.escort.validate_node_name():
						return false
		if actor.get("attack_facing",1.0) not in [-1.0,1.0]:
			return false
		if actor.origin=="resident_den" and (actor.den<0 or actor.den>=combat.wild.dens.size() or actor.slot<0 or actor.slot>=5):
			return false
		if actor.species in Atlas.BOSSES and not cast_valid(actor.boss):
			return false
	for shot in combat.shots:
		if not shot is Dictionary or not shot.has_all(["point","direction","left","id"]) or shot.id not in Pack.CATALOG:
			return false
		if shot.has("share") and (not shot.share is float or not (shot.share>=0.0 and shot.share<=1.0)):
			return false
	return true
