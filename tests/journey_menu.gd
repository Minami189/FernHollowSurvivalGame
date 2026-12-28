extends SceneTree

const Atlas = preload("res://scripts/atlas.gd")
const Pack = preload("res://scripts/pack.gd")
const Book = preload("res://scripts/crafting.gd")
var failed := false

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

func click(point: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = down
		root.push_input(event,true)

func capture(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var world := preload("res://scenes/main.tscn").instantiate()
	var j := world.get_node("Journal")
	var folder := "user://menu-test-%d"%Time.get_ticks_usec()
	j.store.folder = folder
	world.get_node("Foraging").layout_seed = 407
	root.add_child(world)
	await process_frame
	var p := world.get_node("Player")
	var wake := world.get_node("Awakening")
	var avatar := p.get_node("Avatar")
	var life = world.get_node("Session").state
	var hud := world.get_node("Overlay/HUD")
	var score := world.get_node("Score")
	var arena := world.get_node("Combat")
	var start: Vector2 = p.position
	check(paused and wake.active and score.current=="","slumber pauses movement and music")
	wake.elapsed = wake.DURATION-0.001
	press(KEY_SPACE)
	wake._process(0.01)
	await physics_frame
	await physics_frame
	check(not wake.active and not paused and avatar.wake<0 and p.position==start and p.dash_left==0,"skip at final frame stays awake without dash")
	life.bag.insert(Pack.make("stick",3))
	press(KEY_F5)
	await process_frame
	check(j.buttons.has("updates"),"pause menu offers updates")
	var updater = j.updates
	var asset := {"name":updater.ZIP,"size":500,"digest":"sha256:"+"a".repeat(64),"browser_download_url":updater.RELEASES+"/download/windows-10-2/"+updater.ZIP}
	var release := {"tag_name":"windows-10-2","assets":[asset]}
	updater.current = "9.10"
	check(updater.read_release(release) and updater.newer(),"numeric release check")
	updater.background = true
	updater.state = updater.CHECKING
	await process_frame
	check(not j.notice.visible and j.buttons.has("menu"),"background check leaves menus usable")
	updater.finish("Offline")
	check(updater.state==updater.CLOSED,"silent offline startup")
	updater.background = true
	updater.state = updater.AVAILABLE
	await process_frame
	await process_frame
	check(j.notice.visible and j.buttons.has("menu"),"update notification overlays pause menu")
	click(j.notice.position+j.LATER.get_center())
	check(not j.notice.visible and paused and updater.state==updater.CLOSED,"later dismisses without leaving menu")
	updater.background = true
	updater.state = updater.AVAILABLE
	j.choose("updates")
	check(updater.modal() and updater.state==updater.AVAILABLE and not updater.request_node,"manual check reuses pending update")
	j.choose("back")
	updater.current = "10.2"
	check(not updater.newer(),"ignore current release")
	updater.current = "10.3"
	check(not updater.newer(),"prevent downgrade")
	asset.digest = "invalid"
	check(not updater.read_release(release),"reject missing checksum")
	asset.digest = "sha256:"+"a".repeat(64)
	asset.browser_download_url = "https://example.org/archive.zip"
	check(not updater.read_release(release),"reject alternate asset host")
	updater.state = updater.DONE
	await process_frame
	check(j.buttons.has("releases") and not j.buttons.has("quit"),"updates panel replaces pause controls")
	press(KEY_ESCAPE)
	await process_frame
	check(paused and updater.state==updater.CLOSED,"close updates without unpausing")
	press(KEY_F9)
	await process_frame
	check(j.room_page and j.buttons.has("join"),"separate co-op slots open")
	press(KEY_J)
	await process_frame
	check(j.join_box!=null and j.join_box.visible and j.username_input.visible,"join dialog opens with username")
	check(j.Profiles.valid_name("Fern_42") and not j.Profiles.valid_name("bad name") and not j.Profiles.valid_name("") and not j.Profiles.valid_name("abcdefghijklmnopq"),"username rules")
	var ticket := "FH-0123456789ABCDEF@forest-test"
	j.address.text = ticket
	j.address.text_changed.emit(ticket)
	check(not j.pin.visible and j.InvitePeer.parse_invite(ticket)==PackedStringArray(["0123456789ABCDEF","forest-test"]),"one field for an online invite")
	check(j.InvitePeer.parse_invite(ticket+".invalid").is_empty(),"reject non-relay domains")
	check(j.InvitePeer.slug("https://forest-test.onrender.com/")=="forest-test","Render address")
	j.join_box.hide()
	await process_frame
	j.choose("relay")
	await process_frame
	check(j.join_box.visible and j.internet_toggle.visible and j.pin.secret and not j.username_input.visible,"host setup hides the key")
	j.join_box.hide()
	await process_frame
	press(KEY_ESCAPE)
	await process_frame
	check(not j.room_page and j.buttons.has("menu"),"back to solo pause menu")
	await process_frame
	if DisplayServer.get_name()!="headless":
		await capture("PauseJourney")
	press(KEY_M)
	await process_frame
	check(j.startup and paused and j.slot==0 and j.store.files(1).size()==2,"save and return to journey selection")
	if DisplayServer.get_name()!="headless":
		await capture("ClearJourney")
	j.choose("clear1")
	j.choose("back")
	check(j.store.files(1).size()==2 and j.confirm=="","cancel clearing")
	j.choose("2")
	check(wake.active and paused and life.bag.total("stick")==0 and avatar.wake==0,"new journey starts fresh")
	press(KEY_SPACE)
	await process_frame
	j.open_menu()
	j.choose("menu")
	j.choose("clear2")
	check(j.store.files(2).size()==2,"confirmation required")
	j.choose("clear2")
	check(j.store.files(2).size()==2,"double click cannot erase")
	j.choose("erase")
	check(j.store.files(2).is_empty() and j.store.files(1).size()==2,"only selected slot and backups cleared")
	j.choose("1")
	check(not paused and life.bag.total("stick")==3 and not wake.active,"return to saved game")
	score.set_process(false)
	score.battle_hold = 0
	check(score.select_track()=="idle","starting grassland theme")
	for i in 3:
		p.position = Atlas.home(i)
		var actor: CharacterBody2D = arena.get_node(Atlas.BOSSES[i])
		check(score.select_track()==score.BIOMES[i],"local theme "+score.BIOMES[i])
		actor.alerted = true
		check(score.select_track()==actor.species,"boss theme "+actor.species)
		actor.alerted = false
	p.position = start
	life.night = true
	check(score.select_track()=="night","night priority")
	var foe = arena._spawn("TestFoe",start+Vector2.RIGHT*90)
	foe.alerted = true
	check(score.select_track()=="combat","combat priority")
	arena.enemies.erase(foe)
	foe.queue_free()
	life.night = false
	score.wanted = "idle"
	score.transition(2)
	score.transition(2)
	score.wanted = "combat"
	score.transition(0.3)
	check(score.current=="idle" and score.gain>0 and score.gain<1,"fade out old music")
	score.transition(0.4)
	check(score.current=="combat" and score.gain==0,"silent handoff")
	score.transition(0.3)
	check(score.gain>0 and score.gain<1 and score.music.stream.loop_end>0,"fade in looping theme")
	for id in score.TRACKS:
		check(score.TRACKS[id].get_length()>20,id+" music length")
	var waves := world.get_node("Waves")
	waves.begin(1)
	waves.launch()
	if DisplayServer.get_name()!="headless":
		check(world.get_node("Effects").voices.wave_call.playing,"wave signal audible")
		hud.finds.clear()
		hud._collected("stick",3,false,PackedStringArray())
		await capture("SmallPickup")
		hud.finds.clear()
		hud._collected("sword",1,true,PackedStringArray())
		life.bag.slots[0] = Pack.make("sword")
		p.aim = Vector2.RIGHT
		arena.attack()
		await capture("SwordSweep")
	for index in range(1,4):
		j.store.clear_slot(index)
	DirAccess.remove_absolute(folder)
	world.queue_free()
	await process_frame
	quit(int(failed))
