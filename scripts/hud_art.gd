extends RefCounted

const INK := Color("30201c")
const PANEL := Color("392923")
const BRASS := Color("d7a35e")
const CREAM := Color("fff1c3")
const SAGE := Color("c0dc88")
const SHADOW := Color("20141199")
const COLORS := {
	"r":"ac3540","p":"f0574b","h":"ff9980","w":"fff4d0","y":"ffcd65","o":"df843d",
	"b":"8d4b2e","l":"c0cf69","g":"72934d","s":"a89783","k":"563228","a":"ebbc79"
}
const GLYPHS := {
	"camp":["  b b    ","   yyyyy ","  ywoyyo ","  y oyoob"," yw  oyob","yw   booo","bbbbbbbbb"],
	"grove":["    l    ","   llg   ","  lllgg  "," lglgggg ","  llggg  "," lgggggg ","    a    ","   bab   "],
	"danger":["r       r"," rwwwwwr "," wwwwwww "," wwkkwkkw"," wwkkwkkw","  wwwww  ","   w w w "],
	"den":["  sssss  "," ssaasbs ","ss     ss","sb p p bs","sb     bs","bb     bb","bb     bb"],
	"loot":[" yyyyyyy ","yoaoaoaoy","yoooooooy","yywwwwwyy","ybboobbby","ybbwwbbby"," yyyyyyy "],
	"lab":["  wwww  ","   ww   ","   ww   ","  w  w  "," wllllw ","wllwlllw","wggggggw"," wwwwww "],
	"ford":["   ss  ss","  sww  ss","         "," ss   ss "," ww   ww ","   ss    ","  sww    "],
	"book":[
		"  wwww   wwww  "," wwwwww wwwwww ","byyyyywawyyyyyb","bywwyywawyywwyb",
		"byyyyywawyyyyyb","bywwwywawywwwyb","byyyyywawyyyyyb","bywwyywawyywwyb",
		"byyyyywawyyyyyb","baaaaaybyapraab","booooobbboproob","      bbb pr   ","          p    "],
	"gear":[
		"     www     "," ww  wyy  ww "," wyywwyyywyy ","  yyyyyyyyy  ",
		"  wyyoooyyy  ","wwyyo   oyyww","wyyyo   oyyyy","ayyyo   oyyya",
		"  ayyoooyya  ","  yyyyyyyya  "," ayybayyabya "," aa  ayy  aa ","     aaa     "],
	"heart":[
		" rrr   rrr ","rphpp ppppr","rhwpppppppr","rhppppppppr","rpppppppprr",
		" rpppppprr ","  rpppprr  ","   rpppr   ","    rrr    ","     r     "],
	"food":[
		"      bbbb  ","    boyyyob ","   boywwyyo ", "   oyyoyooo ", "   oyoooboo ",
		"   ooooobbb ","   boooobb  ","  swbbbb    ","w ww        ","www         "," ww         "],
	"embers":[" s   s ","  s s  ","   s   ","       ","  bbss ","ssbbbbb","bbbbsss"],
	"flame":["    o  ","   oo  ","  oyo  ","o oyy o","ooyyyoo","oyywoyo","oywwwyo"," owwwo ","  oyo  "],
	"map":[
		"   aw    aw  "," aawwyaaawwyy","ayllwyyaaallw","ayglwywaaglgw","awywwyyaaayww",
		"awyywooyarrrw","ayowyayowrrrw","aoyywyyawayww","ayggwyyyaowww","awllwyawwoyww","ayyawyyaaww  ","aa   aa      "],
	"tools":[
		"      wws    ","     wwwws   ","    swwwwss  ","     swwssss ","      ssbswww","     ayb  sws",
		"    ayb    s ","   ayb       ","  ayb        "," ayb         ","aob          ","bb           "],
	"pack":[
		"   aaa   ","  akkka  "," aaaaaaa ","ayyyyyyya","aoooooooa","abbbybbba","aooowoooa","aobbbbboa","aoyyyyyoa","aoooo ooa"," bbbbbbb "],
	"sun":["   y   "," y   y ","  yyy  ","yywwyyy","  yyy  "," y   y ","   y   "],
	"moon":["  www  "," ww    ","ww    w","ww     ","ww    w"," wwwww ","  www  "]
}

static func glyph(canvas: CanvasItem, name: String, center: Vector2, scale := 2) -> void:
	var pattern: Array = GLYPHS[name]
	var start := (center-Vector2(pattern[0].length(),pattern.size())*scale/2).round()
	for row in pattern.size():
		for col in pattern[row].length():
			var pixel: String = pattern[row][col]
			if pixel!=" ":
				canvas.draw_rect(Rect2(start+Vector2(col,row)*scale,Vector2.ONE*scale),Color(COLORS[pixel]))

static var controls := RegEx.create_from_string("(?i:left[- ]click|right[- ]click|click|scroll|wheel)|\\b(?:Space|Esc|Enter|Shift|Ctrl|Del|Tab|F[0-9]+|[ECFXQRVJLMY]|[1-8](?=  •))\\b")

static func has_input(value: String) -> bool:
	return controls.search(value)!=null

# Keep the original hint strings for bindings and guide logic.
static func prompt(canvas: CanvasItem,center: Vector2,value: String,tint := CREAM,height := 14) -> void:
	var font := ThemeDB.fallback_font
	var words := value.replace("Press ","").replace("press ","").replace("Shift-click","Shift + Click").replace("Left-click","Click").replace("left-click","Click")
	var cursor := 0
	var parts := []
	var total := 0.0
	for token in controls.search_all(words):
		var left := words.substr(cursor,token.get_start()-cursor)
		var key := token.get_string()
		var mouse := key.to_lower().contains("click") or key.to_lower() in ["scroll","wheel"]
		var width := 21.0 if mouse else maxf(22,font.get_string_size(key,0,-1,12).x+12)
		var span := font.get_string_size(left,0,-1,height).x
		parts.append([left,span,key,width,mouse])
		total += width+span
		cursor = token.get_end()
	var tail := words.substr(cursor)
	var end := font.get_string_size(tail,0,-1,height).x
	var x := center.x-(total+end)*0.5
	var press := int(fmod(Time.get_ticks_msec()*0.001,1.75)>1.49)
	for part in parts:
		label(canvas,Vector2(x+part[1]*0.5,center.y),part[0],tint,height)
		x += part[1]
		var p := Vector2(x+part[3]*0.5,center.y).round()
		if part[4]:
			mouse_icon(canvas,p,part[2],press)
		else:
			var box := Rect2(p-Vector2(part[3]/2-2,10),Vector2(part[3]-4,20))
			canvas.draw_rect(box.grow(1),INK)
			canvas.draw_rect(box,BRASS)
			box.position.y += press*2
			box.size.y -= 3
			canvas.draw_rect(box,CREAM)
			canvas.draw_string(font,box.position+Vector2(0,13),part[2],HORIZONTAL_ALIGNMENT_CENTER,box.size.x,12,INK)
		x += part[3]
	label(canvas,Vector2(x+end/2,center.y),tail,tint,height)

static func mouse_icon(canvas: CanvasItem,p: Vector2,key: String,press: int) -> void:
	panel(canvas,Rect2(p-Vector2(8,11),Vector2(16,22)),7,INK)
	var tint := CREAM if press else BRASS
	var button := key.to_lower()
	if button in ["scroll","wheel"]:
		canvas.draw_rect(Rect2(p+Vector2(-2,-8+press*2),Vector2(4,5)),tint)
	else:
		# Follow the shell's outside curve all the way to the center seam.
		var right := button.begins_with("right")
		var cap := StyleBoxFlat.new()
		cap.bg_color = tint
		cap.corner_radius_top_left = 0 if right else 7
		cap.corner_radius_top_right = 7 if right else 0
		canvas.draw_style_box(cap,Rect2(p+Vector2(0 if right else -8,-11),Vector2(8,11)))
		canvas.draw_rect(Rect2(p+Vector2(-0.5,-11),Vector2(1,11)),INK)
	canvas.draw_rect(Rect2(p+Vector2(-8,-0.5),Vector2(16,1)),BRASS)

static func label(canvas: CanvasItem,center: Vector2,value: String,tint := CREAM,height := 14) -> void:
	var font := ThemeDB.fallback_font
	var length := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,height).x
	var base := (center+Vector2(-length/2,height*0.35)).round()
	canvas.draw_string_outline(font,base,value,HORIZONTAL_ALIGNMENT_LEFT,-1,height,5,INK)
	canvas.draw_string(font,base,value,HORIZONTAL_ALIGNMENT_LEFT,-1,height,tint)

static func paragraph(canvas: CanvasItem,center: Vector2,value: String,width: int,px := 13) -> void:
	var line := ""
	for word in value.split(" "):
		var next := word if line.is_empty() else line+" "+word
		if ThemeDB.fallback_font.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
			label(canvas,center,line,CREAM,px)
			center.y += px+3
			line = word
		else:
			line = next
	label(canvas,center,line,CREAM,px)

static func rim(canvas: CanvasItem,p: Vector2,r: float,bright := false) -> void:
	canvas.draw_circle(p+Vector2(0,3),r+1,SHADOW)
	canvas.draw_circle(p,r,INK)
	canvas.draw_circle(p,r-2,CREAM if bright else BRASS)
	canvas.draw_arc(p,r-3,PI,TAU,40,CREAM,1.5,true)
	canvas.draw_circle(p,r-4,PANEL)

static func gauge(canvas: CanvasItem,p: Vector2,r: float,icon: String,fraction: float,tint: Color) -> void:
	rim(canvas,p,r)
	var width := 4 if r<20 else 6
	var track := r-5-width*0.5
	canvas.draw_circle(p,track+width*0.5,Color("634334"))
	if fraction>0:
		canvas.draw_arc(p,track,-PI/2,TAU*clampf(fraction,0,1)-PI/2,72,tint,width,true)
	canvas.draw_circle(p,track-width*0.5,PANEL)
	glyph(canvas,icon,p if r<20 else p-Vector2(0,6),1 if r<20 else 2)

static func panel(canvas: CanvasItem,rect: Rect2,radius := 13,fill := PANEL) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.border_color = BRASS
	style.set_border_width_all(2)
	style.shadow_size = 3
	style.shadow_offset = Vector2(0,2)
	style.shadow_color = SHADOW
	canvas.draw_style_box(style,rect)
