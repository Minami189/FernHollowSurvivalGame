extends Node2D

# Each mark is the center of a 100 x 80 cell. T = tree, O = boulder.
const LAYOUT := [
	"TT.TT.TTT.TT.TTT",
	".T...O....T...T.",
	"T..O...TT...O..T",
	".TT..T....O..T..",
	"T...O.T..T..O..T",
	"..T.........TT..",
	"T...T.....O....T",
	".O....T..T...O..",
	"T..T...O...T..TT",
	".T...T...O..T...",
	"T..O...T...O..T.",
	"TTT.TT...TT.TTTT"
]
const Atlas = preload("res://scripts/atlas.gd")
const SIZE := Atlas.BOUNDS.size

var highlands := preload("res://scripts/highlands.gd").new()
@export var play_intro := true
var enable_tools := OS.get_cmdline_user_args().has("--dev-tools")

func testing_enabled() -> bool:
	return OS.has_feature("editor") and OS.is_debug_build() and enable_tools

var obstacles: Dictionary = {}
var grass_roots := StaticBody2D.new()
var scenery: Dictionary = {}
var tree_wind := ShaderMaterial.new()
var wet_tree := ShaderMaterial.new()
var wet_rock := ShaderMaterial.new()
var still_art := ShaderMaterial.new()
var wind_seconds := 0.0

func surface_at(point: Vector2) -> String:
	if Atlas.wading(point):
		return "wade"
	return "dirt" if Atlas.trail_distance(point)<32 else "grass"

const TREE_FOOT := Vector2(88,142)

func anchor_scenery(sprite: Sprite2D,tree: bool) -> void:
	sprite.scale = Vector2.ONE*2
	sprite.offset = -TREE_FOOT/sprite.scale if tree else Vector2(-18,-22)

const FIRS_BASE = [
	preload("res://assets/fir0.png"),
	preload("res://assets/fir1.png"),
	preload("res://assets/fir2.png"),
	preload("res://assets/fir3.png"),
	preload("res://assets/fir4.png"),
	preload("res://assets/fir5.png"),
]
const CINDERS_BASE = [
	preload("res://assets/cinder0.png"),
	preload("res://assets/cinder1.png"),
	preload("res://assets/cinder2.png"),
	preload("res://assets/cinder3.png"),
	preload("res://assets/cinder4.png"),
	preload("res://assets/cinder5.png"),
]

var online := false
var touch_enabled := OS.has_feature("android") or (OS.has_feature("editor") and OS.get_cmdline_user_args().has("--touch-preview"))
var editing := false
const Layout = preload("res://scripts/world_layout.gd")

func _enter_tree() -> void:
	preload("res://scripts/preferences.gd").load_settings()
	var args := OS.get_cmdline_user_args()
	online = args.has("--dedicated") or args.has("--host") or args.has("--join")
	if online:
		play_intro = false
		enable_tools = false
		$Foraging.layout_seed = 24317

func _ready() -> void:
	tree_wind.shader = preload("res://scripts/tree_wind.gdshader")
	still_art.shader = tree_wind.shader
	still_art.set_shader_parameter("rock",true)
	for mat in [wet_tree,wet_rock]:
		mat.shader = tree_wind.shader
		mat.set_shader_parameter("submerged",true)
	wet_rock.set_shader_parameter("rock",true)
	var ruin := preload("res://scripts/ruined_lab.gd").new()
	ruin.name = "RuinedLab"
	ruin.position = $Foraging.ruin_position
	add_child(ruin)
	var cooks := preload("res://scripts/cooks.gd").new()
	cooks.name = "Cooks"
	cooks.position = $Foraging.Gourmet.BOOK
	add_child(cooks)
	$Foraging.site_changed.connect(_sync_obstacle)
	var solids := StaticBody2D.new()
	var foundation := RectangleShape2D.new()
	foundation.size = Vector2(110,38)
	_add_shape(solids,foundation,ruin.position-Vector2(0,20))
	var counter := RectangleShape2D.new()
	counter.size = Vector2(112,28)
	_add_shape(solids,counter,cooks.position-Vector2(0,10))
	var bounds := Atlas.BOUNDS
	add_child(solids)
	highlands.build(self,solids)
	var side := Vector2(40,bounds.size.y)
	var cap := Vector2(bounds.size.x,40)
	for edge in [Rect2(bounds.position-Vector2(40,0),side),Rect2(bounds.end-Vector2(0,side.y),side),
			Rect2(bounds.position-Vector2(0,40),cap),Rect2(bounds.end-Vector2(cap.x,0),cap)]:
		var wall := RectangleShape2D.new()
		wall.size = edge.size
		_add_shape(solids, wall, edge.get_center())
	for y in LAYOUT.size():
		for x in LAYOUT[y].length():
			var mark: String = LAYOUT[y][x]
			if mark == ".":
				continue
			var point := Vector2(x * 100 + 50, y * 80 + 40)
			if mark=="T" and absf(point.y-480)<64:
				point.y = 415 if point.y<480 else 670
			if (mark=="T" and (Atlas.travel_lane(point) or $Waters.touches_water(point,24))) or replaced(point):
				continue
			var shape := CircleShape2D.new()
			shape.radius = 20 if mark == "T" else 25
			var key := "cell_%d_%d" % [x,y]
			obstacles[key] = _add_shape(solids, shape, point)
			# Each sprite sorts at its ground contact, independent of its texture height.
			var sprite := Sprite2D.new()
			var variant: int = x * 7 + y * 11 + x * y * 2 + 1
			sprite.texture = TREES[(variant + int(x / 3.0)) % 6] if mark == "T" else STONES[variant % 3]
			sprite.centered = false
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			sprite.material = still_art
			anchor_scenery(sprite,mark=="T")
			sprite.position = point
			if mark=="T":
				sprite.material = tree_wind
			scenery[key] = sprite
			add_child(sprite)
			$Foraging.sites[key] = {"id":"wood" if mark=="T" else "stone",
				"pos":point,"hits":0,"wait":0.0,"radius":shape.radius,"fixed":mark=="T"}
	install_objects(solids)
	$Foraging.scatter_resources()
	expand(solids)
	# A sword sweep can ignore grass roots while still stopping at other solids.
	add_child(grass_roots)
	for key in $Foraging.sites:
		var site: Dictionary = $Foraging.sites[key]
		if site.id=="stone" and scenery.has(key):
			scenery[key].set_meta("variant",STONES.find(scenery[key].texture))
			_sync_obstacle(key)
		if site.id not in $Foraging.PLANTS:
			continue
		var root := CircleShape2D.new()
		root.radius = $Foraging.site_radius(site)
		obstacles[key] = _add_shape(grass_roots if site.id=="vine" else solids,root,Vector2.ZERO)
		_sync_obstacle(key)
	$Foraging.chunks.rebuild($Foraging.sites)
	refresh_view()
	if editing:
		return
	$Combat.trials.progress.setup($Garden)
	$Combat.update_grid()
	$Journal.begin()
	if online:
		var coop := preload("res://scripts/coop.gd").new()
		coop.name = "Coop"
		add_child(coop)
	if touch_enabled and not OS.get_cmdline_user_args().has("--dedicated"):
		var layer := CanvasLayer.new()
		layer.name = "Touch"
		layer.layer = 14
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(layer)
		var pad := preload("res://scripts/touch_controls.gd").new()
		pad.name = "Controls"
		layer.add_child(pad)
		pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		$Player/Desktop.touch = pad

func expand(solids: StaticBody2D) -> void:
	var bounds := Atlas.BOUNDS
	var rng := RandomNumberGenerator.new()
	rng.seed = 87231
	for x in range(int(bounds.position.x),int(bounds.end.x),200):
		for y in range(int(bounds.position.y),int(bounds.end.y),160):
			var clearing := sin(x/361.0+y/574.0)+cos(y/271.0-x/425.0)
			var sparse := 0.26 if Rect2(-300,-3360,10400,5000).has_point(Vector2(x,y)) else 0.56
			if Rect2(0,0,1600,960).has_point(Vector2(x+100,y+80)) or rng.randf()<sparse+clearing*0.23:
				continue
			var p := Vector2(x+rng.randi_range(50,150),y+rng.randi_range(40,120))
			if Atlas.travel_lane(p) or $Waters.touches_water(p,73) or $Waters.fords.any(func(ford: Vector2) -> bool: return ford.distance_to(p)<180) or highlands.reserved_for_layout(p) or p.distance_to($Foraging.ruin_position)<200:
				continue
			var id: String = ["stone","flint","vine","berries","stick","wood","wood","wood"][rng.randi_range(0,7)]
			if not Atlas.BOUNDS.grow(-35).has_point(p):
				continue
			if replaced(p) or (Atlas.flooded(p) and p.distance_to(Atlas.LAIRS[0])<640):
				if id in ["stone","wood"]:
					rng.randi_range(0,5 if id=="wood" else 2)
				continue
			var key := "outer_%d_%d" % [x,y]
			var site := {"pos":p,"id":id,"wait":0.0,"hits":0,"outer":true,"loose":id in ["stick","flint"],"fixed":id=="wood"}
			$Foraging.sites[key] = site
			if id=="vine":
				grass_patch(key,p)
			if id not in ["stone","wood"]:
				continue
			var tree := id=="wood"
			var circle := CircleShape2D.new()
			circle.radius = 20 if tree else 25
			site.radius = circle.radius
			obstacles[key] = _add_shape(solids,circle,p)
			var sprite := Sprite2D.new()
			var variation := sin(p.x/177+p.y/136)*192+cos(p.y/51-p.x/89)*126
			var mix := fposmod(sin(x*12.9898+y*78.233)*43758.5453,1.0)
			var marsh := smoothstep(-590,590,$Waters.axis(0,p.y)-p.x+variation)
			var snow := smoothstep(-720,720,$Waters.axis(1,p.x)-p.y+variation)
			var ash := smoothstep(-720,720,p.x-$Waters.axis(2,p.y)+variation)
			var crowns: Array = SWAMP if Atlas.flooded(p) or mix<marsh else CINDERS if mix<ash else FIRS if mix>1.0-snow*(1-ash) else TREES
			sprite.texture = crowns[rng.randi_range(0,5)] if tree else STONES[rng.randi_range(0,2)]
			sprite.centered = false
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			sprite.material = still_art
			anchor_scenery(sprite,tree)
			sprite.position = p
			if Atlas.wading(p):
				sprite.material = wet_tree if tree else wet_rock
			elif tree:
				sprite.material = tree_wind
			else:
				sprite.modulate = Color.WHITE.lerp(Color("c6e6ff"),snow*(1-marsh)).lerp(Color("ffbe9c"),ash)
			scenery[key] = sprite
			add_child(sprite)
	# Outer sites already have jittered, validated locations. Only reroll on respawn.
	$Foraging.queue_redraw()
	if not editing:
		$Wilderness.populate()

func grass_patch(key: String,center: Vector2) -> void:
	# Independent of the terrain seed so clustering never moves trees or rocks.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var phase := rng.randf_range(0,TAU)
	var count := rng.randi_range(1,4)
	for i in count:
		var p := (center+Vector2.RIGHT.rotated(phase+i*TAU/count+rng.randf_range(-0.2,0.2))*rng.randf_range(43,58)).round()
		if not Atlas.BOUNDS.grow(-35).has_point(p) or Atlas.travel_lane(p) or $Waters.touches_water(p,20) or replaced(p) or highlands.reserved_for_layout(p):
			continue
		$Foraging.sites[key+"_grass"+str(i)] = {"id":"vine","outer":true,"pos":p,"hits":0,"wait":0.0,"rooted":true}

func replaced(p: Vector2) -> bool:
	for cut in Layout.data.CLEAR:
		if p.distance_to(cut[0])<=cut[1]:
			return true
	for prop in Layout.data.OBJECTS:
		if p.distance_to(prop[1])<62:
			return true
	return false

func install_objects(solids: StaticBody2D) -> void:
	for i in Layout.data.OBJECTS.size():
		var prop: Array = Layout.data.OBJECTS[i]
		var id: String = prop[0]
		var p: Vector2 = prop[1]
		if id=="crag":
			continue
		var key := "placed_%d"%i
		var site := {"pos":p,"id":id,"wait":0.0,"hits":0,"outer":true,"loose":id in ["stick","flint"],"fixed":true}
		$Foraging.sites[key] = site
		if id not in ["wood","stone"]:
			continue
		var tree := id=="wood"
		var circle := CircleShape2D.new()
		circle.radius = 20 if tree else 25
		site.radius = circle.radius
		obstacles[key] = _add_shape(solids,circle,p)
		var sprite := Sprite2D.new()
		var crowns: Array = SWAMP if p.x<$Waters.axis(0,p.y) else [TREES,FIRS,CINDERS][Atlas.region(p)]
		sprite.texture = crowns[i%6] if tree else STONES[i%3]
		sprite.centered = false
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.material = still_art
		anchor_scenery(sprite,tree)
		sprite.position = p
		if tree:
			sprite.material = tree_wind
		scenery[key] = sprite
		add_child(sprite)

func _process(delta: float) -> void:
	if not editing and DisplayServer.get_name()!="headless":
		wind_seconds += delta
		tree_wind.set_shader_parameter("seconds",wind_seconds)
		wet_tree.set_shader_parameter("seconds",wind_seconds)
	refresh_view()
	highlands.reveal_player($Player.position)

func refresh_view() -> void:
	if editing:
		return
	var camera := get_canvas_transform().affine_inverse()*get_viewport_rect()
	if $Foraging.chunks.focus(camera):
		$Terrain.queue_redraw()
		$Foraging.queue_redraw()
		$Wilderness.queue_redraw()

func _sync_obstacle(key: String) -> void:
	if obstacles.has(key):
		obstacles[key].position = $Foraging.sites[key].pos if $Foraging.sites[key].pos != Vector2.INF else Vector2.ZERO
		obstacles[key].disabled = $Foraging.sites[key].wait > 0 or not $Foraging.sites[key].pos.is_finite()
		if not scenery.has(key):
			$Foraging.refresh_art(key)
			return
		if scenery[key].has_meta("variant") and not obstacles[key].disabled:
			var zone: int = $Foraging.scatter.region(obstacles[key].position)
			scenery[key].texture = $Foraging.HABITATS[zone][2+int(scenery[key].get_meta("variant"))]
		scenery[key].position = obstacles[key].position
		var tree: bool = $Foraging.sites[key].id=="wood"
		scenery[key].material = (wet_tree if tree else wet_rock) if Atlas.wading(obstacles[key].position) else (tree_wind if tree else still_art)
		scenery[key].visible = not obstacles[key].disabled
		$Terrain.queue_redraw()

func _add_shape(body: StaticBody2D, shape: Shape2D, point: Vector2) -> CollisionShape2D:
	var collider := CollisionShape2D.new()
	collider.shape = shape
	collider.position = point
	body.add_child(collider)
	return collider



# Remap the six plains crowns once. Cool shadows, sunlit yellow-green tops.
const LEAF_RAMP := {
	"202419":"343820", "303925":"45532c", "45502d":"637438",
	"606c38":"809544", "849046":"a1b451", "a7ab57":"c4cb68", "cac969":"e5dc86",
	"2c1a19":"442825", "4b2921":"62382a", "703c2c":"8b5132", "915136":"b17042"
}
static var TREES: Array = []
static var FIRS: Array = []
static var CINDERS: Array = []
static var SWAMP: Array = []

# Small overlapping sprays at native resolution. Sample the local canopy for
# shading so a tuft in shadow never has the same value as a sunlit one.
static func leaf_sprays(pixels: Image, variant: int, tint: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = variant+597
	for i in 115:
		var x := rng.randi_range(5,pixels.get_width()-6)
		var y := rng.randi_range(4,52)
		var base := pixels.get_pixel(x,y)
		if base.a<1 or base.v<0.33 or pixels.get_pixel(x-3,y).a<1 or pixels.get_pixel(x+3,y+1).a<1:
			continue
		if base.r>base.g and tint.b>0.5 and base.r>base.b:
			continue
		var lit := base.lerp(tint,0.21 if i%4 else 0.38)
		var edge := base.darkened(0.24)
		var side := 1 if i%2 else -1
		for step in [Vector2i(-2,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(1,0),Vector2i(2,-1)]:
			var px: int = x+step.x*side
			var py: int = y+step.y
			if pixels.get_pixel(px,py).a>0 and pixels.get_pixel(px,py+1).a>0:
				pixels.set_pixel(px,py+1,edge)
				pixels.set_pixel(px,py,lit if step.x!=0 else base)


static func _static_init() -> void:
	var ramp := {}
	for key in LEAF_RAMP:
		ramp[Color(key).to_rgba32()] = Color(LEAF_RAMP[key])
	TREES = canopy(CROWNS,Color("ffe990"),ramp)
	FIRS = canopy(FIRS_BASE,Color("eaffff"))
	SWAMP = canopy(SWAMP_BASE,Color("cded89"))
	CINDERS = canopy(CINDERS_BASE,Color("ffad56"))

static func canopy(sources: Array, tint: Color, ramp := {}) -> Array:
	var result := []
	for source in sources:
		var pixels: Image = source.get_image()
		if pixels==null:
			result.append(source)
			continue
		if pixels.is_compressed():
			pixels.decompress()
		if not ramp.is_empty():
			for y in pixels.get_height():
				for x in pixels.get_width():
					var key := pixels.get_pixel(x,y).to_rgba32()
					if ramp.has(key):
						pixels.set_pixel(x,y,ramp[key])
		leaf_sprays(pixels,result.size(),tint)
		result.append(ImageTexture.create_from_image(pixels))
	return result

const CROWNS = [
	preload("res://assets/crown0.png"),
	preload("res://assets/crown1.png"),
	preload("res://assets/crown2.png"),
	preload("res://assets/crown3.png"),
	preload("res://assets/crown4.png"),
	preload("res://assets/crown5.png"),
]
const SWAMP_BASE = [
	preload("res://assets/swamp0.png"),
	preload("res://assets/swamp1.png"),
	preload("res://assets/swamp2.png"),
	preload("res://assets/swamp3.png"),
	preload("res://assets/swamp4.png"),
	preload("res://assets/swamp5.png"),
]
const STONES = [
	preload("res://assets/stone0.png"),
	preload("res://assets/stone1.png"),
	preload("res://assets/stone2.png"),
]
