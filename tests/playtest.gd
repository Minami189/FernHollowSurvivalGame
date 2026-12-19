extends SceneTree

const Atlas = preload("res://scripts/atlas.gd")
const Pack = preload("res://scripts/pack.gd")
const Book = preload("res://scripts/crafting.gd")
var failed := false
var slashes := 0

func check(ok: bool,title: String) -> void:
	print("PASS " if ok else "FAIL ",title)
	failed = failed or not ok

func press(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://scenes/main.tscn").instantiate()
	world.play_intro = false
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await physics_frame
	await physics_frame
	var arena := world.get_node("Combat")
	var journal := world.get_node("Journal")
	var guide := world.get_node("Overlay/Guide")
	var session := world.get_node("Session")
	check(not world.testing_enabled() and not world.get_node("Debug").is_processing(),"tools default off")
	for key in [KEY_F6,KEY_N,KEY_T,KEY_F7]:
		press(key)
	guide.grant("axe")
	check(guide.page==0 and session.state.bag.slots[0].is_empty(),"no debug guide or grant")
	check(session.speed==1.0 and not session.state.night,"time shortcuts disabled")
	press(KEY_V)
	check(guide.page==1,"regular map available")
	press(KEY_V)
	var start: Vector2 = arena.player.position
	var chart = journal.exploration
	check(chart.known(start) and not chart.known(Atlas.LAIRS[0]),"map begins near camp")
	var original: Dictionary = journal.snapshot()
	chart.visit(Atlas.LAIRS[0])
	var visited: Dictionary = journal.snapshot()
	journal.restore(original)
	check(not chart.known(Atlas.LAIRS[0]),"map isolated across snapshots")
	journal.restore(visited)
	check(chart.known(start) and chart.known(Atlas.LAIRS[0]),"visited territory persists away from player")
	var old: Dictionary = original.duplicate(true)
	old.erase("map_cover")
	old.life.items[0] = Pack.make("sword")
	old.life.items[0].durability = 0
	old.field.chest[0] = Pack.make("thorn")
	old.field.chest[0].durability = 0
	check(journal.check.valid(old),"pre-map save accepted")
	journal.store.migrate_v3(old)
	check(journal.check.valid(old) and old.life.items[0].durability==135 and old.field.chest[0].durability==135,"old swords receive durability")
	journal.restore(original)
	var life = session.state
	life.darkness_hit.connect(func() -> void: slashes += 1)
	life.night = true
	life.fuel = 0
	life.sheltered = false
	life.advance(4.9,false,1000)
	check(slashes==0,"no darkness hit during warning")
	life.advance(0.11,false,1000)
	check(slashes==1 and life.health==50,"darkness sound triggered with damage")
	if DisplayServer.get_name()!="headless":
		var voices: Dictionary = world.get_node("Effects").voices
		check(voices.claw.playing and voices.growl.playing,"claw and growl playing together")
	journal.restore(original)
	for id in Atlas.BOSSES:
		var actor := arena.get_node(id)
		var boss = actor.boss
		var hp: float = actor.life.maximum
		actor.life.current = hp*0.6
		actor.alerted = true
		boss.recover(actor,12.0)
		actor.alerted = false
		boss.recover(actor,9.9)
		check(is_equal_approx(actor.life.current,hp*0.6),id+" no combat or early healing")
		boss.recover(actor,0.6)
		check(is_equal_approx(actor.life.current,hp*0.61),id+" partial second after delay")
		arena.strike(actor,1.0)
		check(boss.quiet_seconds==0.0,id+" hit restarts delay")
		actor.alerted = false
		boss.recover(actor,4.0)
		var saved: Dictionary = journal.snapshot()
		check(journal.check.valid(saved),id+" timer save valid")
		var record: Dictionary = saved.combat.actors[id].boss
		boss.quiet_seconds = 0.0
		boss.restore(record,actor)
		check(boss.quiet_seconds==4.0,id+" timer restored")
		record.erase("quiet_seconds")
		check(journal.check.valid(saved),id+" legacy save valid")
		boss.restore(record,actor)
		check(boss.quiet_seconds==0.0,id+" legacy timer defaults to zero")
		boss.recover(actor,100.0)
		check(actor.life.current==hp,id+" capped at max HP")
		check(actor.stats.damage==Atlas.FAUNA[id][5]*1.5,id+" defense damage")
		actor.life.current = hp*0.6
		arena._physics_process(1.0)
		check(is_equal_approx(actor.life.current,hp*0.62),id+" offscreen healing")
	quit(int(failed))
