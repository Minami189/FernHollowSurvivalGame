extends SceneTree

const Vitality = preload("res://scripts/vitality.gd")
var failed := false

func check(ok: bool, title: String) -> void:
	print("PASS " if ok else "FAIL ",title)
	failed = failed or not ok

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://tests/fixture.gd").world(true)
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	# Constant obstacle for the line-of-sight and dash fixtures.
	world.get_node("Foraging").sites["cell_10_6"].pos = Vector2(1050,520)
	world.get_node("Foraging").site_changed.emit("cell_10_6")
	await physics_frame
	await physics_frame
	var c := world.get_node("Combat")
	var f := world.get_node("Foraging")
	var p := world.get_node("Player")
	var a: CharacterBody2D = c._spawn("TestA",Vector2(1100,460))
	var b: CharacterBody2D = c._spawn("TestB",Vector2(1132,498))
	var d: CharacterBody2D = c._spawn("TestD",Vector2(1166,538))
	var state = c.survival
	check(not state.life.hit(Vitality.Team.PLAYER,20) and state.health==100,"player friendly fire rejected")
	check(not a.life.hit(Vitality.Team.WILD,20) and a.life.current==48,"wild friendly fire rejected")
	check(not a.alerted,"camp starts outside detection")
	f.selected = 4
	var mouse := InputEventMouseMotion.new()
	mouse.position = Vector2(780,250)
	root.push_input(mouse,true)
	var click := InputEventMouseButton.new()
	click.position = mouse.position
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	root.push_input(click,true)
	Input.action_press("move_right")
	await physics_frame
	Input.action_release("move_right")
	check(p.position.x>800 and c.spores.size()==1,"mouse attack during movement")
	check(c.spores[0].direction.dot(Vector2(300,-20).normalized())>0.999,"accurate aim")
	check(f.bag.slots[4].ammo==29,"one charge per cast")
	c.attack()
	check(f.bag.slots[4].ammo==29,"cooldown enforced")
	for i in 69:
		await physics_frame
	check(a.life.current==32 and c.spores.is_empty(),"swept spore hit")
	check(a.alerted and b.alerted and b.position.x < 1200 and not d.alerted,"alert limited to one hop")
	check(a.position.x<1100,"pursuit after hit")
	c.set_physics_process(false)
	b.position = Vector2(1220,520)
	d.position = Vector2(1350,520)
	f.bag.slots[4].ammo = 0
	c.recovery = 0
	c.attack()
	check(c.spores.is_empty() and f.bag.slots[4].id=="caster","empty caster retained")
	f.bag.move(4,f.chest,0)
	f.chest.move(0,f.bag,4)
	check(f.bag.slots[4].ammo==0,"ammo survives transfer")
	a.pursuit_left = 0.0
	a.position = Vector2(1160,460)
	p.position = Vector2(710,460)
	a.advance(0.016,c)
	check(not a.alerted,"target loss")
	p.position = Vector2(1020,460)
	a.advance(0.016,c)
	check(a.alerted and a.velocity.x<0,"detect and pursue")
	a.position = Vector2(1055,460)
	a.advance(0.016,c)
	check(a.windup>0 and state.health==100,"warning before damage")
	f.selected = 5
	f.notice_left = 0
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/combat.png")
	p.position = Vector2(970,460)
	a.advance(1,c)
	check(state.health==100 and a.rest>0,"dodge locked impact")
	p.position = Vector2(1020,460)
	a.advance(0.1,c)
	check(a.windup==0 and state.health==100,"contact and recovery harmless")
	a.advance(1.2,c)
	a.advance(0.8,c)
	check(state.health==84,"single explicit hit")
	check(p.stun_time==0.2,"player hit stun")
	p.advance(0.2,Vector2.ZERO,Vector2.LEFT,false)
	p.position = Vector2(1020,460)
	p.aim = Vector2.LEFT
	c.attack()
	check(a.life.current==32,"melee ignores targets behind")
	p.aim = Vector2.RIGHT
	for i in 4:
		c.recovery = 0
		c.attack()
	check(c.enemies.size()==5 and f.drops.size()<=1,"one kill can yield one drop")
	check(f.bag.slots[5].id=="thorn","blade remains equipped")
	if not f.drops.is_empty():
		check(f.pickup(f.nearby(f.drops)) and f.bag.total("husk")==1,"collect dropped husk")
	check(not c.clear_path(Vector2(990,520),Vector2(1110,520)),"boulder blocks attacks")
	check(c.path(Vector2(990,520),Vector2(1110,520)).size()>6,"route around rock")
	f.selected = 4
	f.bag.slots[4].ammo = 1
	c.recovery = 0
	c.attack()
	check(f.bag.slots[4].ammo==0 and c.spores.size()==1,"last shot consumed")
	var saved: Dictionary = c.snapshot()
	c.spores.clear()
	c.restore(saved)
	c.restore(saved)
	check(c.snapshot()==saved and c.enemies.size()==5 and c.spores.size()==1,"combat restore without duplication")
	state.health = 5
	c.hurt_player(16)
	check(state.health==0 and state.cause=="Overcome by briars","lethal damage")
	world.queue_free()
	await create_timer(0.2).timeout
	quit(1 if failed else 0)
