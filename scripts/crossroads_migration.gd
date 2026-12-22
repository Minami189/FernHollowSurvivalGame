extends RefCounted

const Atlas = preload("res://scripts/atlas.gd")

static func return_party(party: Dictionary,spawn: Vector2) -> bool:
	if not party.get("pets") is Array:
		return false
	for pet in party.pets:
		if not pet is Array or pet.size()<9:
			return false
		pet[1] = spawn
		pet[2] = spawn
		pet[6] = PackedVector2Array()
		pet[7] = 0.0
	party.burrs = []
	return true

static func move_guest(state: Dictionary,spawn: Vector2,cover: PackedByteArray) -> bool:
	if state.is_empty():
		return true
	state.position = spawn
	state.cover = cover.compress()
	return state.get("field") is Dictionary and state.field.get("party") is Dictionary and return_party(state.field.party,spawn)

# Map coordinates and resource keys changed together. Rebuild geography from
# the same template used for a new journey, retaining player-owned objects.
static func convert(state: Variant,base: Dictionary) -> bool:
	if not state is Dictionary or not state.get("field") is Dictionary or not state.get("combat") is Dictionary or not state.get("hero") is Dictionary:
		return false
	var f: Dictionary = state.field
	var c: Dictionary = state.combat
	if not f.get("garden") is Array or not f.get("party") is Dictionary or not f.get("drops") is Dictionary or not c.get("wild") is Dictionary or not f.get("bosses") is Array or f.bosses.size()!=3:
		return false
	var spawn: Vector2 = base.hero.position
	state.campfire = base.campfire
	state.hero = base.hero.duplicate()
	state.map_cover = base.map_cover.duplicate()
	if not return_party(f.party,spawn):
		return false
	for account in state.get("guests",{}).values():
		if not move_guest(account.state,spawn,state.map_cover):
			return false
	for guest in state.get("guest_dawn",{}).values():
		if not move_guest(guest,spawn,state.map_cover):
			return false
	var wild: Dictionary = base.combat.wild.duplicate(true)
	wild.looted = c.wild.get("looted",wild.looted)
	wild.awakened = wild.looted.duplicate()
	c.wild = wild
	c.actors = base.combat.actors.duplicate(true)
	for i in 3:
		if f.bosses[i]:
			c.actors.erase(Atlas.BOSSES[i])
	c.shots = []
	c.erase("fans")
	f.sites = base.field.sites.duplicate(true)
	for drop in f.drops.values():
		if not drop is Dictionary:
			return false
		drop.pos = spawn
	if state.has("trials"):
		if not state.trials is Dictionary:
			return false
		state.trials.sites = base.trials.sites.duplicate()
		state.trials.active = false
		for drop in state.trials.get("drops",[]):
			drop.point = spawn
	var plants: Array = base.field.garden.duplicate(true)
	var occupied := [spawn,base.campfire,Vector2(880,440)]
	for site in f.sites.values():
		if site.pos.is_finite():
			occupied.append(site.pos)
	for plant in plants:
		occupied.append(plant[1])
	for row in f.garden:
		if not row is Array or row.size()<10 or not row[1] is Vector2:
			return false
		if row[2]:
			continue
		var best := INF
		var spot := Vector2.INF
		for x in range(80,1561,40):
			for y in range(80,881,40):
				var p := Vector2(x,y)
				var d := p.distance_squared_to(row[1])
				if d>=best or Atlas.travel_lane(p):
					continue
				if occupied.any(func(other: Vector2) -> bool: return p.distance_to(other)<55):
					continue
				best = d
				spot = p
		if not spot.is_finite():
			return false
		row[1] = spot
		occupied.append(spot)
		plants.append(row)
	f.garden = plants
	return true
