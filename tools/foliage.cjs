// Run with Node from any directory. Use --trees to regenerate only trees.
// One source pixel covers two world units across all habitats.
const treeSize=88
process.chdir(require('path').resolve(__dirname,'..'))
const fs=require('fs'),z=require('zlib')
fs.mkdirSync('assets',{recursive:true})
let seed=345,w,h,b
const rand=()=> (seed=seed*16807%2147483647)/2147483647,r=n=>Math.floor(rand()*n)
function start(x,y){w=x;h=y;b=Buffer.alloc((w*4+1)*h)}
// Repaint only opaque pixels. Never cover the red fruit or change the silhouette.
function habitatVariants(name){
 const base=Buffer.from(b)
 const stone=name.startsWith('stone'), grass=name==='bramble'
 const palette=stone?'49372c 362c2b 55483f 796650 99846a b89f7d dac69d c7ae88 8b755f':
   grass?'2b2715 40391b 625e29 858b35 b4ba55 e4df85':'233113 192012 273719 3e5224 596f30 829542 acb952 657c32 455f2b b5c458 647934'
 const ramps={
  frost:stone?'29364f 35425b 455e7b 607d9b 82a4bd b2d8e3 e1f6fa f3ffff 728fbb':
   grass?'26384b 3e5964 557b83 71a1ac b4dee0 f1ffff':'233648 1d2e44 324855 416968 598d86 88b6a4 bee2d4 70a194 517369 bde0d9 709482',
  cinder:stone?'38202a 421f25 532631 693236 8d4540 b65a3c d88947 f7a44a a5442b':
   grass?'471e29 75302b 9c3e25 c5592c eb8e37 ffda6d':'361929 462132 572637 733035 994431 b9622c f89f42 9d412b 612332 f6ab48 9e462e',
  marsh:stone?'23312f 263935 364736 4f5941 6e7751 93a252 b2bb65 cccc79 768d4e':
   grass?'182e27 244938 366353 53834a 96b85d d1dc84':'162922 162820 193d30 24553e 327356 559357 90b958 578e50 395e40 bad365 508746'
 }
 for(const [zone,colors] of Object.entries(ramps)){
  b=Buffer.from(base)
  const tint=colors.split(' '),map=new Map(palette.split(' ').map((k,i)=>[parseInt(k,16),tint[i]]))
  for(let x=0;x<w;x++){
   let top=-1
   for(let y=0;y<h;y++){
    const p=y*(w*4+1)+1+x*4
    if(!base[p+3])continue
    if(top<0)top=y
    const color=map.get(base.readUIntBE(p,3))
    if(!color){
     if(zone==='cinder' && name==='berry_bush'){
      const fruit={0x501e2a:0x421228,0xc53336:0xff3d44,0xff9656:0xffec8b}
      const paint=fruit[base.readUIntBE(p,3)]
      if(paint)b.writeUIntBE(paint,p,3)
     }
     continue
    }
    const depth=y-top
    let c=color
    if(zone==='frost'&&depth>0&&color!=='29364f'&&color!=='26384b'&&color!=='233648'){
     const cap=grass?2:3+Math.round(Math.sin(x*.52)*1.4+Math.cos(x*.84))
     if(depth<=cap)c=depth===cap?'a2c6dd':'eefbff'
    }else if(zone==='marsh'&&stone&&depth>0&&depth<3+2*Math.sin(x*.61)){
     c=depth===1?'afbe59':'748432'
    }else if(zone==='cinder'&&stone&&depth>4&&depth<13&&x===14+Math.floor(depth*.45)+Math.round(Math.sin(depth))){
     c=depth<10?'ffab44':'f06b26'
    }else if(zone==='marsh'&&grass&&depth===2&&x%5===0)c='efb758'
    b.writeUIntBE(parseInt(c,16),p,3)
   }
  }
  save(zone+'_'+name)
 }
 b=base
}
function save(name){
 const outline=require('./contour.cjs')
 if(/^(crown|fir|swamp|cinder)/.test(name)){
  const foliage=[0x30391b,0x182a20,0x25334d,0x411c23][region]
  const trunk=new Set(B.map(c=>parseInt(c,16)))
  outline(b,w,h,color=>trunk.has(color)?parseInt(B[0],16):foliage)
 }else if(name.startsWith('stone')){
  outline(b,w,h,()=>0x49372c)
 }else if(name==='berry_bush'){
  outline(b,w,h,()=>name==='berry_bush'?0x233113:0x353618)
 }else if(/^(crag|ledge)/.test(name)){
  const zone=Number(name.at(-3))
  outline(b,w,h,()=>[0x372f22,0x332f41,0x401e24,0x433126][zone])
  // Add the translucent contact patch after inking to keep it borderless.
  const radius=name.startsWith('ledge')?24:30
  for(let y=0;y<h;y++)for(let x=0;x<w;x++){
   const p=y*(4*w+1)+1+4*x
   if(!b[p+3] && ((x-31)/radius)**2+((y-54)/11)**2<=1)
    b.writeUInt32BE(0x35242451,p)
  }
 }
 if(/^(stone[0-2]|bramble|berry_bush)$/.test(name))habitatVariants(name)
 const u=n=>{let a=Buffer.alloc(4);a.writeUInt32BE(n);return a}
 const chunk=(s,d)=>{let a=Buffer.concat([Buffer.from(s),d]);return Buffer.concat([u(d.length),a,u(z.crc32(a))])}
 fs.writeFileSync('assets/'+name+'.png',Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',Buffer.concat([u(w),u(h),Buffer.from([8,6,0,0,0])])),chunk('IDAT',z.deflateSync(b)),chunk('IEND',Buffer.alloc(0))]))
}
function rect(x,y,a,d,c,t=1){
 x=Math.round(x);y=Math.round(y)
 let v=parseInt(c,16)
 for(let j=Math.max(0,y);j<Math.min(h,y+d);j++)for(let i=Math.max(0,x);i<Math.min(w,x+a);i++){
 let k=(4*w+1)*j+i*4+1
 for(let l=0;l<3;l++)b[k+l]=Math.round(b[k+l]*(1-t)+((v>>(16-l*8))&255)*t)
 b[k+3]=255
 }}
function oval(x,y,a,d,c,t=1){
 const rx=a,ry=d
 for(let j=-Math.floor(ry);j<=ry;j++){
  const q=Math.round(rx*Math.sqrt(1-(j/ry)**2))
  rect(Math.round(x)-q,Math.round(y)+j,2*q+1,1,c,t)
 }
}
function line(x,y,X,Y,c,n=1){let d=Math.max(1,Math.abs(X-x),Math.abs(Y-y));for(let j=0;j<=d;j++)rect(x+(X-x)*j/d,y+(Y-y)*j/d,n,n,c)}

// Rebuild the harvestable silhouettes independently of terrain and world seeds.
// Ramps progress from the outer contour to the upper-left sunlight.
const ramps=[
 ['202419 303925 45502d 606c38 849046 a7ab57 cac969','23271b 343a21 4b5428 697539 939944 bdc15b e3d675'],
 ['15241e 20362b 304c34 4b673a 70853d a3ac4e cfd270','20251c 343c21 515c29 738039 9aab49 c6c961 e5dc81'],
 ['252739 354052 456371 648696 97bacd c7e2ea f5f9ee','282b39 3a4659 536779 7e96aa a4bfce d6e4ed fffaf1'],
 ['321c23 4a2224 722c24 a44227 d56329 f8983e ffce60','2e1d23 492529 703336 974037 bc5733 e78037 ffc45a']
]
const bark=['2c1a19 4b2921 703c2c 915136 b87347','241e1b 402c23 64402c 885636 ae7945','251f2a 42303a 644448 876059 ae8473','231b24 37202a 543037 794039 a85835']
let L,B,region
function palette(i,v){
 region=i; L=ramps[i][v%2].split(' '); B=bark[i].split(' ')
}
function stroke(points,color,width=1){
 for(let j=1;j<points.length;j++)line(...points[j-1],...points[j],color,width)
}
// Compact overlapping leaf fans. Each mass has a stepped contour, a skirt of
// shaded leaves and small groups of lit tips, with gaps between branches.
function cluster(x,y,a,d,light,hang=false){
 const leaves=[]
 for(let i=0;i<14;i++){
  const t=i*Math.PI/7, scale=.55+rand()*.45
  leaves.push([Math.round(x+Math.cos(t)*a*scale),Math.round(y+Math.sin(t)*d*scale),2+r(3),2+r(2)])
 }
 for(let i=0;i<a*d/7;i++) {
  const t=rand()*Math.PI*2, k=Math.sqrt(rand())
  leaves.push([Math.round(x+Math.cos(t)*a*k),Math.round(y+Math.sin(t)*d*k),1+r(3),1+r(2)])
 }
 leaves.push([x,y,Math.round(a*.59),Math.round(d*.55)])
 for(const [u,v,w,h] of leaves) oval(u,v,w+1,h+1,L[0])
 for(const [u,v,w,h] of leaves) oval(u,v,w,h,L[1])
 leaves.sort((m,n)=>n[1]-m[1])
 for(const [u,v,w,h] of leaves){
  let f=(y-v)/d+(x-u)/a*.35+rand()*.68
  let c=Math.min(6,Math.max(1,light+Math.floor(f*1.65)))
  if(region===2 && f>.42)c=Math.max(c,5)
  oval(u,v,w,h,L[c])
  if(w>4)continue
  if(r(3))rect(u-w,v-h,2+r(2),2,L[Math.min(c+1,6)])
  if(!r(2))rect(u+w,v,1,2,L[c-1])
  if(!r(3))rect(u-1,v+1,2,1,L[c-1])
 }
 if(region!==2)for(let j=0;j<a*d/4;j++){
  const t=rand()*Math.PI*2,k=Math.sqrt(rand())
  const u=x+Math.round(a*k*Math.cos(t)),v=y+Math.round(d*k*Math.sin(t))
  let c=Math.min(5,Math.max(1,light+Math.floor((y-v)/d+(x-u)/a+rand())))
  rect(u,v,3,2,L[c-1])
  rect(u-1,v-2,3,3,L[c])
  rect(u+1,v-1,2,2,L[c])
  if(r(2)){rect(u-1,v-2,2,1,L[c+1]);rect(u+1,v-1,1,1,L[c+1])}
 }
 if(hang)for(let j=-a;j<a;j+=3+r(5)){
  let tip=y+d-2+r(13),u=x+j
  rect(u-1,y+2,3,tip-y-1,L[0])
  rect(u,y+1,1,tip-y,L[3])
  for(let k=y+2;k<tip;k+=2+r(2))rect(u-r(2),k,2,2,L[4+r(2)])
 }
}
function limb(points,n){
 for(let i=0;i<3;i++)stroke(points,B[i],n+2-2*i)
}
function trunk(top,lean,width){
 const center=y=>44+Math.round(lean*(71-y)/(71-top)+Math.sin((71-y)*.14))
 for(let y=top;y<=71;y++){
  let w=width+(y>=68?1:0)
  let x=center(y)
  rect(x-w-1,y,2*w+3,1,B[0])
  rect(x-w,y,2*w+1,1,B[1])
  rect(x-w,y,w+1,1,B[2])
  if(y%14<11)rect(x-w,y,1,1,B[3])
  if(y%18<5)rect(x-w+2,y,1,1,B[1])
  if(y%17<10)rect(x+1,y,1,1,B[0])
 }
 rect(43-width,72,2*width+3,1,B[0])
 rect(44-width,71,2*width+1,1,B[1])
 // Preserve canopy variation independently of the old root geometry.
 for(let k=0;k<9;k++)rand()
}
function fern(x,y,size,n){
 for(let i=0;i<n;i++){
  let s=i%2?1:-1,a=s*(size*(1-i/n)*.92+r(3)),b=size*(.32+.95*i/n)+r(3)
  for(let j=0;j<2;j++)for(let k=0;k<=10;k++){
   let t=k/10, u=x+a*t,v=y-b*t-2*Math.sin(Math.PI*t)
   let d=Math.round(Math.sin(Math.PI*t)*size*.085)+1-j
   rect(u-d,v-d,2*d+1,2*d+1,j?L[2+i%3]:L[0])
   if(j && k>2)rect(u-1,v-1,1,1,L[4+i%2])
  }
 }
}
function frond(x,y,a,b){
 for(let pass=0;pass<2;pass++)for(let j=0;j<=Math.abs(a);j++){
  const t=j/Math.abs(a),u=x+j*Math.sign(a),v=Math.round(y+b*t-11*Math.sin(t*Math.PI))
  const d=Math.max(0,Math.round(11*Math.sin(t*Math.PI))-(j%5===2?4:0))
  if(!pass)rect(u-1,v-1,3,d+4,L[0])
  else{
   rect(u,v,1,d+2,L[2+(j%5>1?1:0)])
   rect(u,v,1,1+Math.round(d*.65),L[4+(j%5>2?1:0)])
   if(j%4)rect(u,v,1,2,L[6])
  }
 }
}
function tree(i,v){
 start(treeSize,treeSize);palette(i,v)
 let lean=r(7)-3, x=44+lean
 const palm=i===1 && v%3===1
 const pine=i===2 && v!==3
 const tall=v%3===0?6:0
 if(!pine&&!palm)x+=v%2?4:-4
 if(!palm&&!pine)cluster(44,31+tall,23,10,1)
 // Keep the original canopy seeds when omitting root plants (two rolls per leaf).
 if(v%3!==1)for(let k=0;k<14;k++)rand()
 trunk(16,lean,palm?3:4)
 if(palm){
  for(const [a,b] of [[-13,-8],[16,-7],[-32,4],[32,6],[-23,22],[20,25]])frond(x,22,a,b)
 }else if(pine){
  for(let k=3;k>=0;k--){
   let y=13+k*11,a=6+6*k
   for(let s of [-1,1])cluster(x+s*Math.round(a*.58),y+5,Math.round(a*.54)+1,5,2)
   cluster(x,y,Math.round(a*.7),6,3)
  }
 }else{
  const drop=i===1, spread=i===3?3:0
  for(let s of [-1,1]){
   let a=44+s*(17+r(7)+spread), y=32+r(12)+tall-spread*3
   limb([[42,y+12],[a-s*6,y+6],[a,y-5]],3)
   cluster(a,y,11,6,2,drop)
   if(v%2===0)cluster(a-s*8,y-7,10,5,3,drop)
  }
  cluster(x-12,18+tall+r(8),13,7,3,drop)
  cluster(x+12,17+tall+r(8),12,8,2,drop)
  cluster(x+3,24+tall,12,6,2,drop)
  cluster(x-2,13+tall,11+r(5),7,3,drop)
 }
 if(v%2)for(let k=0;k<14;k++)rand()
 if(v%3===2)for(let k=0;k<10;k++)rand()
}
for(let i=0;i<4;i++)for(let v=0;v<6;v++){
 tree(i,v)
 save(['crown','swamp','fir','cinder'][i]+v)
}

if(process.argv.includes('--trees'))process.exit(0)

// Interlocking leaf lobes with a continuous highlight across the top.
function stamp(rows,inks){
 start(32,26)
 rows.forEach((row,y)=>[...row].forEach((c,x)=>{
  if(c!=='.')rect(x,y,1,1,inks[Number(c)])
 }))
}
stamp([
'............0000..00',
'..........00444400440',
'.........04444444444400',
'........0344444444444440',
'.......033344444444444440',
'......0343444444444444340',
'......03444444444444433340',
'.....023444444444434443330',
'.....0233444444444333433220',
'....00223344434444433332220',
'...0440003333334333333321120',
'..04444440033333332233221120',
'.03444444440022332221121110',
'.03444444444300221111111100',
'023444444443334000110011000',
'0233444444444332230044003430',
'0233344434433322233434443330',
'0123333333332221233333332220',
'.012233233222211122322322110',
'.01122221122111011121121110',
'..011111111110001111110110',
'...000110011000.001100.00',
'......00..00......00'
],['192012','273719','3e5224','596f30','829542'])
for(const [x,y] of [[11,6],[21,8],[5,15],[12,18],[22,15]]){
 rect(x-2,y-3,3,1,'b5c458')
 rect(x-3,y-2,2,1,'647934')
 rect(x+1,y-3,2,1,'455f2b')
 for(let j=0;j<(x<12?2:1);j++){
  oval(x+j*3,y+j,2,2,'501e2a')
  rect(x-1+j*3,y-1+j,3,3,'c53336')
  rect(x-1+j*3,y-1+j,2,1,'ff9656')
 }
}
for(const [x,y] of [[14,3],[9,9],[19,13],[5,12],[16,16],[21,5]]){
 rect(x,y,2,1,'acb952');rect(x+2,y+1,1,1,'657c32')
}
save('berry_bush')
stamp([
'..................00',
'............00...0540',
'...........0540..0430...00',
'......00...0430.05430..0540',
'.....0540..0430.04320.05430',
'.....04330.043204320.05430',
'......0433004320432054300',
'...00.04333023203204330..00',
'..05400023302320324320..0540',
'..0433400232022024320005430',
'...04334002300204320054330',
'....023340020543320043330',
'..00.0023300543320043200',
'.054000023043320004320.00',
'..04334002043205403200540',
'...023340204320430205430',
'....0023300320243204330',
'......0232032023204320',
'.......01203202320320',
'.......01202202202210',
'........010210210210',
'........001210210110',
'..........000110000',
'.............00'
],['2b2715','40391b','625e29','858b35','b4ba55','e4df85'])
save('bramble')
function rock(x,y,a,d){
 const pal='362c2b 55483f 796650 99846a b89f7d dac69d'.split(' ')
 let lean=rand()*.5-.25
 let tilt=rand()*.5-.25
 // Inverse-map the tilted facets. Rounding two forward shears left holes.
 for(let py=0;py<h;py++)for(let px=0;px<w;px++){
  const j=(py-y-tilt*(px-x))/(1-lean*tilt)
  const k=px-x-lean*j
  const t=j/d,q=k/a,edge=Math.min(1,1.36+.84*t,1.47-t*.7)
  if(Math.abs(j)>d+.5||Math.abs(k)>a*edge+.5)continue
  let c=t>.76-q*.15?1:q>.51+t*.21?2:t<-.22-q*.18?5:q<-.3+t*.36?4:3
  if(Math.abs(j)>d-.5||Math.abs(k)>a*edge-.5)c=0
  else if(t>.5&&q>.28)c=1
  else if(t>-.25&&Math.abs(q-.18+t*.4)<.05)c=2
  rect(px,py,1,1,pal[c])
 }
}
for(let v=0;v<3;v++){
 start(36,30)
 rock(16+v*2,14,13,9+v)
 rock(v===1?27:8,20,6,4)
 rock(v===1?5:29,22,4,3)
 for(const [x,y] of [[11,11],[14,10],[19,14],[9,20],[25,21]]){rect(x,y,2,1,'c7ae88');rect(x+2,y+1,1,1,'8b755f')}
 save('stone'+v)
}

require('./crags.cjs')({start,save,rect,line,oval})
