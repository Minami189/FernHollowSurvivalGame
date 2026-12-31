extends RefCounted

# Each row is one pixel high. The bottom edge is the shared ground anchor.
const PALETTE := {
	"x":"392332","b":"5d3330","r":"874633","o":"b66536","a":"e4984d","p":"ffca79",
	"k":"303342","g":"52546a","s":"8893a3","w":"dbe8dc","y":"ffdf62","h":"fff4c6",
	"n":"233745","t":"326066","v":"519697","c":"91dcd2","l":"63d871","m":"caff82"
}
const ROWS := {
	"post":[
		"       xx       ",
		"      xppx      ",
		"      xaox      ",
		"     nnnnnn     ",
		"    ncvvvttn    ",
		"   ncvvvttttn   ",
		"  nvvvtttttttn  ",
		" nxppaaaaaaaoxn ",
		" nnnnnnnnnnnnnn ",
		"  xoyyyyyyyyox  ",
		"  xopyhyyhypox  ",
		"  xoyyhhhyyyox  ",
		"  xoyhhhhhyyox  ",
		"  xoyyhhhyyyox  ",
		"   xayyyyyyox   ",
		"  xxppaaaaooxx  ",
		"  nttnnnnnnttn  ",
		"    xroaaobx    ",
		"     xoaobx     ",
		"     xoaobx     ",
		"     xoaobx     ",
		"    xxpaorxx    ",
		"    xroaorbx    ",
		"   nnnnnnnnnn   ",
		"   nsvvtttttn   ",
		"   nnnnnnnnnn   "
	],
	"kitchen_kit":[
		"           xx     ",
		"          xpx     ",
		"    kkk  xax      ",
		"  kkwwwkkaxkkkk   ",
		" ksggyyyooyyyggkk ",
		"kggssssssssssssggk",
		" kkgswwggggkkkgkk ",
		"  kkgswggggkkkgk  ",
		"   kkggggggkkkk   ",
		"  xxkkkkkkkkkkxx  ",
		" xroxxy hy yxxorx ",
		"xro xoayhyyaox orx",
		" xxxrrrooaoorrrxx ",
		"    xxxxxxxxxxx   "
	],
	"chest_kit":[
		"  xxxxxxxxxxxxxxxx  ",
		" xagwppppppppppwgax ",
		"xpassaaaaaaaaaassapx",
		"xagsgrrrrrrrrrrgsgax",
		"xowssaooaaaooaasswox",
		"xosggbbbbbbbbbbggsox",
		"xorggooooyyooooggrox",
		"xxxxxxxbyhhybxxxxxxx",
		"xprssrabyyxybarssrpx",
		"xarggrobyxxyborggrax",
		"xorwsrrbappybrrswrox",
		"xbrgsrrobbbborrsgrbx",
		"xorggoaaoooaaooggrox",
		"xbkggbbbbbbbbbbggkbx",
		" xxxxxxxxxxxxxxxxxx ",
		" xxbbx        xbbxx "
	],
	"bench_kit":[
		"            kk       ",
		"          kkwwkk     ",
		"  xxxxx   ksssgk   k ",
		" xpaaax    krkk   kwk",
		" xrobbx   xax    ksk ",
		"xxbbxxbxxxoxxxxxkgkxx",
		"xpppppppppppapppppppx",
		"xaoooaaoooaaaaoooooax",
		"xrrrrrrbbrrrbrrbrrrrx",
		"xpaaxaaaaaaoaaaaaxapx",
		"xoxsrrrroorrrrorrsxox",
		"xxrbxxxxxxxxxxxxxbrxx",
		" xaobx         xboax ",
		" xrobxxxxxxxxxxxborx ",
		" xroxpaaooaaaaooaxorx",
		" xrbxrrrrrrrrrrrxbrx ",
		" xxxx           xxxx "
	],
	"lab_kit":[
		"       kkkkk        ",
		"       ksswk        ",
		"        nccn   kkkk  ",
		"       nwccn  kssk ",
		"      nwcvtvn  kgk  ",
		"     nwccmvvvn  ksk ",
		"     ncwmmlmvn  ksk ",
		"     ncllllvtnnktk ",
		"      ntvvttn  ksk ",
		"  kkkkggssggkkkkgk  ",
		" nccwwwwcccccwwcccn ",
		"ncvvvvvvvvvtvvvvvvcn",
		"nttttttttttttttttttn",
		"nnnnnnnnnnnnnnnnnnnn",
		"nvccvtnkgwwgkntvccvn",
		"ntvvvtnkgymgkntvvvtn",
		"nttnttnkggggknttnttn",
		"nvvnvtnnnnnnnntvnvvn",
		" nttnnnnnnnnnnnnttn ",
		" nnnn          nnnn "
	]
}
static var cache := {}

static func texture(kind: String) -> Texture2D:
	if not cache.has(kind):
		var rows: Array = ROWS["post" if kind=="post_lit" else kind]
		var width := 0
		for row in rows:
			width = maxi(width,row.length())
		var image := Image.create(width,rows.size(),false,Image.FORMAT_RGBA8)
		for y in rows.size():
			for x in rows[y].length():
				var key: String = rows[y][x]
				if key!=" ":
					var color := Color(PALETTE[key])
					if kind=="post" and key in ["h","y"]:
						color = Color("96b2a6" if key=="h" else "526e72")
					image.set_pixel(x,y,color)
		cache[kind] = ImageTexture.create_from_image(image)
	return cache[kind]

static func paint(view: Node2D,kind: String) -> void:
	var tex := texture(kind)
	var size := tex.get_size()*2
	view.draw_texture_rect(tex,Rect2(-size.x/2,6-size.y,size.x,size.y),false)
