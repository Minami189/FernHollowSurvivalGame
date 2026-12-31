extends RefCounted

const Pack = preload("res://scripts/pack.gd")
const XP := Pack.XP
const TINT := ["ad9986","94dd83","87ceff","ce99ff","ffca56"]
const PLANTS := {
	"glow":"Light Plant   •   Light while held",
	"shell":"Pumpkin   •   20% shockwave on hit",
	"pulp":"Melon   •   20% double shot, ranged only",
	"nectar":"Rosebalm   •   Steal 7% HP (3% ranged)",
	"silk":"Loomfern   •   20% chance to block and reflect a hit",
	"chime":"Stormbell   •   10% lightning on hit",
	"ray":"Sunspire   •   15% mark, +50% damage for 2s, then heal",
	"sap":"Honeyhazel   •   G turns foes to grass / 25s",
	"barb":"Burr Crown   •   G rolls for 7s / 50s",
	"dew":"Glass Reed   •   G heals 50% HP / 50s",
	"ember":"Coalroot   •   G fire wave / 25s"
}
const MODS := {"husk":["Chance",3],"spines":["Potency",7],"leech_sac":["Chance",5],"frost_eye":["Potency",15],"fire_gill":["Cooldown",12],"wing":["Cooldown",7],"carapace":["Potency",10]}
const ACTIVE := {"sap":25,"barb":50,"dew":50,"ember":25}
var roll_left := 0.0
var roll_damage := 0.0
var contact := {}
var arcs := []
var suns: Array[Dictionary] = []

static func odds(w: Dictionary,base: float) -> float:
	return clampf(base+(scale(w,"Chance")-1.0),0,1)

func mark(target: Node2D,point: Vector2,power: float) -> void:
	suns.append({"target":target,"point":point,"left":2.0,"power":power})

static func level(w: Dictionary) -> int:
	return Pack.level(w)

static func allows(main: String,id: String) -> bool:
	if not MODS.has(id) or not PLANTS.has(main):
		return false
	match MODS[id][0]:
		"Chance": return main in ["shell","pulp","silk","chime","ray"]
		"Cooldown": return ACTIVE.has(main)
		_: return main not in ["glow","pulp"]

static func scale(w: Dictionary,kind: String) -> float:
	var result := 1.0
	for id in w.get("mods",[]):
		if id!="" and MODS[id][0]==kind:
			result += MODS[id][1]*(-0.01 if kind=="Cooldown" else 0.01)
	return result

static func install(w: Dictionary,id: String,bag: RefCounted,socket := -1) -> String:
	var main: String = w.get("implant","")
	var mods: Array = w.get("mods",[]).duplicate()
	if socket<0:
		socket = 0 if main=="" else (mods.find("")+1 if mods.has("") else mods.size()+1)
	if socket>=level(w):
		return "Reach level %d first"%(socket+1) if socket<4 else "Choose a socket to replace"
	var refund := []
	if socket==0:
		if not PLANTS.has(id) or (id=="pulp" and Pack.CATALOG[w.id].ammo_capacity==0):
			return "Incompatible weapon"
		if id==main:
			return "Already installed"
		if main!="":
			refund.append(main)
		main = id
		for i in mods.size():
			if mods[i]!="" and not allows(main,mods[i]):
				refund.append(mods[i])
				mods[i] = ""
		while not mods.is_empty() and mods.back()=="":
			mods.pop_back()
	elif not allows(main,id):
		return "This modifier cannot improve that implant"
	elif socket>mods.size():
		while mods.size()<socket-1:
			mods.append("")
		mods.append(id)
	else:
		if mods[socket-1]==id:
			return "Already installed"
		if mods[socket-1]!="":
			refund.append(mods[socket-1])
		mods[socket-1] = id
	var preview := Pack.new(0)
	preview.slots = bag.snapshot()
	if not preview.spend(id,1):
		return "Missing "+Pack.CATALOG[id].title
	for old in refund:
		if not preview.insert(Pack.make(old)):
			return "Make space for returned materials"
	bag.spend(id,1)
	for old in refund:
		bag.insert(Pack.make(old))
	w.implant = main
	w.mods = mods
	w.erase("socket_tip")
	return "Installed "+Pack.CATALOG[id].title

static func held(c: Node) -> Dictionary:
	return c.field.bag.slots[c.field.selected]

func lit(c: Node,p: Vector2) -> bool:
	for sun in suns:
		if sun.left>0 and p.distance_to(sun.point)<c.garden.LIGHT:
			return true
	return held(c).get("implant")=="glow" and p.distance_to(c.player.position)<c.garden.LIGHT

func burst(c: Node,p: Vector2,radius: float,damage: float) -> void:
	for foe in c.enemies.duplicate():
		if foe.position.distance_to(p)<=radius and c.clear_path(p,foe.position):
			c.strike(foe,damage)

func hit(c: Node,w: Dictionary,point: Vector2,damage: float,target: Node2D = null) -> void:
	if damage<=0 or w.is_empty():
		return
	var old := level(w)
	Pack.set_xp(w,w.get("xp",0)+1)
	if level(w)>old:
		w.socket_tip = true
		c.field.tell(Pack.CATALOG[w.id].title+"   •   Level "+str(level(w))+"   •   Right-click to implant")
		c.attacked.emit("discover")
	var power := scale(w,"Potency")
	var chance := randf()
	match w.get("implant",""):
		"nectar":
			c.survival.heal(roundf(damage*power*(0.03 if Pack.CATALOG[w.id].ammo_capacity>0 else 0.07)))
		"shell":
			if chance<odds(w,0.2):
				c.garden.plant_effect.emit("thump",point,Color("ffa34e"))
				burst(c,point,94,12*power)
		"chime":
			if chance<odds(w,0.1):
				arcs.append([point,0.24])
				c.garden.plant_effect.emit("thunder",point,Color("a2edff"))
				burst(c,point,42,25*power)
		"ray":
			if chance<odds(w,0.15):
				mark(target,point,power)

func transform_enemies(c: Node,p: Vector2,power: float) -> void:
	for foe in c.enemies:
		if not foe.boss and p.distance_to(foe.position)<185 and c.clear_path(p,foe.position):
			foe.grass_time = 4*power
			foe.windup = 0
			c.garden.companion_effect("grass_spell",foe.position,Color("95eb73"))

func activate(c: Node) -> void:
	var w := held(c)
	var id: String = w.get("implant","")
	if not ACTIVE.has(id):
		return
	if w.get("implant_rest",0)>0:
		c.field.tell("Ready in %d s"%ceili(w.implant_rest))
		return
	var p: Vector2 = c.player.position
	var power := scale(w,"Potency")
	match id:
		"dew":
			if c.survival.health>=c.survival.life.maximum:
				return
			c.survival.heal(c.survival.life.maximum*0.5*power)
		"sap":
			if c.field.guest():
				c.coop.request_hex()
			else:
				transform_enemies(c,p,power)
		"barb":
			roll_left = 7
			roll_damage = 9*power
			contact.clear()
		"ember":
			for i in 9:
				c.garden.plant_effect.emit("fire",p+c.player.aim.rotated((i-4)*0.23)*102,Color("ff7432"))
			for foe in c.enemies.duplicate():
				if p.distance_to(foe.position)<190 and c.player.aim.dot(p.direction_to(foe.position))>0.45 and c.clear_path(p,foe.position):
					c.strike(foe,40*power)
	w.implant_rest = ACTIVE[id]*scale(w,"Cooldown")

func tick(c: Node,delta: float) -> void:
	for w in c.field.bag.slots:
		if w.has("implant_rest"):
			w.implant_rest = maxf(0,w.implant_rest-delta)
	for arc in arcs.duplicate():
		arc[1] -= delta
		if arc[1]<=0:
			arcs.erase(arc)
	for sun in suns.duplicate():
		if sun.left>0:
			if is_instance_valid(sun.target) and not sun.target.is_queued_for_deletion() and (sun.target in c.enemies or sun.target in c.garden.plants):
				sun.point = sun.target.position
			else:
				sun.left = 0.0
			sun.left -= delta
			if sun.left<=0:
				c.garden.heal_circle(sun.point,148,18*sun.power)
				c.garden.plant_effect.emit("thump",sun.point,Color("fff597"))
				sun.left = -0.001
		else:
			sun.left -= delta
			if sun.left<=-0.42:
				suns.erase(sun)
	roll_left = maxf(0,roll_left-delta)
	if roll_left>0:
		for foe in c.enemies.duplicate():
			if c.player.position.distance_to(foe.position)>46:
				contact.erase(foe)
			elif not contact.has(foe):
				contact[foe] = true
				c.strike(foe,roll_damage)

func paint(c: Node2D) -> void:
	for arc in arcs:
		var p: Vector2 = arc[0]
		var bolt := PackedVector2Array([p,p+Vector2(14,-42),p+Vector2(-6,-38),p+Vector2(10,-93)])
		c.draw_polyline(bolt,Color("78caff"),6)
		c.draw_polyline(bolt,Color.WHITE,2)
	for sun in suns:
		if sun.left>0:
			var target: Vector2 = sun.point+Vector2(0,-35)
			c.draw_circle(target,14,Color("ffc52755"))
			c.draw_circle(target,7,Color("ffff9d"))
			c.draw_arc(target,11,-PI/2,-PI/2+TAU*sun.left/2,18,Color.WHITE,2)
			c.draw_arc(sun.point,110,0,TAU,48,Color("ffdb7577"),2)
		else:
			c.draw_arc(sun.point,-110*sun.left/0.42,0,TAU,48,Color("fff597"),3)
	paint_roll(c,c.player.position,roll_left)

static func paint_roll(c: Node2D,p: Vector2,left: float) -> void:
	if left>0:
		c.draw_circle(p,29,Color("955134aa"))
		for i in 15:
			var d := Vector2.RIGHT.rotated(left*6+i*TAU/15)
			c.draw_line(p+d*22,p+d*33,Color("ffd28c"),4)
