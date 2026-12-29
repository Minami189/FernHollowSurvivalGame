extends SceneTree

const Traits = preload("res://scripts/night_traits.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var scene := preload("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	var net = scene.get_node("Coop")
	for i in 900:
		await physics_frame
		if net.ready_to_play and net.roster.size()==2:
			break
	assert(net.roster.size()==2)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F3
	key.pressed = true
	root.push_input(key,true)
	assert(scene.get_node("Debug").visible)
	if net.host:
		var foe = net.c._spawn("Storm",net.hero.position+Vector2.LEFT*160)
		foe.stunned = 15.0
		Traits.apply_mask(foe,Traits.bit(Traits.Kind.ELECTRIC)|Traits.bit(Traits.Kind.CURSED)|Traits.bit(Traits.Kind.SWIFT))
	var guest_pet: Node2D
	if not net.host:
		guest_pet = net.garden.add_pet("melon",net.hero.position)
		guest_pet.set_physics_process(false)
	var seen := false
	var impact := false
	for i in 170:
		await physics_frame
		if not net.host and i==42:
			net.garden.hurt_foe(net.c.get_node("Storm"),1,guest_pet.position,guest_pet)
		if net.host and i==70:
			var enemy = net.c.get_node("Storm")
			assert(enemy.attacker in net.remote_pets())
			net.garden.hit_ally(enemy.attacker,4)
			Traits.cast(net.c.get_node("Storm"),net.c)
		for fan in net.c.barrage.fans:
			if fan.kind=="lightning":
				assert(fan.strike is Vector2)
				seen = true
				impact = impact or fan.distance>=0.36
	var storm = net.c.get_node("Storm")
	assert(storm.has_trait(Traits.Kind.ELECTRIC) and storm.has_trait(Traits.Kind.CURSED) and storm.has_trait(Traits.Kind.SWIFT))
	assert(storm.life.maximum==144 and storm.get_node("View").scale.x==1.5)
	assert(seen and impact)
	if not net.host:
		assert(guest_pet.hp<guest_pet.maximum)
	print("PASS guest pet aggro and retaliation, shared lightning, enemy modifier and F3")
	if net.host:
		for i in 50:
			await physics_frame
	quit()