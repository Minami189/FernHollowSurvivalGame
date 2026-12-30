extends RefCounted

# Each material has a separate contour color, including stems and tool handles.
const ART := {
	"chest_kit":["  jjjjjjjjj  "," eywwyyyywwye"," oyssyyyyssyo"," oegggeeegggo","nnnnnHHHnnnnn"," oessHyHsseeo"," obssnynssbbo"," oeooeeeoeeeo"," bnggnnnggnnb","  nn     nn  "],
	"bench_kit":["       sww   "," jjjj  gs    "," oonn  eo   s"," ob    eo  sg","jjjjjjjjjjjjj","eeyeeeyeeeeye","nnonnnnnnnonn"," bo       ob "," bojjjjjjjob "," nobbbbbbbon "," nn       nn "],
	"lab_kit":["     gsg     ","     tct     ","    tWtct    ","   tWllvct   ","   cvlvvvc   ","  gggsssggg  ","ttttttttttttt","cddcccccccddc","gggggsHsggggg"," dgcdddddcgd "," ng       gn "],
	"plant_box":["   ll    ll  ","  lvvl  lvvl ","   vv llvv   "," ll vlvlv ll "," vllvvkvllvv ","jjjjjjjjjjjjj","oeeeoeeeoeeeo","nnnnnllvnnnnn"," beellvveeeb "," beeeveeeeeb "," nnnnnnnnnnn "],
	"stone_wall":["wwwswwwswww","gggsgggsggg","sssssssssss","gsgggsgggsg","sssssssssss","gggsgggsggg","sssssssssss","gsgggsgggsg"],
	"wall_kit":[" jb       jb "," jbejbejbejbe"," obeobeobeob "," obbbbbbbbbbo"," oeooeooeooe "," obeobeobeob "," sswsswsswss "],
	"door_kit":["jjjjjjjjjjj","booooooooob","bojjbejjbob","bobeoebebob","boebebebWob","boebebebhob","bojjbbjjbob","boeeeeeeeob","ss       ss"],
	"wood_floor":["jjjjjejjjjj","bbobboebbbb","ooooooooooo","jjjejjjjjjj","bbboebbbobb","ooooooooooo","jjjjjjjejjj","bbbbbbboebb"],
	"stone_floor":["wwwwwswwwww","gggggsggggg","sssssssssss","wwswwwwwsww","ggsgggggsgg","sssssssssss","wwwwswwwwww","ggggsgggggg"],
	"kitchen_kit":["         j   ","   sss  j    "," sswwwsjsss  ","ssggggggggss "," sgggggggs   "," sgggggggs   ","  sssssss    ","  j y y j    "," j yHWHy j   ","  ooooooo    "],

	"sling":[" n       n "," ny     yn ","  no   on  ","  nngggnn  ","   nsssn   ","    nnn    ","    ny     ","    no     ","   ny      ","   no      "],
	"splinter":["     y  h  y ","   nnonnonny "," ynjjjjjeeen "," nnnnooobbby ","  nobnnnnnn  "," nob  n      ","nbb          "],
	"ice_blaster":["   t  t t    ","  ctctctctt  "," swwcccttccc "," ggdcctctttt ","  sggccccc   "," cd  g       "," dc          "],
	"frost_cell":["   ss   ","  gwwg  "," cttttc "," ctwctc "," ccttcc "," ctwttc ","  gssg  "],
	"compass":["     yhy     ","   byhhhyy   ","  yhbbbbbhy  "," yhbddwddddy "," ybdddddrdby ","ybddddrrdddby","hwdddyhydddwh","ybddddycdddby"," ybddcddddby "," ybdcddwddby ","  yybbbbbby  ","   byhhhyy   ","     yyy     "],
	"wrap":[" ww   ww "," whwwwhw ","  yyyyy  "," bbyhybb "," boohoob ","booohooob","bbbbbbbbb"],
	"fire_kit":["    y    ","   yy  y "," y yhy y ","  yyhyy  ","  yhwhy  "," bbyhybb ","  obbbo  ","bbbo obbb"],
	"post":["   bbb   ","  byhyb  ","  bhwhb  ","  byhyb  ","   bob   ","    b    ","    b    ","   bbb   "],
	"cord":["  yyyy   "," yobbby  "," yo   by ","  yob by ","  byob y "," y  yoy  "," oy  bob ","  yyy ob "],
	"ration":["  hhhhhh "," yoooyyyo"," byyyyyyb"," boyhhyob"," boyhhyob"," byyyyyyb","  bbbbbb "],
	"melon":["  l l     ","  vll   vv"," lllvvvvll","llvlvvlll ","llvlvllv  "," lvvllv   ","  vvvv    "],
	"pumpkin":["    vll   ","    v     "," yyoyyoyy ","yyooyyooyo","yyooyyooyo"," oooyyooo ","  bbbbbb  "],
	"light_plant":["   hhh   ","  hwyyh  ","  hyyyh  ","   vvv   ","ll  v  ll"," vllvllv ","   vvv   "],
	"glow":["      H","  H   H   H","     HWH","   HHWWWHH","  HHWWWWWYH","   HWWWWYY","HH HYWWYYH HH","    HYYYH","     HYH","  H   H   H","      H"],
	"shell":["  h       h","  hyh  h hy","  yhhhhhhyb","  yoobbboyb","  hyoooooyb","  yhyyyyyob","   oyoyyob","    byyob","     bbb"],
	"pulp":["     ppp","   pwwprrp","  prprrarrp"," pwrarrprrrp"," pprrrarrarp"," lppprrrrrrv"," vlppppppplv","  vlllllllv","   vvvvvvv"],
	"nectar":["     bbb","     yyo","    cwwwc","     c d","    cwwcd","   cwwppcd","  cwpppprrd","  cwpprrrrd","  cprrrrrad","   draaaad","    ddddd"],
	"silk":["   yhhhhhy","  oyyyyyyyo","   bsssssb","   swcwwws","   cwwwccs","   wwccwws","   ccwwwcs  w","   wwwccws s","   swwwwssw","  oyyyyyyyo","   obbbbbo"],
	"sap":["   ll    ll","    vl  lv","     vvvv","      y","     yhyo","     yhyo","    yhyyob","   yhhyyoob","   yhyyooob","    oyoobb","     obbb"],
	"barb":["          j","         je","       jjee","      jeez","    jjjeez","  jjjeeezz","     eznz","    jezn","   jez","  ez"," nz"],
	"dew":["      t","      t","     tcc","    tcccC","   ttccCCd","  ttWccCCdd","  tWWccCCdd","  ctccCCddd","   cCCddtd","    ddddd"],
	"chime":["     uuu","     u u","    uUUuu","   uUUUuum","   uUuuumm","   uUuuumm","  uUuuummmm","  UUUUUUuum"," ummmmmmmmmm","     hy","     yo"],
	"ember":["        h","    y   yy","    yy  yho","   yhyoyhyo","  oywhyhyoo","  royyoyorr","   rbooorb","  nnnoonznn","  nzronnzrn","   nnrnorn","    nnnnn"],
	"ray":["          H","   H     HWH","        HWH","       HWY","H     HWY  H","     HWY","    HWY","   HWY   H","  HWY"," HWY"," Y     H"],
	"lab_core":["  sgggggs  "," ggwwwwwgg "," gclhhhvcg "," gvlwhhlvg "," gcvllvvcg ","  swgggws  ","   yoyoy   "],
	"wing":["    wwww  ","  wwcccd  "," wcccdd   "," wccwwwww ","  ddcccccd","  dddcccd "," dd  ddd  "],
	"carapace":["    ppp    ","  pprrrpp  "," prrra rrp "," prraaarrp "," arrraarra ","  arrrrra  ","   aaaaa   "],
	"antler":["  w     w  ","  h w   h  ","  hyh  wy  ","   yy  hyhw","    y  yyh ","    yyyo   ","     oo    ","     b     "],
	"veil":["   wwwww  ","  wcwccw  ","  wwwwccw "," cwcccwcc "," ccwccwd  "," cd ccwd  ","  d  cd   ","     d    "],
	"fang":["  hhhhhhh ","  hwwhhyy ","  hhhhyy  ","  whhhy   ","  hhyy    ","  hyy     "," hy       "," h        "],
	"core":["  rrrr  "," rphhyr "," rahhyr ","  arra  ","   aa   "],
	"caster":["       lll  ","    llvlhlv ","   vllyvllv ","  vlhrpvvv  ","  lvrarvv   ","  vllvv     ","  ovv       "," bo         ","bo          "],
	"thorn":["          w ","        wlv ","       wllv ","      wllv  ","   l wllv   ","   lvllv    ","    vvvll   ","   ob  v    ","  ob        "," ob         "],
	"husk":["  l      l  ","  vll  llv  ","   vvllvv   ","  rryyyrr   "," rryhhyrrr  "," arryyrraa  ","  aarraaa   ","   aaaaa    "],
	"axe": ["       oo    ","      oo ss  ","     oo swss ","    bo swwws ","    obsswwwws","   ob  ssswws","  ob     sss "," ob          ","ob           ","b            "],
	"pick":["   sswwss    ","  swssosss   "," sws oob ss  "," ss oo    ss "," s oo      s ","  oo         "," oo          ","oo           ","b            "],
	"wood":["        oooo ","      ooyyyob","     oyyobbob","    oyyoobbob","   oyyoobbbb ","  yyyyobbb   "," yhhhybb     "," yhoyhyb     "," yhoohy      "," byhhy       ","  bbb        "],
	"stone":["    wwwww   ","   wwwsssg  ","  wwwssssgg "," wwswssssgg "," ssssss sggg"," gsssggggggg","  ggggggggg "],
	"stick":["         hy","      b yo ","      oyo  ","     oyo   ","    oyo    "," b oyo     ","  yob      "," yo        ","ob         "],
	"flint":["        c  ","       cc  ","      cwwc ","     cwwcd ","   ccwwccd ","  ccwwccdd "," ccwwccddd ","  ccccddd  ","   ddddd   "],
	"vine":["       fii   ","      fi  i  ","     fi  ki  ","     i  ki fi","     kiffiii ","    jziiikk  ","   ejjnkkiif ","   nneznki   ","  jjeznn k   "," jjeejn      "," nejn        ","  nn         "],
	"berries":["  lll   ll  ","  llll lll  ","    vlvlv   "," rrr vl rrr ","rprrr  rprrr","rrrrr  rrrrr"," raa rrr aa ","    rprrr   ","    rrrrr   ","     aaa    "],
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

const FOOD_AND_LOOT := ["chicken_meat","boar_meat","crab_meat","roast_chicken","roast_boar","roast_crab","leech_sac","frost_eye","spines","fire_gill"]

static func paint(canvas: CanvasItem, id: String, missing := false, tint := Color.WHITE, wet := false) -> void:
	if id in Art.SHAPES:
		var sprite := Art.sprite(id)
		var fit := 28.0/maxi(sprite.get_width(),sprite.get_height())
		var zoom := fit if id in FOOD_AND_LOOT else minf(1.5,26.0/maxi(sprite.get_width(),sprite.get_height()))
		var extent := (sprite.get_size()*zoom).round()
		if wet:
			preload("res://scripts/atlas.gd").wet_sprite(canvas,sprite,Rect2((-extent/2).floor(),extent),Rect2(Vector2.ZERO,sprite.get_size()))
			return
		canvas.draw_texture_rect(desaturated(id,sprite) if missing else sprite,Rect2((-extent/2).floor(),extent),false,tint)
		return
	if not cache.has(id):
		cache[id] = bake(id)
	var texture: Texture2D = cache[id]
	var scale := 3 if id == "chest" else 2
	var size := texture.get_size()*scale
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
	return ImageTexture.create_from_image(image)
