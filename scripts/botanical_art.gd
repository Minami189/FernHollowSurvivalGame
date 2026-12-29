extends RefCounted

# Each glyph is a single pixel. The enclosing ink follows the local material.
const RAMPS := {
	"KJH": ["263534","3e5546","748456","c1bd7b"],
	"VUT": ["373853","64708f","afc7e0","f6faff"],
	"gvli": ["274331","3d6842","69a34a","acd755","e4f58a"],
	"bowy": ["67342e","985033","dc762f","ffb63e","ffe97a"],
	"rpfs": ["6c203a","ac2446","e23d4b","ff7670","ffbd98"],
	"dkct": ["263d59","305476","488dac","75d8da","c6ffeb"],
	"amuh": ["3f294e","5c426b","8364a1","bb96df","e6d6fd"],
	"nzej": ["442536","634036","906047","c98a59","f3c88b"],
	"W": ["a47854","fffad4"],
	"X": ["351f31","351f31"]
}
const LEAVES := """
.ll....lv....il
.vil...lv..ilv
..vll..vg.llvg
...gvvlvvlvg
.....ggvgg"""
const SHAPES := {
"gumbo": """
...............j..j...
...............Wj.y...
..........vl...Wj.y...
......joe.v...jWyoy...
.....jWWeezzeeeywob...
....jyyyezblgzbwwob...
...noyyznzgeejjjyozn..
..eozzzjjjebjWWjjjwb..
..oyejjWyozzjoyyjjwo..
..wWjoowbbvnzboyyywbo.
.ewyozbbzvlzpezeoowjo.
.eowbzjjjznbzznbbewWy.
..zobzyWjozewyoznbjWy.
..zpeoyyybzoWjobvebyw.
...zzzzbnvzowobzvzzb..
.....nzzgebzzzezzn....
.......nzznzznn.......
""",
"afritada": """
..........yyyw......
.....li..yWWywo.....
.....vpf.wwwwwo.....
..yy.prrbowwwob.yl..
.jWWyorrpboobbojyyo.
.owyyboowyyorpoyywo.
.ooworowyyywfpbwwor.
..rblgowwwoopbjbor..
..owwrrboorrbjWjol..
.wjywoyyyywoyjjwovr.
.owywoowwyywjwoorro.
..booobowwwwobplgyw.
..rrllroooobrrrowwo.
...rvoobyjyyblrooo..
....rppbwwwobvrrr...
......bbroobbb......
""",
"glazed_boar": """
............vll....
.......eeooe.lv.ll.
.....eywobowwoevg..
...eyooobowyyobrfp.
..owobbroobbopprar.
.owboooyobbwobrrab.
.bywooobowojwobboz.
.bobboowooobbboonz.
.ewoorbbwoobrrozbn.
.oyjyyrobbowobozn..
..oysfjywrojwoznn..
..bjsfssjjwowzbn...
...zpfpssjyzobn....
....zppffjzozn.....
......zzjzzn.......
""",
"stew": """
...........ii.......
......eez..vll......
....oyyezwwvgezz....
...oyWyoowogvzjjz...
..eoyyozeoblvzejzo..
..jeozjjbzglzzbowwo.
.zeezeyezblveoboywo.
.zwobbezzvgliwoobzz.
.eoyzzooyvgzvobzjjz.
.zbozoyjygozzzeejej.
.zjyeoyywgoeowobezn.
..bezbooezzbywzooww.
..zowweezjjbozoyyww.
...bwobeoyjebzowwon.
....zzjzboboooezz...
......nnzzzzzbn.....
""",
"mash": """
...........iv.......
......il..ilv...li..
.....vilv.llg.lllv..
......gvvvgvglvg....
........affrapra....
......afssfrfsfpr...
....li.fppprppraaf..
....vlpraaafsafpfpr.
...rfrpfsfpfppsrprr.
..rspaspffrrafpaavl.
.ippparfarpfaaprglg.
.lvrapprappparaavg..
..gvaraararrragvg...
...glvggaaggvvlv....
......gvllvggg......
""",
"patties": """
.............ilv....
.........i..llv.ll..
......yyyllyvvvllg..
.....wWywwlyjyyoo...
....wywoywwwowyywo..
....ooooowooowowob..
....bwoooooobbbob...
...yjywyywyybbbo....
..yWWyyowwywwwo.....
.wywvwwyowyowwwv....
.oywwoywlowwwwoo....
.ooowwowowoyowob....
..bowooooooobbb.....
...bbobobbobb.......
""",
"janzel": """
..............WW....
............jWWj....
.....WW.....jW......
.....jjW..ywwwwo....
.......jywyyjywwo...
.....wywjwWyywwwo...
....wyWyowyywwwo....
...owyywoywwwob.....
...owwwoobboooyy....
..vboooojyywwywwwo..
.ilvgbboyWWywyywwo..
..vlvgooyyywwwooojjW
...gllvbwoooobb..jWW
......ggbbb.........
""",
"friendslee": """
.............jj.....
.........jj..WWj....
.....jj..WW..jj.....
.....WWj.jj.oywo....
.....jjjowoooywo....
....bywowwoooobo....
...boyjoobobowobo...
..bowwoooowwyooob...
.ojwoobowwjwoobbb...
.owobowwywooobopbo..
.bobowwooobboofprz..
.boowobboooofsspb...
..owooboofsspppb....
..bpppssssppprr.....
...arpppppraa.......
.....aaara..........
""",
"ally_witch": """
            uu
           umh
          uumm
         ummmm
        ummmma
       ummuumma
  y   amvvvvvvma    yy
 ywy uummmmmmmmmua ywwy
 ywyaamllammaillmaayywy
  ywaaaivaaaavvaaawywy
   oyyaaaaaaaaayywyo
     owwwy  ywwwo
       oo    oo""",
"ally_ghost": """
       cttc
      ckddkc
    cctccckcc
   ctkddddddkc
  ctkdkkkkkddk
  ckdkcXXctkdk
  ckddtprXkddk
  kddkkffkdddk
  kdddkdddddkk
 ckddkkdddkkkc
ctkkkckdkkdkt
 cc  ckct kk
     ct  yyc
    c    ow""",
"volcano": """
                 nnzznnn
              nzzzeeezzzznn
            nzeeobbbbbbooeznn
           nezbbowyyyywwobbzzn
          nzbowyyWWWWyyywwobbzn
         nzeoowyyyywwwwwwwooobzn
         nezzeeeoowwoooeeezzzznn
        nzeezzznnowobzzznnnnnXnnn
       nzeeznnnnzowobnXnnzznXXnXn
       nzeznnXnznowwobnnXnznXXnnnn
      nzeeznXnznbowywobnXXnnnXXnnnn
     nzeeznnXnznboowwobnnXnnnXXXnXnn
    nzzznnnnzznboobnowobnXXnznXXnXXnn
   nzeznnnnzznboobnnowobnnXnznXXXnXnnn
  nzeeznnXnznboobnnXnbwobnXXnnnXXnnnnn
  nzzznXXnznboobnXXXnbwobnnXXnnXXXnnXnnn
 nzznnnXnznboobnnXnnnboowobnnnnnXnnnXXXnn
nznnnXXnnnbooobnnnnXnnnbowwobnXXXnnnXXXnn
nnnXnnnnbboobnnnXXnnnXnnbowwobbnnnnnnXnnn
 nnnnnnbooonnnnnnnnnXnnnnbbowwobnnnnnnnn
   nnnnnnnnnn   nnnnnnnnnnnboobnnnnnn
        nn           nnnnnnnnnnnn""",
"icicle": """
     ccccc
   ccTTTcckk
  cTTWWTTcckk
 cTWWTTTccckkd
cTWWTTccccckkd
cTWTccTTccckkd
cTTccTTccckkkd
cTccTTccckkkdd
 cTWTccccckkd
 cTWTTcccckkd
 cTWTcccckkdd
  cTTccckkkd
  cTTccckkkd
  cTccckkkdd
   TTccckkd
   TTccckkd
   Tccckkdd
    Tcckkd
    Tcckkd
    Tcckkd
     Tckd
     Tckd
     Tckd
      Tkd
      Tkd
      Tk
       c
       c""",
"ice_shell": """
         TTTc
       TTWTTTcc
     TTWTTcccTTcc
   TTWTTccccccTTck
  TTTcccccTTccckkkk
 TTccccccTTccckkkckk
 TccccccTTccckkkcckk
 TcctccTTccckkkcckkd
 TcctcTTccckkkcckkkd
 TcccTTccckkkccckkkd
 TccTTccckkkccckkkkd
 TcTTcccckkccckkkTkd
 TcTcccckkccckkkTTkd
 TccccckkccckkkTTkkd
 TcccckkccckkkTTkkdd
 TccckkccckkkTTkkkdd
 TcckkccckkkTTkkkddd
 TckkccckkkTTkkkdddd
 TkkccckkkTTkkkddddk
 TcccccccTTkkkkkkkdd
  cTTTTTTcccccckkkd""",
"flake": """
    T
 c  T  c
  T T T
   TTT
cTTTWTTTc
   TTT
  T T T
 c  T  c
    T""",
"roast_crab": """
.w.w.....w.w
wy.ww...ww.yw
wwywo...owyww
.obbX...Xbbo
..boywwwywbo
.owyyWWWyywo
..owyyyyywo
.owwwyyywwwo
o.owwooowwo.o
..o.b...b.o""",
"cook_janzel": """
.....WWW
..WWWWWWWWW
.WWWWWWWWWWW
.WWTWWTWWTWW
..TTTTTTTTT
..WWWWWWWWW
..nnnnnnnnn
..nzejjjjzn
..nejXjjXje
..nejjjjjje
...nzeeezn
....nzzzn
...WrrprWW
..WWWrWWnWW
.WWnWWWWnWWW
.jjnWnWWnWjj
.eennnnnnnee
...TWWWWTT
...TTTTTTT
...nn..nn
..nnn..nnn""",
"cook_friendslee": """
....ffff
..pffssffp
.pffpffpppp
.rppppppprr.p
.rrzzzzzzrrpr
.nzeeeeeeznr
.nzjXjjXjzn
.nejjjjjjezn
.nzefjjfezn
.nzzeeeezzn
.nngvlllggnn
..gvvWvWvg
.gvvWWWWWvg
.gvWWeWeWWg
.jjWWeWeWjj
.eeWjjjjWee
...WWWWWW
...TTTTTT
...nn..nn
..nnn..nnn""",
"crab_meat": """
.w.w.....w.w
ww.ow...wo.ww
wwwwo...owwww
.oooK...Kooo
..bowwwwwwob
.oowyywwwwoo
..owwwwwwwo
.obooyyyooobo
o.owooooowo.o
..o.b...b.o""",
"crab": """
.ww.w.........w.ww.
.wsww.........wwsw.
..rww..K...K..wwr..
...or.wwyyyww.ro...
....rowswwwwwor....
..ww.owwwwwwwo.ww..
.w..w.orrrrro.w..w.
...w..o.....o..w...
""",
"chicken": """
         pp p
        ppppp
       WWWWWs
W W    WWWXWWow
WWWs  WWWWWWWo
 sWWWWWWWWspp
 WWWWssWWWWp
  WssWWsWWW
  sWWWWsss
    sssss
    o   o
   ww  ww""",
"boar": """
     nn nn
   nnzzzznn  n
  nzeeezzzznze
  zejjjeezzzeen
 nzeeeeeezzzzzn
nzeeezzzzznyXzz
nzzzzzzznnnzzfffs
 nzzzznnnnWzfsXfX
  nnnnnnnnWWnppp
  zn  n   zn n
  nn  n   nn n""",
"quiller": """
 W     W   W
  jw   jw  jw
  ezW  eoW ez
W  ewj zeoj zW
 ej zjzzwzzzejw
  zezzeznnzzzz
W  nnznnnaannzn
 jeznnnaayyaaann
  annnnnaaaooyyX
   aaannnnnooo
   nn n  nn n""",
"leech": """
     vvvlvv
    vlllivvvv
   vllvvvvvvvg
  vvvvgggvvpfg
  vlvggggggppgg   g
 gvvgg  gggggggggvg
 vgg       gggggWW
gg            ggggvg
                 g""",
"frost_maw": """
       ttttttt
     ttccttttccc
    ccctccccccckk
   ccckkVVVVVkkckk
  ccckkVXXXXXVkcckk
 ccckkVXXXpXXXVkkcck
 ckkckVXXpfXXXVkkckk
ckkckkVXXpfXXXVkkckkk
ckk kkdVXXpXXVdkk ckk
kdk kkkdVXXXVdkkk kdk
kd   kkkdVVVdkkk   dk
 d    kkcctcckk    d
      dkkccckkd
       dkkkkkd
        dkkkd
         dkd""",
"axolotl": """
  y          p   p
 wyW        fp   fp
oyW    p   pf  ss ff p
oy      ffpsWWWWWWsff
 wWs     ssWWWWWWWWs
  yss  pfWWXWWWWWWXWfp
   sWWWWWWWWsWWWWsWW
   ssWWWWWsWWrrrWWsfp
     ssWWWWWWWWWWs
     f sssffsssf
    sf   sf   sf""",
"sword": """
        T
       TU
      TUV
     TUV
 w  TUV
  wTUV
   wy
  nw w
 n    w
w""",
"seed_shot": """
    vlv
  vliillvvv
 vlvlvlgggg
 vggXgggggg
  zezzz  v
 zz  n
zn""",
"patch": """
  vvvv
 vliilv
viiWWilv
viWWWWlv
vilWWllv
 vlllvv
  vvv""",
"pumpkin_armor": """
 ow   wo
owwwgwwwo
woowvwoow
 owowowo
 owowowo
 bobwobo
 gggwggg""",
"chicken_meat": """
...ffff
..fssssf
.fssWWssf
.fssffsff
.fsfffpff
.fsfppppr
..fpppprr
...prrrrW
.......jWW.WW
........jWWWW
.........jWW""",
"boar_meat": """
....sssss
..ssWWssssf
.sWsfpppffsf
.ssfprrrpffsf
ssfprrsWprpss
ssffprsWprrss
.sffppprrppss
.fsfffffffssr
..fssssssssr
...rrpppprr
.....rrr""",
"pike": """
        W
       WT
      WTU
     yUU
    zw
   z
  z
 z
n""",
"tonic": """
  ez
 UTTU
  UU
 UpppU
UpfpppU
UppprrU
 UUUUU""",
"spines": """
......W
.....WW.....W
W....Wj....Wj
WW...jj...Wj
.jW..je..Wje
.jjW.je.jje
..ejjezejz
...ezwyyw
....zoobz
....wwyoz
.....znn""",
"needle": """
     W
    j
   j
  e
 z
n""",
"leech_sac": """
.....vlv
....glivg
.....vgv
...gvgggvg
..gvpppprvg
.gvpfsffprvg
.gvfsWsfprgg
.gvpfsspprgg
.ggfppprrrgg
..ggrrrrggg
...ggvgggg""",
"ichor": """
  p
 pp
 pfp
pppr
 pr""",
"frost_eye": """
....dcccd
..dctttttck
.kctcckkkcck
dctkkpXpdkkcd
ctkkpfXfrdkcc
cckdpfXfrdkck
kckddpXprdkck
dckkddXddkkcd
.dkcckkkkcck
...dkccckd
.....dcd""",
"rime": """
   t
 c tc
 tctk t
 kctkc
  kck""",
"fire_gill": """
 p   p
 pf fp
 psfspp
p ffpp
  pp""",
"spark": """
   o
  ow
 owwo
owyywo
 oooo""",
"roast_chicken": """
...oooo
..owwwwo
.owwyywwo
.owwoowoo
.owoooboo
.owobbbbn
..obbbbnn
...bnnnnW
.......jWW.WW
........jWWWW
.........jWW""",
"roast_boar": """
....wwwww
..wwyywwwwo
.wWwobbboowo
.wwobnnnboowo
wwobnnwWbnbww
wwoobnwWbnnww
.woobbbnnbbww
.owooooooowwn
..owwwwwwwwn
...nnbbbbnn
.....nnn""",
"ice_sabre": """
        t
       tc
      tck
     tck
 w  tck
  wtck
   wy
  nw w
 n    w
w""",
"flare_gun": """
    owo
  owyywwooo
 owowowbbbb
 obbXbbbbbb
  zezzz  o
 zz  n
zn""",
"ally_light_plant": """
       W
   i  yWy  i
 l  l ywy l  l
 vl  vlllv  lv
  vvlyWWWylvv
  wyyWWWWWyyw
 wyWWyywwyyWyw
 ywywobbbowwyw
 wyobXXXXXboyw
  obXWWXWWXbo
  vbXyyXyyXbv
   vgbXXXbgv
    gg   gg""",
"ally_pumpkin": """
          l
   l    lvl    l
   vl wowvoww lv
   vwwoyywoywwwv
  wywowyywowyywow
 wyywowyywowyywowo
WwyyoowwwwoowwwowW
WjwwbooooobooowwjW
 WjoXbbbbbXbboo jW
  eXXWWXXXWWXXbee
 vlvXyyXXXyyXvlv
vvgbbXXXXXXXbbgvv
  gvvg     gvvg
  gggg     gggg""",
"ally_melon": """
          iil
     vlllvv
 tt lvllvlvl
 cttlvlllvvll   g
  ckllvlllvvvl  gl
 ctklvlXllXvlv  vl
 cdkvvvXvvXvvg g v
  dkgvvvgvvgg gl v
    ggXXXXXgg vg v
    dXyyXyyXdg   v
   cdgXXXXXggnnnnlv
   d  ckkkd   vg v
      dd dd    glv
                g""",
"ally_balm": """
     fffpp
   ffrppprpf
  fpfrfffprrp
 fpprppfrprrfp
 prfpprrrppfrp
 rprrfpppffprr
 rfpprffffprpr
 prfpprrrrpprp
  prrXXXXXrrp
 v prXyXXyXrp v
 lvrpXXXXXprvl
  vllprrrpllv
    vglllgv
    gg   gg""",
"ally_loom": """
          l
      ll vl
       lvl ll
     ll vvgl
      vlvg  il
    ll  gvllv
      vvgv
        g
       lvvl
 tt   livvvl   tt
 ctt vlXXXXgv ttc
  cckgXWXXWXgkcc
   dkvvXXXXvvkd
  llvgvlilvgvll
  gg  gvllvg gg
      vvggvv
     vg    gv
    gg      gg""",
"ally_hazel": """
   j   j      j   j
   e  j       j  e
  jeee   il   eeej
    ne  vllv  en
  lv enyyWWyyne vl
   vlKJyyyyyJKvl
     KHHJJHHK
  v  JXyJJyXJ  v
 lv  KXWKKWXK  vl
 vvl  KJHHJK  lvv
 gvlvJJKnKnKJJvlg
  gvJHKJHHJKHJvg
   JHJKKJJKKJHJ
  KHJK nnnn KJHK
  KKK  n  n  KKK
      nn  nn""",
"ally_burr": """
       j    j
    e  je  ej  e
 j  je zeeez ej  j
 jzeezzejjezzeezej
  ezjezejjezejze
W  zeznennezzez  W
WjezeenXXnneeezejW
 jnezXyyyyyyXzenj
  enXXXnXXnXXXne
 jzeXWWXXXXWWXezj
    XwwXXXXwwX
    nnXXXXXXnn
   en  n  n  ne
   nn        nn""",
"ally_reed": """
 t       t       t
 tct    tWt    tct
  tct   tct   tct
   tct TUUTT tct
   cctTTTTTTTtcc
    kUTTUTUTTTk
   TUUUXUUXUUUT
  cTUUXcXXcXUUTc
 ct UTVXXXXVTU tc
 tc  UVTTTTVU  ct
  k TUUcyycUUT k
   UTU tct UTU
   UV  kck  VU
  VV   dkd   VV
        k""",
"ally_bell": """
             t
   u        th
   huk    cttkc
   ahuc  cthhhtc
 u  ahuckthhhhut
 huu auukkccckku
  ahhuuamXXyXXawwo
   amuuuamXXXma
  uhammmauhhua
 uhua  aauuca
 ua    dktkd
      ck  kc
     tc    ct""",
"ally_coal": """
          b   b
 o       ab  ob
 wo      Xabobb
 awo    XXaXXaa
  aXaaaaaXXwwXX
  aXaXaXXaXwyXXoo
   XamaXXXXXXWWb
   XaaXbaXXppp
    XXbbXXX  p
    Xa a XX
    X a  X a
   XX X XX X""",
"ally_flare": """
           W
       y  yyy  y
        yyWWWyy
 Wyy   yWWyyyWWy   yyW
   WWyyWywwywwyWyyWW
 yywwyWywooowowyWywwyy
  WyywWwoXyyXowWwyyW
 ywwyyWwoXwwXowWyywwy
   yy yWywooowyWy yy
      yyWWyyyWWyy
      y  yyWyy  y
           y""",
"light_plant": """
       y   w
    wy Wy wy ww
 ww yWWWWWWyyy
  wyWWWWWWWWWyw
 wyyWXXWWWWXXWyw
  wyWWWWWWWWWWy
 wwyWWWWXXWWWyyw
   yyWWXWWXWyy
  woyyWWXXWyyow
    owwyyyywo
       woo
       vl
        vl
        lv
        lv
       lv""" + LEAVES,
"pumpkin": """
          i
     l   il   l
      vl ll  lv
      vvlvgllvg
   wwwoowwwwoowww
  wywovwyywywovowyw
 wyyolwoywwywowvowww
 wyowvooywvwwovwowwo
 wwoowvowvlwovwoowwo
 owoovbowwvwoobvowwo
 owoXbbowvoowobXXowo
 booXXrXoooobXrXXoob
  boXXppXooXppXXoob
   bboobooooobboob
      bbboooobb""",
"melon": """
       illliiii
     llvvliiiilli
   illvllvllllvlli
  llvllivllilvvllll
  lvlillvlllllXXllv
 glvlllvvlllllXXllv
gvvvlllvlllvlllllv
gvvvlvvvllvvlllvggg
vg gvvvgvvvvgvvvvvl
lv  gvvggvvvggvvvv
 lv   ggggggggggg
  lv
   lv
    vg
     vg
      vg"""+LEAVES,
"balm": """
     ffff
  ffprrrrpf
 fpprfffsrrp
 frrfprrpfrp
 prfprffprpp
 pprrppprrfp
 rpfrrrffpr
  rppppppr
  fffssffp
  fpXsspXp
   ppsfpp
    rrrr
     vl
 ll  vg   l
 vll lv llv
  vvllvlvg
     vl
     vg
    vgvv""",
"loom": """
          i
        ili
       ilvgil
         vvg
     illilglil
       vvlgvv
   liilllvgiill
      gvvlgvvg
        vlv
    iliilvgilill
  illvvvlvgvvvlil
      ggvlgvg
        vlv
    lilliilgillill
 illlvvvvvgvvvlvvl
lvvgg  glvg  ggvvlv
       lv
      lv
     vg""",
"hazel": """
        e
       je
      eeez
     eezzez
    eeezzzzee
  eezznnnnnzzze
 zznnowywywoonnz
   ywyywwywww
  wwowyXwwXyoww
 ww  owyyywo  ww
     bowwwob
    nnnnbnnnn
   n   ez    n
       ze
       ez
       ze
      lze
     llzlv
    vgnggvl""",
"burr": """
      e   z
  j  ze  ez  e
  eezejeeezez
   zjejejeezz  j
 jezeeezeeezeze
   eXXeeeXXzez
 ezeXXezeXXezze
  zeezeeezeez
  ezieezzzezez
 e  zezezez  e
   ez  ez ze
   z    e  z""",
"reed": """
    t
   tWt
   tWWt
   ctWWt
   ctWWt
   cttWtc
   kctWtc
   wccctyw
  yXyywwXy
   wkctcw
     kcttc
     kctWt
      kctt
      kccc
       kk
        vl
        vl
         vg
        lvl
      llvgvv""",
"bell": """
       lllv
     ll    vg
    lv      v
   lv      ttt
  lv      tWttc
  vg     tWtctck
 lv      tttctck
 vg      ttcXXtk
 vg     tWtccXtk
 vg    tWtcccctck
 lv   tttcctttctck
  lv tc  tctkk  tck
  gv    tck yk
   vl   tk  w
   gv
  l vl  ll
  vllvlvv
    ggg""",
"coal": """
        y
     w  w   o
     ow o  wo
  a  aooyo oa
  maamooooama
   muamwwamum
   amaaooamam
  aXXwwaowXXma
  amoooooowama
   aamoowwama
  zznaaooaannz
 ze  zennezn ez
 z  ez n ze   z
   zz     ez""",
"flare": """
        W
       Wy
       yWw
   w  yWWw  w
   wy yWWy yw
   owyWWWWywo
 w owyWyyWywo w
 owowyWXXWywowo
  owwyWyyWywwo
    owyyyywo
     bowwob
      zeyz
     lzewzl
    llzewzll
  ilvlzewzvlil
   vglzewzlgv
     gzewzg
    llzewzll
   vvgzzzzgvv""",
"grass": """
      l
  i  il  l
  l  ll ll
  vl vl lv  l
l llvlvllv il
 vlvllvlvlvv
  gvvggvvgg""",
"stag": """
                         v   l
                     l   gv vl    i
                  g   v ggvvg v l
               l gv lgvgvlvlg gv
              glvggvvgvvvgvgvvgvgl
           llvlgvgllllvgvggvggggggv
         ggvvgvvlvggvgvgggvvgvgngggg
         gvgHHHHggggnnggnggggnggnnnng
       ggHHHHHHHJJJgnnnnJHHHJJgnngvvgg
     gggHHHHHJJJJJJJggnJHHHHHHJggnnnggg
    gHHHHHJJJHHHHHJJJJJHHHHHHHHJggnnnnngg
   gHHHHJJJJJHHHHJJJJJJHHHHHHHJJJggnnnngggg
  gHHJJJJJgggJJJJJJJKKJJHHHJJJJJJgggnggg  gg
 gHJJJggggggggJJJKKKKKJJJJJJJJKKKgggnnggg  g
 gJJggggXXyyXggJJKKKKKJJJJJKKKKKKKgggnng  gg
 gJggXXXgXyXXgggKKKKKJJJJJKKKKKKKgggnnng  g
 ggXXWWXXggggggKKKKKKJJJJKKKKKggggnnnnggg g
 gXXWWWWXXggggKKKKKggJJJJKKKKgggnnJJJgggg gg
  KKgXXWWXXKKKKKKgggJJJJJKKKgggnnJJJKKggggg
  KJJggXXXKKKKKggggJJJJJKKKggnnnJJJKKgg  gg
  gKJJggggKKKgggggJJJJJKKKKggnnnJJKKggg   g
   gKKKKKKgggggggJJJJJKKKgggggggKKKKggg   g
    gggJJJKggggggJJJJKKKgggggg  gKKKKgg   g
      gJJKgg    gJJJKKKg         gJJKKgg
     gJJKgg    gJJJKKKg          ggJKKKgg
   ggJJKKg    gJJJKKKgg         ggJJKKKKg
  gJgJgKKg   gJJJJKKKKgg        gJgJgKKgKg
  W W W     gJgJJgKKgKKg        W W W  W
            W W  W  W""",
"queen": """
                  T   T
              T  TT TTT  T
          TTTTTTTTTTTTTTTT
       TTTTTTTTTTTTTTTTTTTT T
      TTTTTTTTTTTTTTTTTTTTTTT
    TTTTTTTTUTTTTTTTTTTTTTTTT
  XXTTTTTTTUUUTTTTTUTTTTTTTTTT
 XXXXTTTUUUXXcXUTTTUUTTTTTTTTTT
 XXUUUUUUUUXXXXUUTUUUUTTTTTUTTT
  XWWWWWWWWXUUUUUUUUUUTTTTTUUTTT
   XWXXXXWXrXUUUUVUUUUUTTTTUUUTTT
    XXrrXXrrXUUUVVUUUUUUTTTUUUUTTT
     XrrrXrrXUUVVVUUTTTTTUUUUTTTTTT
     XsrrrXXUUUVVVUTTTTTTTUUUTTTTTTT               T
    XWWWXXUUUTUUVUTTTTTTTTTUUTTTTTTTT             TT
    UUUUUUUTTTUVUUTTTTTTTTTTUUUUUTTTT            TTT
     VVVVUTTTUUVUUTTTTTUTTTTUUUUUUTTTT          TTTT
        UUTTUUUVVUUTTTTUUUTUUUTTTUUUTT         TTTTU
       UUTUUUUVVVUUTTTUUUUUUTTTTTTUUTTT       TTTTUU
      UTTUUUVVVVVUUUTTUUUVUTTTTTTTUUUTTT    TTTTTUU
    UTTTUUUVVVVVVVUUTTUUUVUTTTTTTTUUUTTTTTTTTTTTUU
   UTTTUUUVVVVVVVVUUTTTUUVUUTTTTTUUUUVUUTTTTTTTUU
  UTTUUUVV  VVVVVVUUTTTTUVVUUTTTUUUUVVVUUUUUUUU
 UTTUUUV     VVVVVVUTTTTUVVVUUUUUUVV VVVVVVVV
 UUUUVV         VVVUUTTTUVVVVUUUUVV
 UXUXUV          VVUUUTTUUVVVVUUUV
 X X X            VUUUTTUUUV  UUUUV
 X   X             UUTTTUUUV  VUUUVV
                  UUTTTUUUV  UUTUUUVV
                 UUTTTUUUV  UUTTTUUUVV
                UUUUUUUUV   UUUUUUUUVV
                UXUUXUUXV   UXUUXUUXV
                X   X  X    X   X  X""",
"maw": """
                                  w        o
                           o     wyw    o ow
                      o    wo  owwywo  owwwo
                      wo  owwobwyWWywbowyywo
                     owwoowywowywwwwwwywywob
                    bowywywwwwwwwoooowwwonnbb
                  nnbowwwwwooobbbzzzzbboozzznn
                 nzzboooobbbzzzzzzzzzzzzzzzznnn
                nzzeezzzeeeeezzzzzznnnzzzeeezznn
               nzeeezeeeeeezzzeennnnnnnnzzeezzznn
              nzeejjeeeezzzzzzznnboooobnnzzzzzznn
             nzeejjeeezzzznnnnnnbowyywobnnnzzznnn
             nzeeeeezzzznnnzzzznboowWwobnznnnnnnnn
            nzeeezzznnzzzzzeeeznbbowwwobnzzznnnnnn
            nzezznnzzzzzzzzzzeznnbboooobnnzzznnnnn
            nzzznnXXnnzzzzzzzzznnnnbbbnnnnzzznnnnn
            nzznXXywXnnzzzzzzznnnnnnnnnnnzzznnnXnn
            nznnXXWWXnzzzzzzznnnnzzzznnnzzznnnXXnn
W           nznznXXXnnzzzznnnznnzzznnnnnnnnnnnXXnn
Wj          nzzzzzzeeezznnnnnzzznnnnnnnnnnznnnnXnn
WWj         nzzzzzeejjjeznnnnnnzznnnnnzznnnnnnnnn
 WWj        nzezzzeeejeeznnnnnzzznnnnzznnnXnnnnnn
 WWWj       nnezzeWWWWjezznnnzzznbnnnznnnXXnnnnnn
  WWWWj      nnzWWWWWWjnnzzznznnoboXnnnnnXnXnnnnn
   WWWWWjj    WWWWWWWjnnnzzznnnnbwnXnnnnnXnzXnnnn
    WWWWWWW  WWWWWWWjnnnnzznXnnXnon XnnXnzzznnnnn
      WWWWWWWWWWWWjjnnnXnnznXnnXnn  XnnXnzeznnnnn
        jjjjjjjjjjnnnnnXnzznnnXnjnn  XnnXnzzznnnnn
               nzeezn  XnzzzznX   Xnzn  XnnXnzzznn
               nzzzzn  Xnzzzzn    Xnzn  XnnXnzzznn
            oo nzeezn  Xnoobbn    Xnon  XonXnoobbn
           owo nzzzzn  Xbowwob    Xnwb  XwbXbowwob
           owwobzezn   nbbbbbn    nbbn  nbbnbbbbbn
            boywoozn   njjnjjn    njjn  njjnnjjnjjn
             bboobn""",
}
static var cache := {}
static var silhouettes := {}

static func monochrome(color: Color) -> Color:
	var value := clampf((color.get_luminance()-0.2)*1.55,0.025,1.0)
	return Color(value,value,value,color.a)

static func sprite(id: String) -> Texture2D:
	if cache.has(id):
		return cache[id]
	var shape: String = SHAPES[id.trim_suffix("_cursed").trim_suffix("_call").trim_suffix("_asleep").trim_suffix("_blink")]
	var rows := shape.split("\n",false)
	if id=="maw_call":
		var trunk := [" owo","owwwb","owyyon"," bowob","  nzez","  nzzzn","   nzeen","    nzzznn","     nzeeznn","      nzzzzznn","        nzeeznn","          nzzzzn"]
		for i in trunk.size():
			rows[7+i] = trunk[i]+rows[7+i].substr(trunk[i].length())
		for i in range(28,rows.size()):
			rows[i] = "                      "+rows[i].substr(22)
	elif id=="stag_asleep":
		rows[14] = rows[14].replace("XXyyX","JJJKK")
		rows[15] = rows[15].replace("XyXX","XXXX")
	elif id=="stag_blink":
		rows[14] = rows[14].replace("XXyyX","JJJKK")
	elif id=="queen_asleep":
		rows[7] = rows[7].replace("XXcX","UUUU")
	elif id=="queen_blink":
		rows[7] = rows[7].replace("XXcX","UVVU")
	var width := 0
	for i in rows.size():
		width = maxi(width,rows[i].length())
	var pixels := Image.create(width+2,rows.size()+2,false,Image.FORMAT_RGBA8)
	for outline in [true,false]:
		for y in rows.size():
			for x in rows[y].length():
				var glyph := rows[y][x]
				if glyph==" " or glyph==".":
					continue
				for ramp in RAMPS:
					var index: int = ramp.find(glyph)
					if index<0:
						continue
					var colors: Array = RAMPS[ramp]
					if outline:
						for step in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
							pixels.set_pixel(x+1+step.x,y+1+step.y,Color(colors[0]))
					else:
						pixels.set_pixel(x+1,y+1,Color(colors[index+1]))
					break
	if id.ends_with("_cursed"):
		for y in pixels.get_height():
			for x in pixels.get_width():
				var ink := pixels.get_pixel(x,y)
				if ink.a>0:
					var eye := id in ["frost_maw_cursed","leech_cursed"] and ink==Color("e23d4b")
					pixels.set_pixel(x,y,Color.WHITE if eye else monochrome(ink))
	if id in ["stag","queen","maw","maw_call"]:
		var mask := BitMap.new()
		mask.create_from_image_alpha(pixels)
		silhouettes[id] = mask
	cache[id] = ImageTexture.create_from_image(pixels)
	return cache[id]

static func draw(canvas: CanvasItem,id: String,foot: Vector2,scale := Vector2(2,2),tint := Color.WHITE) -> void:
	var texture := sprite(id)
	var extent := (texture.get_size()*scale).round()
	canvas.draw_texture_rect(texture,Rect2((foot-Vector2(extent.x/2,extent.y)).round(),extent),false,tint)
