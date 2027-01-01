extends RefCounted

# Each material has a separate contour color, including stems and tool handles.
const ART := {
	"raid_lure":[" vll    llv ","  vv ll vv  ","   vyyhyv   ","  voyHHyo   "," oorprrpyyo "," oaprWprayo ","  oarraaoo  ","   oyyyy    ","    voo     ","   lv vv    "],
	"watch_bell":["    oo    ","   y  y   ","   oooo   ","  yHWhyo  "," yhWHhyyo "," yhHhhyyo "," yhhhyoyo ","ohhhhyyyyb","byyyyyyyyb","   boo    ","   byb    "],
	"night_seed":["    ll   l "," ll lv  lv ","  vvvl v   ","    vvv    ","   uuuu    ","  uUUUum   "," uUWHhuum  "," uHHYyumm  ","  uYYmum   ","   ummm    ","    mm     "],
	"light_wire":["        WHH ","   HHyy HyH ","  Hy  oyby  "," Hy HHyyyo  "," HyHy  oyyo "," HyHy HHyyyo"," oyHyHy  oyo","  oyHy   Hy ","   oyHHHHyo ","    oyyyoo  "," WHHy       "," HyH        "],
	"quill":["     ww","    wcc","   wcd","  wcd"," ccg","sg","y"],
	"plate":[" gggg ","gwsssg","gsggsd","gswwsd"," gssd","  gg"],
	"crown":["W  W  W","HyHyHyH","yHHHHHy"," oyyyo"," ooooo"],
	"pearl":["   uuUU  ","  uUWWWU "," uWWUUtUU"," uWtttttU"," uUtttccu"," mutccdum","  mmuuum ","   mmmm  "],
	"cinder":["     Y   ","    YH   ","  Y YHy  "," yHYYWHy ","yHHHHHYyo","oYbbHYbbo"," bonbbon ","  nnnnn  "],
	"chest_kit":["  jjjjjjjjj  "," eywwyyyywwye"," oyssyyyyssyo"," oegggeeegggo","nnnnnHHHnnnnn"," oessHyHsseeo"," obssnynssbbo"," oeooeeeoeeeo"," bnggnnnggnnb","  nn     nn  "],
	"bench_kit":["       sww   "," jjjj  gs    "," oonn  eo   s"," ob    eo  sg","jjjjjjjjjjjjj","eeyeeeyeeeeye","nnonnnnnnnonn"," bo       ob "," bojjjjjjjob "," nobbbbbbbon "," nn       nn "],
	"lab_kit":["     gsg     ","     tct     ","    tWtct    ","   tWllvct   ","   cvlvvvc   ","  gggsssggg  ","ttttttttttttt","cddcccccccddc","gggggsHsggggg"," dgcdddddcgd "," ng       gn "],
	"plant_box":["   ll    ll  ","  lvvl  lvvl ","   vv llvv   "," ll vlvlv ll "," vllvvkvllvv ","jjjjjjjjjjjjj","oeeeoeeeoeeeo","nnnnnllvnnnnn"," beellvveeeb "," beeeveeeeeb "," nnnnnnnnnnn "],
	"stone_wall":["wwwswwwswww","gggsgggsggg","sssssssssss","gsgggsgggsg","sssssssssss","gggsgggsggg","sssssssssss","gsgggsgggsg"],
	"wall_kit":["j      j","ojjjjjjo","obobobob","oyyyyyyo","obobobob"],
	"door_kit":["jjjjjjjjjjj","booooooooob","bojjbejjbob","bobeoebebob","boebebebWob","boebebebhob","bojjbbjjbob","boeeeeeeeob","ss       ss"],
	"wood_floor":["jjjjjejjjjj","bbobboebbbb","ooooooooooo","jjjejjjjjjj","bbboebbbobb","ooooooooooo","jjjjjjjejjj","bbbbbbboebb"],
	"stone_floor":["wwwwwswwwww","gggggsggggg","sssssssssss","wwswwwwwsww","ggsgggggsgg","sssssssssss","wwwwswwwwww","ggggsgggggg"],
	"kitchen_kit":["         j   ","   sss  j    "," sswwwsjsss  ","ssggggggggss "," sgggggggs   "," sgggggggs   ","  sssssss    ","  j y y j    "," j yHWHy j   ","  ooooooo    "],
	"sling":[" n       n "," ny     yn ","  no   on  ","  nngggnn  ","   nsssn   ","    nnn    ","    ny     ","    no     ","   ny      ","   no      "],
	"thornburst":["    j  j  j   ","   jojejjejj  ","nnnyoyowwwwgs ","ojjnyyngggggs ","ebbyoyowwwwgs ","nbbnyynnnnnns ","nbn  n  e e   ","nn            "],
	"splinter":["     y  h  y ","   nnonnonny "," ynjjjjjeeen "," nnnnooobbby ","  nobnnnnnn  "," nob  n      ","nbb          "],
	"ice_blaster":["   t  t t    ","  ctctctctt  "," swwcccttccc "," ggdcctctttt ","  sggccccc   "," cd  g       "," dc          "],
	"frost_cell":["   ss   ","  gwwg  "," cttttc "," ctwctc "," ccttcc "," ctwttc ","  gssg  "],
	"compass":["     yhy     ","   byhhhyy   ","  yhbbbbbhy  "," yhbddwddddy "," ybdddddrdby ","ybddddrrdddby","hwdddyhydddwh","ybddddycdddby"," ybddcddddby "," ybdcddwddby ","  yybbbbbby  ","   byhhhyy   ","     yyy     "],
	"wrap":[" ww   ww "," whwwwhw ","  yyyyy  "," bbyhybb "," boohoob ","booohooob","bbbbbbbbb"],
	"fire_kit":["    y    ","   yy  y "," y yhy y ","  yyhyy  ","  yhwhy  "," bbyhybb ","  obbbo  ","bbbo obbb"],
	"post":["     H     ","    yyy    ","   csssg   ","  cssgggg  "," yHHHHHHHy ","  yHHWHHy  ","  yHWWWHy  ","  yHHWHHy  ","  oyyyyyo  ","    jez    ","    jez    ","   oyyyo   ","  sgggggg  "],
	"cord":["  yyyy   "," yobbby  "," yo   by ","  yob by ","  byob y "," y  yoy  "," oy  bob ","  yyy ob "],
	"ration":["  hhhhhh "," yoooyyyo"," byyyyyyb"," boyhhyob"," boyhhyob"," byyyyyyb","  bbbbbb "],
	"melon":["  l l     ","  vll   vv"," lllvvvvll","llvlvvlll ","llvlvllv  "," lvvllv   ","  vvvv    "],
	"pumpkin":["    vll   ","    v     "," yyoyyoyy ","yyooyyooyo","yyooyyooyo"," oooyyooo ","  bbbbbb  "],
	"light_plant":["   hhh   ","  hwyyh  ","  hyyyh  ","   vvv   ","ll  v  ll"," vllvllv ","   vvv   "],
	"glow":["   H","   H","  HWH","HHWWWHH","  HWH","   H","   Y"],
	"shell":["h    h","yhhhhb","hobbob","hyyyob"," oyob","  bb"],
	"pulp":[" pppp","pwrarp","prarrp","lppppl"," vllv","  vv"],
	"nectar":["  bb","  ww","  cd"," cwpc","cwprrd","cprrad"," dddd"],
	"silk":["oyyyyo"," swws"," wccs"," ccwsw"," wwss","oyyyyo"],
	"sap":["l   l"," vlv","  y","  hy"," yhyo","yhyyob"," ooob"],
	"barb":["      j","    jje","   jez","jjjezz","  ezn"," jez","ez"],
	"dew":["  t","  tc"," ttcC","tWccCd","ttCCdd"," CCdd","  dd"],
	"chime":["  uu"," uUUu"," Uuum"," Uuum","Uuuumm","mmmmmm","  hy"],
	"ember":["   h"," y yy"," yhyo","oywhyo","royoor"," nron","  nn"],
	"ray":["      H","     HW","    HW","   HW","  HW"," HW","HY"],
	"lab_core":["  sgggggs  "," ggwwwwwgg "," gclhhhvcg "," gvlwhhlvg "," gcvllvvcg ","  swgggws  ","   yoyoy   "],
	"wing":["  www"," wccd","wcddd","wcwww"," dcccd"," d dd"],
	"carapace":["  pp"," prrp","prrarp","rraarr"," arra","  aa"],
	"antler":["w    w","h w  h","hyh hyw"," yy yy","  yyo","   b"],
	"veil":[" www","wcwcc","wwwccw","ccwcwd","cd cd"," d d"],
	"fang":["hhhhh","hwhhy","hhyy","why","hy","h"],
	"core":["  rrrr  "," rphhyr "," rahhyr ","  arra  ","   aa   "],
	"caster":["       lll  ","    llvlhlv ","   vllyvllv ","  vlhrpvvv  ","  lvrarvv   ","  vllvv     ","  ovv       "," bo         ","bo          "],
	"thorn":["          w ","        wlv ","       wllv ","      wllv  ","   l wllv   ","   lvllv    ","    vvvll   ","   ob  v    ","  ob        "," ob         "],
	"husk":["l    l"," vllv"," ryyr","ryhhyr","aryyra"," aaaa"],
	"axe": ["       oo    ","      oo ss  ","     oo swss ","    bo swwws ","    obsswwwws","   ob  ssswws","  ob     sss "," ob          ","ob           ","b            "],
	"pick":["   sswwss    ","  swssosss   "," sws oob ss  "," ss oo    ss "," s oo      s ","  oo         "," oo          ","oo           ","b            "],
	"wood":["     ooo","    oyyob","   oyoobb","  oyoobb"," yyyobb","yhhybb","yoyyb"," bbb"],
	"stone":["  www"," wsssg","wwsssgg","ssssggg"," ggggg"],
	"stick":["         hy","      b yo ","      oyo  ","     oyo   ","    oyo    "," b oyo     ","  yob      "," yo        ","ob         "],
	"flint":["        c  ","       cc  ","      cwwc ","     cwwcd ","   ccwwccd ","  ccwwccdd "," ccwwccddd ","  ccccddd  ","   ddddd   "],
	"vine":["       fii   ","      fi  i  ","     fi  ki  ","     i  ki fi","     kiffiii ","    jziiikk  ","   ejjnkkiif ","   nneznki   ","  jjeznn k   "," jjeejn      "," nejn        ","  nn         "],
	"berries":[" ll  ll","  vlvl"," rp  rp","rprr rrr"," aa  aa","   rp","  rrr","   aa"],
	"chest":[" ooyoooooyoo ","ooyhyoooyhyoo","bbbybbbbbybbb","oooyoooooyooo","bbbbbyyybbbbb","oooyoybyoyooo","bbbybyyybybbb","oooyooooooyoo","bbbbbbbbbbbbb"]
}
const MATERIALS := {
	"YHW":["ae572c","ffa72a","ffe568","fffcd9"],
	"nzej":["422430","664035","945034","ce8247","ffd192"],
	"muU":["4a3361","76599e","b393e2","eedaff"],
	"Ct":["295778","47a8dc","b7fafa"],
	"oybh":["773e26", "bd6836","eea551","944924","ffdc87"],
	"swg":["475464","a6b4ba","edf0db","788493"],
	"cd":["314568","82c4dd","526e9a"],
	"fik":["373d20","a4b36d","768846","50602d"],
	"lv":["2f592d","a4da58","52a246"],
	"rpa":["88243a","ee474b","ffaca0","b62a41"]
}
const Art = preload("res://scripts/botanical_art.gd")
static var cache := {}

static var gray := {}

static func desaturated(id: String,texture: Texture2D) -> Texture2D:
	if not gray.has(id):
		var image := texture.get_image()
		for y in image.get_height():
			for x in image.get_width():
				var pixel := image.get_pixel(x,y)
				var value := pixel.get_luminance()
				image.set_pixel(x,y,Color(value,value,value,pixel.a*0.72))
		gray[id] = ImageTexture.create_from_image(image)
	return gray[id]

# Scale the artwork by category while retaining the relative sizes within each group.
const Atlas = preload("res://scripts/atlas.gd")
const GROUND_SCALE := 1.25
const HAND_SCALE := 0.69
static var pickup_sizes := {}
const UI_SCALE := 1.5
const DROP_SCALE := 2.0
static var drop_ids := {}
static var bounds := {}

static func ui_texture(id: String) -> Texture2D:
	if id in Art.SHAPES:
		return Art.sprite(id)
	if not cache.has(id):
		cache[id] = bake(id)
	return cache[id]

static func native_size(id: String) -> Vector2:
	if not bounds.has(id):
		ui_texture(id)
		if id in Art.SHAPES:
			bounds[id] = Art.visible_bounds[id]
	return bounds[id].size

static func ui_rect(id: String,center: Vector2,limit := 36.0) -> Rect2:
	if drop_ids.is_empty():
		for plant in Atlas.FLORA.values():
			drop_ids[plant[1]] = true
		for kind in Atlas.FAUNA:
			if kind not in Atlas.GAME:
				var enemy: Array = Atlas.FAUNA[kind]
				drop_ids[enemy[1]] = true
				drop_ids[enemy[2]] = true
	var native := native_size(id)
	var factor := DROP_SCALE if drop_ids.has(id) else UI_SCALE
	var extent := (native*minf(factor,limit/maxf(native.x,native.y))).round()
	return Rect2((center-extent*0.5).round(),extent)

static func ui(canvas: CanvasItem,id: String,center: Vector2,missing := false,tint := Color.WHITE,limit := 36.0) -> void:
	var tex := ui_texture(id)
	var dest := ui_rect(id,center,limit)
	canvas.draw_texture_rect_region(desaturated(id,tex) if missing else tex,dest,bounds[id],tint)

static func separate_hand_art(id: String) -> bool:
	var item: Resource = preload("res://scripts/pack.gd").CATALOG.get(id)
	return id.begins_with("ally_") or id in ["compass","wrap","pick"] or (item!=null and (item.damage>0 or item.durability>0))

static func paint_size(id: String,texture: Texture2D) -> Vector2:
	var size := texture.get_size()
	if id not in Art.SHAPES:
		return size*(3 if id=="chest" else 2)
	var longest := maxf(size.x,size.y)
	var zoom := 28.0/longest if id in FOOD_AND_LOOT else minf(1.5,26.0/longest)
	return (size*zoom).round()

static func pickup_rect(id: String) -> Rect2:
	if pickup_sizes.has(id):
		return pickup_sizes[id]
	var native := native_size(id)
	var extent := (native*GROUND_SCALE).round()
	if not separate_hand_art(id):
		# Use the original held silhouette, excluding the transparent texture border.
		var tex := ui_texture(id)
		var held := native*paint_size(id,tex)/tex.get_size()*HAND_SCALE
		extent = extent.max(held.round())
	pickup_sizes[id] = Rect2((-extent*0.5).round(),extent)
	return pickup_sizes[id]

static func pickup(canvas: CanvasItem,id: String,wet: bool) -> void:
	var rect := pickup_rect(id)
	var texture := ui_texture(id)
	if wet:
		preload("res://scripts/atlas.gd").wet_sprite(canvas,texture,rect,bounds[id])
	else:
		canvas.draw_texture_rect_region(texture,rect,bounds[id])

const FOOD_AND_LOOT := ["chicken_meat","boar_meat","crab_meat","roast_chicken","roast_boar","roast_crab","leech_sac","frost_eye","spines","fire_gill"]

static func paint(canvas: CanvasItem, id: String, missing := false, tint := Color.WHITE, wet := false) -> void:
	if id in Art.SHAPES:
		var sprite := Art.sprite(id)
		var extent := paint_size(id,sprite)
		if wet:
			preload("res://scripts/atlas.gd").wet_sprite(canvas,sprite,Rect2((-extent/2).floor(),extent),Rect2(Vector2.ZERO,sprite.get_size()))
			return
		canvas.draw_texture_rect(desaturated(id,sprite) if missing else sprite,Rect2((-extent/2).floor(),extent),false,tint)
		return
	if not cache.has(id):
		cache[id] = bake(id)
	var texture: Texture2D = cache[id]
	var size := paint_size(id,texture)
	if wet:
		preload("res://scripts/atlas.gd").wet_sprite(canvas,texture,Rect2((-size/2).floor(),size),Rect2(Vector2.ZERO,texture.get_size()))
		return
	canvas.draw_texture_rect(desaturated(id,texture) if missing else texture,Rect2((-size/2).floor(),size),false,tint)

static func bake(id: String) -> Texture2D:
	var rows: Array = ART.get(id,["  www  "," wccdw "," wcdcw ","  ddw  "])
	var atlas = preload("res://scripts/atlas.gd")
	var base := id.trim_prefix("ally_")
	var image := Image.create(15,rows.size()+2,false,Image.FORMAT_RGBA8)
	for border in [true,false]:
		for y in rows.size():
			for x in rows[y].length():
				var pixel: String = rows[y][x]
				if pixel == " ":
					continue
				for keys in MATERIALS:
					var i: int = keys.find(pixel)
					if i < 0:
						continue
					var colors: Array = MATERIALS[keys]
					if border:
						image.fill_rect(Rect2i(x,y,3,3),Color(colors[0]))
					else:
						image.set_pixel(x+1,y+1,Color(colors[i+1]))
					break
	if not ART.has(id):
		var color := Color(atlas.FLORA[base][5]) if base in atlas.FLORA else Color.from_hsv(float(absi(id.hash())%360)/360.0,0.55,0.95)
		for y in image.get_height():
			for x in image.get_width():
				var pixel := image.get_pixel(x,y)
				if pixel.a>0:
					image.set_pixel(x,y,color.darkened(1.0-pixel.v))
	bounds[id] = Rect2(image.get_used_rect())
	return ImageTexture.create_from_image(image)
