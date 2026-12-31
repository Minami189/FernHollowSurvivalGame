extends RefCounted

const VERSION := 17
var map_template := {}
var legacy_bank: Callable
const MAGIC := 0x46535231
const LIMIT := 16777216
var folder := "user://journeys"+preload("res://scripts/world_layout.gd").SLOT_SUFFIX
var validate: Callable
var error := ""
var writer: Thread
var pending_store: RefCounted

# Only immutable snapshots enter the worker. Slot reads, deletes, manual
# saves and shutdown all join a pending write before touching the files.
func autosave(slot: int,dawn: Dictionary,resume: Dictionary) -> bool:
	finish_write()
	pending_store = get_script().new()
	pending_store.folder = folder
	pending_store.map_template = map_template
	pending_store.validate = validate
	writer = Thread.new()
	if writer.start(pending_store.commit.bind(slot,dawn,resume))!=OK:
		writer = null
		pending_store = null
		return commit(slot,dawn,resume)
	return true

func finish_write() -> bool:
	if writer==null:
		return true
	var success: bool = writer.wait_to_finish()
	error = pending_store.error
	writer = null
	pending_store = null
	return success

func digest(bytes: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish()

func files(slot: int) -> Array[String]:
	finish_write()
	var names: Array[String] = []
	if DirAccess.dir_exists_absolute(folder):
		for file in DirAccess.get_files_at(folder):
			if file.begins_with("%d-"%slot) and file.ends_with(".sav") and file.length()==18 and file.substr(2,12).is_valid_int():
				names.append(file)
	names.sort()
	names.reverse()
	return names

func clear_slot(slot: int) -> bool:
	if slot<1 or slot>3:
		return false
	error = ""
	var names := files(slot)
	var temp := "%d.tmp"%slot
	if FileAccess.file_exists(folder.path_join(temp)):
		names.append(temp)
	# Clear backups before the newest checkpoint.
	names.reverse()
	for name in names:
		if DirAccess.remove_absolute(folder.path_join(name))!=OK:
			error = "Could not clear slot %d"%slot
			return false
	return files(slot).is_empty()

func read(path: String) -> Dictionary:
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null or file.get_length()<44 or file.get_length()>LIMIT or file.get_32()!=MAGIC:
		return {}
	var version := file.get_32()
	if version>VERSION:
		error = "Newer save version"
		return {}
	var checksum := file.get_buffer(32)
	var bytes := file.get_buffer(file.get_length()-40)
	if version<1 or digest(bytes)!=checksum:
		return {}
	var data: Variant = bytes_to_var(bytes)
	if not data is Dictionary or not data.has_all(["sequence","slot","dawn","resume"]):
		return {}
	if version==1:
		for state in [data.dawn,data.resume]:
			if not migrate_v1(state):
				return {}
	if version<3:
		for state in [data.dawn,data.resume]:
			if not migrate_v2(state):
				return {}
	if version<4:
		for state in [data.dawn,data.resume]:
			if not state is Dictionary or not state.get("life") is Dictionary or not state.get("field") is Dictionary:
				return {}
			if not state.life.get("items") is Array or not state.field.get("chest") is Array:
				return {}
			if not state.get("combat") is Dictionary or not state.combat.get("actors") is Dictionary:
				return {}
			for actor in state.combat.actors.values():
				if not actor is Dictionary:
					return {}
				actor.merge({"push":Vector2.ZERO,"hit_stop":0.0,"charge":Vector2.ZERO})
			state.field.merge({"planted_once":false,"summoned_once":false})
			if state.life.items.size()==15:
				for i in 5:
					state.life.items.append({})
			if state.field.chest.size()==8:
				for i in 22:
					state.field.chest.append({})
	if version<9 and not map_template.is_empty():
		for state in [data.dawn,data.resume]:
			if not preload("res://scripts/crossroads_migration.gd").convert(state,map_template):
				return {}
	if version<12:
		for state in [data.dawn,data.resume]:
			if not state is Dictionary or not state.get("field") is Dictionary:
				return {}
			var flags: Variant = state.field.get("bridges")
			if flags is Array and flags.size()==6:
				state.field.bridges = [flags[0],flags[2],flags[4]]
	if version>=9 and version<17 and not map_template.is_empty():
		for state in [data.dawn,data.resume]:
			if not state is Dictionary or not state.get("field") is Dictionary or not state.field.get("sites") is Dictionary:
				return {}
			var sites: Dictionary = map_template.field.sites.duplicate(true)
			for key in sites:
				var old: Variant = state.field.sites.get(key)
				if old is Dictionary and old.get("id")==sites[key].id:
					for attr in ["wait","hits"]:
						if old.has(attr):
							sites[key][attr] = old[attr]
					if not sites[key].get("outer",false):
						sites[key] = old
			state.field.sites = sites
			if not state.get("combat") is Dictionary or not state.combat.get("actors") is Dictionary:
				return {}
			for id in preload("res://scripts/atlas.gd").BOSSES:
				var old_boss: Variant = state.combat.actors.get(id)
				var base: Variant = map_template.combat.actors.get(id)
				if old_boss is Dictionary and base is Dictionary and old_boss.get("home")!=base.home:
					var moved: Dictionary = base.duplicate(true)
					for attr in ["hp","hp_cap","angry"]:
						if old_boss.has(attr):
							moved[attr] = old_boss[attr]
					state.combat.actors[id] = moved
			if version in [13,14,15]:
				upgrade_marsh(state)
			if version<13 and state.get("map_cover") is PackedByteArray:
				state.map_cover = preload("res://scripts/exploration.gd").expand(state.map_cover)
			if legacy_bank.is_valid() and state.get("hero") is Dictionary:
				legacy_bank.call(state.hero)
				if not state.get("guests",{}) is Dictionary or not state.get("guest_dawn",{}) is Dictionary:
					return {}
				for account in state.get("guests",{}).values():
					if account is Dictionary and account.get("state") is Dictionary:
						upgrade_guest(account.state,version<13)
				for guest in state.get("guest_dawn",{}).values():
					if guest is Dictionary:
						upgrade_guest(guest,version<13)
	if version<17:
		for state in [data.dawn,data.resume]:
			if not state is Dictionary:
				return {}
			expand_pack(state)
			for account in state.get("guests",{}).values():
				if account is Dictionary:
					expand_pack(account.get("state",{}))
			for guest in state.get("guest_dawn",{}).values():
				expand_pack(guest)
	if not validate.call(data.dawn) or not validate.call(data.resume):
		return {}
	if version<6:
		for state in [data.dawn,data.resume]:
			migrate_v5(state)
	if version<7:
		for state in [data.dawn,data.resume]:
			migrate_v6(state)
	if version<4:
		for state in [data.dawn,data.resume]:
			migrate_v3(state)
	if version<5:
		for state in [data.dawn,data.resume]:
			migrate_v4(state)
	if version<8:
		for state in [data.dawn,data.resume]:
			migrate_v7(state)
	if data.dawn.life.night or data.dawn.life.day!=data.resume.life.day:
		return {}
	return data

func expand_pack(state: Variant) -> void:
	if state is Dictionary and state.get("life") is Dictionary and state.life.get("items") is Array and state.life.items.size()==20:
		for i in 6:
			state.life.items.append({})

func migrate_v7(state: Dictionary) -> void:
	const Atlas = preload("res://scripts/atlas.gd")
	var stacks: Array = state.life.items+state.field.chest
	for drop in state.field.drops.values():
		stacks.append(drop.item)
	for enemy in Atlas.FAUNA.values():
		if enemy[2]=="":
			continue
		for stack in stacks:
			if stack.get("id")==enemy[2]:
				stack.id = enemy[1]
		if state.field.discovery.has(enemy[2]):
			state.field.discovery[enemy[1]] = true

func migrate_v6(state: Dictionary) -> void:
	const Pack = preload("res://scripts/pack.gd")
	var stacks: Array = state.life.items+state.field.chest
	for drop in state.field.drops.values():
		stacks.append(drop.item)
	for stack in stacks:
		var id: String = stack.get("id","")
		if id=="pike" and stack.durability==0:
			stack.durability = Pack.CATALOG[id].durability
		elif id in ["axe","pick"] or id in Pack.WEARING_BLADES:
			stack.durability = mini(Pack.CATALOG[id].durability,stack.durability*2)

func migrate_v5(state: Dictionary) -> void:
	const Pack = preload("res://scripts/pack.gd")
	var stacks: Array = state.life.items+state.field.chest
	for drop in state.field.drops.values():
		stacks.append(drop.item)
	for stack in stacks:
		var id: String = stack.get("id","")
		if id in ["axe","pick"] or id in Pack.WEARING_BLADES:
			stack.durability = mini(Pack.CATALOG[id].durability,roundi(stack.durability*1.5))

func migrate_v4(state: Dictionary) -> void:
	# Preserve the fraction of daylight or night already played.
	const TUNING = preload("res://data/survival.tres")
	const RULES = preload("res://data/encounters.tres")
	var life: Dictionary = state.life
	var old_night := minf(480.0,240.0+24.0*(life.day-1))
	var new_night: float = TUNING.night_seconds(life.day)
	if life.night:
		life.elapsed *= new_night/old_night
		var waves: Dictionary = state.combat.waves
		waves.next = RULES.warning_seconds+new_night*waves.launched/RULES.wave_count(life.day)
	else:
		life.elapsed *= (TUNING.cycle_seconds-new_night)/(1200.0-old_night)
	for site in state.field.sites.values():
		site.wait *= TUNING.cycle_seconds/1200.0

func migrate_v3(state: Dictionary) -> void:
	# Validated legacy stacks used zero for indestructible swords.
	const Pack = preload("res://scripts/pack.gd")
	var stacks: Array = state.life.items+state.field.chest
	for drop in state.field.drops.values():
		stacks.append(drop.item)
	for stack in stacks:
		if stack.get("id") in Pack.WEARING_BLADES and stack.durability==0:
			stack.durability = Pack.CATALOG[stack.id].durability
	var life: Dictionary = state.life
	var night_share := minf(0.4,0.2+0.02*(life.day-1))
	life.elapsed *= 2*(night_share if life.night else 1.0-night_share)
	var waves: Dictionary = state.combat.waves
	if life.night:
		var count := 2 if life.day<6 else 3
		waves.launched = mini(waves.launched,count)
		waves.next = 12.0+1200*night_share*waves.launched/count
	for actor in state.combat.actors.values():
		if actor.species=="chicken":
			actor.hp *= 2
		elif actor.species in ["mottle","skipper"]:
			actor.reach = preload("res://scripts/atlas.gd").FAUNA[actor.species][6]
	var chart := preload("res://scripts/exploration.gd").new()
	chart.visit(state.hero.position)
	state.map_cover = chart.cover

func migrate_v1(state: Variant) -> bool:
	if not state is Dictionary or not state.get("field") is Dictionary or not state.get("combat") is Dictionary:
		return false
	if not state.field.get("party") is Dictionary or not state.field.party.get("pets") is Array or not state.field.get("garden") is Array or not state.combat.get("actors") is Dictionary:
		return false
	state.field.party.bush = 0.0
	for pet in state.field.party.pets:
		if not pet is Array or pet.size()!=8:
			return false
		pet.append({"focus":"","remaining":0.0,"pulse":0.0,"mark":Vector2.ZERO})
	for plant in state.field.garden:
		if not plant is Array or plant.size()!=9:
			return false
		plant.append({"left":0.0,"pulse":0.0,"rest":0.0,"radius":0.0,"heading":0.0})
	for actor in state.combat.actors.values():
		if not actor is Dictionary:
			return false
		actor.stunned = 0.0
	return true

func migrate_v2(state: Variant) -> bool:
	if not state is Dictionary or not state.get("field") is Dictionary or not state.get("combat") is Dictionary or not state.get("life") is Dictionary:
		return false
	if not state.combat.get("wild") is Dictionary or not state.combat.get("actors") is Dictionary or not state.life.get("day") is int:
		return false
	var wild: Dictionary = state.combat.wild
	if not wild.get("dens") is Array:
		return false
	state.field.armor = 0.0
	if not state.life.get("items") is Array or not state.field.get("chest") is Array or not state.field.get("drops") is Dictionary:
		return false
	for stack in state.life.items+state.field.chest:
		if stack is Dictionary and stack.get("id") in ["axe","pick"] and stack.get("durability")==0:
			stack.clear()
	for key in state.field.drops.keys():
		var drop: Variant = state.field.drops[key]
		if drop is Dictionary and drop.get("item") is Dictionary and drop.item.get("id") in ["axe","pick"] and drop.item.get("durability")==0:
			state.field.drops.erase(key)
	wild.merge({"clock":0.0,"last_day":0,"last_night":false,"pit_days":{},"game_day":0})
	for den in wild.dens:
		if not den is Dictionary or not den.get("pos") is Vector2 or not den.get("species") is String:
			return false
		if not den.has("shore"):
			den.legacy = true
		den.merge(preload("res://scripts/den_cycle.gd").create(den.pos,den.species,state.life.day))
	for actor in state.combat.actors.values():
		if not actor is Dictionary or not actor.get("species") is String or typeof(actor.get("hp")) not in [TYPE_INT,TYPE_FLOAT]:
			return false
		if actor.species in preload("res://scripts/atlas.gd").BOSSES and not actor.has("giant"):
			actor.hp *= 2 if actor.species=="stag" else 3
		actor.merge({"chase":0.0,"calm":0.0,"going_home":false,"slot":-1,"giant":false,"attached":false,"angry":false,"drain":0.0})
	return true

func load_slot(slot: int) -> Dictionary:
	finish_write()
	error = ""
	var names := files(slot)
	for name in names:
		var record := read(folder.path_join(name))
		if not error.is_empty():
			return {}
		if not record.is_empty() and record.slot==slot and record.sequence==name.substr(2).to_int():
			return record
	if not names.is_empty():
		error = "Unreadable save"
	return {}

func commit(slot: int,dawn: Dictionary,resume: Dictionary) -> bool:
	var previous := load_slot(slot)
	if not error.is_empty():
		return false
	var names := files(slot)
	var sequence := 1 if names.is_empty() else names[0].substr(2).to_int()+1
	var bytes := var_to_bytes({"slot":slot,"sequence":sequence,"dawn":dawn,"resume":resume})
	error = "Save failed"
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		return false
	var temp := folder.path_join("%d.tmp"%slot)
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if file==null:
		return false
	file.store_32(MAGIC)
	file.store_32(VERSION)
	file.store_buffer(digest(bytes))
	file.store_buffer(bytes)
	file.flush()
	file.close()
	if read(temp).is_empty():
		return false
	if not previous.is_empty():
		var source := folder.path_join("%d-%012d.sav"%[slot,previous.sequence])
		var old := FileAccess.open(source,FileAccess.READ)
		if old:
			old.seek(4)
			var prior := old.get_32()
			var backup := source+(".before-north-marsh" if prior==15 else ".before-flood" if prior==14 else ".before-headwaters" if prior==13 else ".before-riverlands" if prior>=10 else ".before-arena-update" if prior==9 else ".before-crossroads")
			if prior<VERSION and not FileAccess.file_exists(backup):
				if DirAccess.copy_absolute(source,backup)!=OK:
					return false
	var path := folder.path_join("%d-%012d.sav"%[slot,sequence])
	if DirAccess.rename_absolute(temp,path)!=OK:
		return false
	for name in names:
		if name.substr(2).to_int()!=previous.get("sequence",-1):
			DirAccess.remove_absolute(folder.path_join(name))
	error = ""
	return true


func upgrade_marsh(state: Dictionary) -> void:
	# Removing two ponds shifted every volcanic pit's index.
	var wild: Variant = state.combat.get("wild")
	if wild is Dictionary and wild.get("pit_days") is Dictionary:
		var remapped := {}
		for key in wild.pit_days:
			if key is int and key>=5:
				remapped[key-2] = wild.pit_days[key]
		wild.pit_days = remapped
	if not state.field.get("garden") is Array or not wild is Dictionary:
		return
	var plants: Array = state.field.garden
	var occupied := PackedVector2Array()
	var remaining: int = map_template.field.garden.size()
	for row in plants:
		if not row is Array or row.size()<3 or not row[1] is Vector2:
			return
		occupied.append(row[1])
		if row[2]:
			remaining -= 1
	if wild.get("regrowth") is Array:
		for seed in wild.regrowth:
			if seed is Dictionary and seed.get("pos") is Vector2:
				occupied.append(seed.pos)
				remaining -= 1
	for row in map_template.field.garden:
		if remaining<=0:
			break
		if not row[2] or row[1].distance_to(state.get("campfire",Vector2(800,480)))<640:
			continue
		var clear := true
		for pos in occupied:
			if pos.distance_squared_to(row[1])<10000:
				clear = false
				break
		if clear:
			plants.append(row.duplicate(true))
			occupied.append(row[1])
			remaining -= 1

func upgrade_guest(guest: Dictionary,legacy_fog: bool) -> void:
	legacy_bank.call(guest)
	if legacy_fog and guest.get("cover") is PackedByteArray:
		var old: PackedByteArray = guest.cover.decompress(520*250)
		if old.size()==520*250:
			guest.cover = preload("res://scripts/exploration.gd").expand(old).compress()
