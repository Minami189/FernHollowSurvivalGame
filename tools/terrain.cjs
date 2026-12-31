// Run with Node from any directory. One texture pixel represents two world units.
process.chdir(require('path').resolve(__dirname,'../..'))
const fs=require('fs'),z=require('zlib')
fs.mkdirSync('outputs/assets',{recursive:true})
let seed=345,w,h,b
const rand=()=> (seed=seed*16807%2147483647)/2147483647,r=n=>Math.floor(rand()*n),pick=a=>a[r(a.length)]
function start(x,y){w=x;h=y;b=Buffer.alloc((w*4+1)*h)}
function save(name){
 if(process.argv.includes('--ground-only') && !name.startsWith('land_') && name!=='woodlands')return
 const u=n=>{let a=Buffer.alloc(4);a.writeUInt32BE(n);return a}
 const chunk=(s,d)=>{let a=Buffer.concat([Buffer.from(s),d]);return Buffer.concat([u(d.length),a,u(z.crc32(a))])}
 fs.writeFileSync('outputs/assets/'+name+'.png',Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',Buffer.concat([u(w),u(h),Buffer.from([8,6,0,0,0])])),chunk('IDAT',z.deflateSync(b)),chunk('IEND',Buffer.alloc(0))]))
}
function rect(x,y,a,d,c,t=1){
 x=Math.round(x);y=Math.round(y)
 let v=parseInt(c,16)
 for(let j=Math.max(0,y);j<Math.min(h,y+d);j++)for(let i=Math.max(0,x);i<Math.min(w,x+a);i++){
 let k=(4*w+1)*j+i*4+1
 for(let l=0;l<3;l++)b[k+l]=Math.round(b[k+l]*(1-t)+((v>>(16-l*8))&255)*t)
 b[k+3]=255
 }}
function oval(x,y,a,d,c,t=1){for(let j=-d;j<=d;j++){let q=Math.round(a*Math.sqrt(1-(j/d)**2));rect(x-q,y+j,q*2+1,1,c,t)}}
function line(x,y,X,Y,c,n=1){let d=Math.max(1,Math.abs(X-x),Math.abs(Y-y));for(let j=0;j<=d;j++)rect(x+(X-x)*j/d,y+(Y-y)*j/d,n,n,c)}
start(7200,7200)
const borders=JSON.parse(fs.readFileSync('outputs/.godot/divides.json'))
function axis(index,n){
 const points=borders[index],i=index===1?0:1
 return Array.from({length:n},(_,k)=>{
  const t=k*2-(i?8000:3900)
  for(let j=1;j<points.length;j++){
   const a=points[j-1],b=points[j]
   if(t<=b[i])return a[1-i]+(b[1-i]-a[1-i])*Math.max(0,(t-a[i])/(b[i]-a[i]))
  }
  return points.at(-1)[1-i]
 })
}
const mireEdge=axis(0,h),frostEdge=axis(1,w),ashEdge=axis(2,h)
// Continuous fields in world texture space, before slicing into terrain chunks.
const smooth=v=>{v=Math.min(1,Math.max(0,v));return v*v*(3-2*v)}
function field(dx,dy){
 const stride=Math.ceil(w/dx)+2
 const grid=Float32Array.from({length:stride*(Math.ceil(h/dy)+2)},()=>rand()*2-1)
 return (x,y)=>{
  const u=x/dx,v=y/dy,i=u|0,j=v|0,k=i+stride*j
  const a=smooth(u-i),d=smooth(v-j)
  return (grid[k]*(1-a)+grid[k+1]*a)*(1-d)+(grid[k+stride]*(1-a)+grid[k+stride+1]*a)*d
 }
}
const district=field(241,192), clearing=field(81,57),turf=field(31,21)
const moss=field(12,9),grain=field(4,3),moisture=field(115,91),bed=field(48,34)
const colors=[
 // grass shades, exposed ground, lip shadow, grass rim
 '798740 89954a 97a450 a7af5b b2b963 97603b a96e44 774a30 c6cd70',
 '4b5c34 586931 667735 758338 87933e 61462e 705337 463721 a4ae49',
 '9eb6be bad2de d2e3eb e4f0f3 f7fbfa 879893 9daa99 697f85 f6ffff',
 '8e523a a3653e b77944 c68a4a d29b54 654037 794537 4a302e ecaa5b'
].map(row=>row.split(' ').map(s=>[0,2,4].map(i=>parseInt(s.slice(i,i+2),16))))
// Worn side trails. Accumulate the nearest segment so overlapping bends blend.
const trails=JSON.parse(fs.readFileSync('outputs/.godot/trails.json'))
const distance=new Float32Array(w*h).fill(100)
for(const route of trails){
 for(let i=1;i<route.length;i++){
  const [x0,y0]=route[i-1], [x1,y1]=route[i]
  const dx=x1-x0,dy=y1-y0,length=Math.hypot(dx,dy)
  for(let t=0;t<=length;t+=2){
   const X=Math.round((x0+dx*t/length+3900)/2),Y=Math.round((y0+dy*t/length+8000)/2)
   for(let y=Y-43;y<=Y+43;y++)for(let x=X-43;x<=X+43;x++){
    if(x<0||x>=w||y<0||y>=h)continue
    const k=y*w+x
    const fade=Math.min(i===1?t:100,i===route.length-1?length-t:100)
    distance[k]=Math.min(distance[k],Math.hypot(x-X,y-Y)+12*Math.max(0,1-fade/85))
   }
  }
 }
}
// Preserve the original noise and decoration sequence beyond the trail shoulders.
const rawSoil=new Uint8Array(w*h),exposed=new Uint8Array(w*h)
for(let y=0;y<h;y++)for(let x=0;x<w;x++){
 const crumple=grain(x,y),d=moisture(x,y)
 const a=bed(x,y)+.55*d+.27*turf(x,y)+.14*moss(x,y)+.08*crumple
 const k=y*w+x
 rawSoil[k]=a>.74?1:0
 if(!rawSoil[k])continue
 // Paths fade out by pixel 22. Leave an uneven grass verge before the dirt lip.
 const verge=30+4*turf(x,y)+2*moss(x,y)
 exposed[k]=distance[k]>verge && a>.74+.42*(1-smooth((distance[k]-verge)/10))?1:0
}
function climate(x,y,drift){
 const X=x*2-3900,Y=y*2-8000
 const west=smooth(.5+(mireEdge[y]-X+drift)/1280)
 const ash=smooth(.5+(X-ashEdge[y]+drift)/1520)
 const cold=smooth(.5+(frostEdge[x]-Y+drift)/1610)
 return [west,cold,ash]
}
for(let y=0;y<h;y++)for(let x=0;x<w;x++){
 const k=y*w+x,idx=4*k+y+1
 const m=moss(x,y),t=turf(x,y),q=grain(x,y),c=clearing(x,y)
 const drift=190*c+65*t+18*m
 const [west,cold,ash]=climate(x,y,drift)
 const f=.54*district(x,y)+.68*c+.41*t+.18*m+.085*q+.06*rand()
 let shade=f<-.7?0:f<-.22?1:f<.29?2:f<.76?3:4
 const edgeNoise=!rawSoil[k]&&(rawSoil[k+w]||rawSoil[k+1]||rawSoil[k-1])?rand():.5
 if(exposed[k]){
  shade=exposed[k-w]&&exposed[k-w*2]&&exposed[k-1]&&exposed[k+1]?(m*.4+t>.16?6:5):7
 }else if((exposed[k+w]||exposed[k+1]||exposed[k-1])&&edgeNoise>.18)shade=8
 const meadow=colors[0][shade],swamp=colors[1][shade],snow=colors[2][shade],fire=colors[3][shade]
 for(let i=0;i<3;i++){
  const base=meadow[i]*(1-cold)+snow[i]*cold
  const ground=base*(1-west)+swamp[i]*west
  b[idx+i]=Math.round(ground*(1-ash)+fire[i]*ash)
 }
 b[idx+3]=255
}
// Group details in colonies, leaving quiet spaces for loot and moving units.
function region(x,y){
 const [west,cold,ash]=climate(x,y,190*clearing(x,y)+65*turf(x,y)+18*moss(x,y))
 return ash>.5?3:west>.5?1:cold>.5?2:0
}
const marks=[
 ['667438','c3c86b','ddab54','ffef9b'],
 ['414f28','9fa847','c4aa5a','e6dc89'],
 ['91b2c7','ffffff','78959e','f2ffff'],
 ['85462d','de9f48','e67c2b','ffce67']
]
for(let i=0;i<30000;i++){
 const u=r(w),v=r(h),zone=region(u,v),[low,high,leaf,tip]=marks[zone]
 const spread=10+r(46),n=3+r(12),flower=!r(19)
 for(let j=0;j<n;j++){
  const x=u+r(spread)-r(spread),y=v+r(spread)-r(spread)
  if(x<6||x>=w-7||y<6||y>=h-3)continue
  if(rawSoil[y*w+x]){
   rect(x,y,2+r(4),1,'422922',.32)
   rect(x+1,y-1,1+r(3),1,high,.48)
   if(zone===1 && !r(3))rect(x-4,y+1,7,1,'9ea579',.5)
   continue
  }
  if(zone===2){
   // A few blades poke through thin drifts. Keep snow glints below pickup contrast.
   if(turf(x,y)<-.15){
    for(let l=0;l<3;l++){
     const length=1+r(3)
     rect(x+l*2,y-length,1,length,leaf,.47)
     rect(x+l*2,y-length,1,1,tip,.65)
    }
   }else{
    rect(x-2,y+1,3,1,low,.17);rect(x,y,2+r(4),1,low,.27)
    rect(x+1,y-1,1+r(3),1,high,.43)
    if(!r(7))rect(x+1,y-2,1,1,high,.62)
   }
  }else if(zone===3 && r(2)){
   rect(x-1,y+1,5,1,low,.32);rect(x,y,3+r(3),2,low,.55)
   rect(x+1,y-1,2,1,leaf,.85)
  }else{
   const tint=r(3)?low:high
   // Keep highlights in small clusters with a shared root shadow.
   rect(x-1,y,7,1,low,.26)
   for(let l=0;l<3;l++){
    const rise=1+r(3)
    for(let q=0;q<=rise;q++)rect(x+l*2+(q>1?l-1:0),y-q,1,1,tint,.65)
   }
   if(flower){rect(x,y-4,4,1,leaf);rect(x+1,y-5,2,2,tip);rect(x+4,y-2,2,1,high)}
  }
 }
}
// Retain the old scattered tall grass, tinted by habitat.
for(let i=0;i<4320;i++){
 const x=r(w),y=r(h),[low,high]=marks[region(x,y)]
 if(rawSoil[y*w+x])continue
 for(let j=0;j<13;j++){
  const X=x+r(17),Y=y+r(6),d=r(7)+3,bend=r(9)-4
  line(X,Y,X+bend,Y-d,low,3);line(X+1,Y,X+bend+1,Y-d,high)
 }
}
// Stable trail/shore stream so ground edits don't reshuffle river details.
seed=1505085084

for(let y=0;y<h;y++)for(let x=0;x<w;x++){
 const d=distance[y*w+x]
 if(d>22)continue
 const v=d+2*Math.sin(x/9+y/23)+1.6*Math.sin(y/7-x/13)+rand()*3
 const dust=.75+.13*Math.cos(x/14+y/36)
 const frost=smooth((x*2-3900-mireEdge[y])/160)*smooth((frostEdge[x]-y*2+8000)/160)*smooth((ashEdge[y]-x*2+3900)/160)
 if(v<18){
  rect(x,y,1,1,v>16?'99754e':r(42)?'dda575':'ba825e',dust*smooth((18-v)/6))
  if(frost)rect(x,y,1,1,'c4bdc9',frost*.75*smooth((18-v)/6))
 }
}
// Old guardian sites. Broken flagstones mark the perimeter of the fighting space.
const rooms=JSON.parse(fs.readFileSync('outputs/.godot/rooms.json'))
require('./shore.cjs')({w,h,rect,oval,line,rand,r,pick,mireEdge,frostEdge,ashEdge})
function guardianFloor([X,Y,outline],zone){
 const cx=zone===1?320:(X+3900)/2,cy=zone===1?320:(Y+8000)/2
 const {sin,cos,atan2,hypot}=Math
 for(let y=-307;y<=(zone===1?581:307);y++)for(let x=-307;x<=307;x++){
  const a=atan2(y,x),d=hypot(x,y),rim=outline[(Math.round(a*360/Math.PI)+720)%720]/2
  const wave=sin(x/17+y/24)+cos(y/9-x/15)+.45*sin(x/5+y/7)
  const edge=(zone===1&&y>158?Math.max(rim-d,50-Math.abs(x)):rim-d)+wave*2,opacity=smooth((edge+24)/16)
  if(!opacity)continue
  let color
  if(zone===0){
   if(edge<0)continue
   color=wave>1.24?'83a86e':wave<-.97?'577e56':'70965d'
   rect(cx+x,cy+y,1,1,color,.16*smooth(edge/60))
   if(edge>6&&!r(175))rect(cx+x,cy+y,3+r(7),1,'c5dd8d',.49)
   if(edge>8&&edge<62&&!r(280)){
    oval(cx+x,cy+y+2,5,3,'254a42');oval(cx+x,cy+y,5,3,'83a647')
    rect(cx+x-3,cy+y-2,5,1,'dae388')
    if(!r(4))rect(cx+x+1,cy+y-3,3,3,'ffbec6')
   }
  }else if(zone===1){
   const facet=wave+.5*sin((x+y)/37)+.14*sin((x-2*y)/8)
   const frost=facet+.38*cos(y/7+x/21), shadow=edge+frost*4
   color=shadow<12?'111731':shadow<20?'1b2646':shadow<30?'23365c':shadow<43?'2d4971':frost<-.85?'335681':frost<.5?'406992':frost<1.54?'5084a7':'619db5'
   if(edge>25 && edge<105 && sin(.031*x+.023*y)>.71 && sin(.078*x-.019*y)>.12)color='508fa9'
   rect(cx+x,cy+y,1,1,color,opacity)
   if(edge>24)rect(cx+x,cy+y,1,1,'88effa',.29*smooth((174-d+12*wave)/135))
   if(edge>25 && !r(180))rect(cx+x,cy+y,r(4)+1,1,'f1ffff',.66)
  }else{
   const crack=sin(x/25+sin(y/24))+sin(y/16+cos(x/33))+.15*wave
   color=edge<5?'442939':edge<20?'67333a':edge<35?'81433e':wave>1?'a55b45':wave<-.95?'83403b':'924e41'
   if(edge<62 && Math.abs(crack)<.24)color=Math.abs(crack)<.085?'ffb140':'df5627'
   rect(cx+x,cy+y,1,1,color,opacity)
   if(edge>20&&!r(78))rect(cx+x,cy+y,1+r(3),1,'ffc978',.32)
  }
 }
 if(zone===0){
  const u=cx-52,v=cy-47
  for(let y=-41;y<=41;y++)for(let x=-41;x<=41;x++){
   const a=atan2(y,x),d=hypot(x,y),rim=38+1.3*cos(9*a)
   if(d>rim||Math.abs(a-.51)<.12)continue
   const rib=Math.abs(sin(a*6))*d<.95
   rect(u+x,v+y,1,1,d>rim-1?'293f37':d>rim-3?'c7df6f':rib?'b5d966':d+3*sin(a*12)>28?'619446':'80b74a')
  }
  for(let i=0;i<8;i++)oval(u-24+Math.round(5*cos(i*.785)),v-22+Math.round(4*sin(i*.785)),3,3,i%2?'ffabbb':'ffe0da')
  oval(u-24,v-22,3,2,'ffd558')
 }
 if(zone===1)for(let i=0;i<52;i++){
  const a=rand()*Math.PI*2,d=180+rand()*19
  let x=cx+cos(a)*d,y=cy+sin(a)*d
  for(let j=0;j<4;j++){
   let u=x-cos(a)*(8+r(13))+r(13)-6,v=y-sin(a)*12+r(15)-7
   line(x,y,u,v,'254d74',2);line(x,y,u,v,'70b7d5');x=u;y=v
  }
 }
}
rooms.forEach((site,i)=>{if(i!==1)guardianFloor(site,i)})
// Split the world into independently culled terrain sections and a small atlas.
const full=b,stride=w*4+1
for(let row=0;row<4;row++)for(let col=0;col<4;col++){
 start(1800,1800)
 for(let y=0;y<h;y++){
  const j=(row*h+y)*stride+col*w*4+1
  full.copy(b,y*(4*w+1)+1,j,j+4*w)
 }
 save('land_'+row+'_'+col)
}
start(1440,1440)
for(let y=0;y<h;y++)for(let x=0;x<w;x++){
 const from=(y*5+2)*stride+(x*5+2)*4+1,to=y*(w*4+1)+x*4+1
 b.writeUInt32LE(full.readUInt32LE(from),to)
}
save('woodlands')
start(640,910)
rect(0,0,w,h,'0d162e')
guardianFloor(rooms[1],1)
save('rime_floor')


// Ice vaults wrap the north and south walls of the cave.
for(let n=0;n<3;n++){
 start(64,80)
 for(let x=0;x<64;x++){
  const side=Math.abs(x-31.5),top=Math.floor(5+side*.36+3*Math.sin(x*.23+n))
  const base=Math.round(65-side*.32+2*Math.cos(x*.6))
  for(let y=top;y<=base;y++){
   const vein=Math.cos((x+.17*y)*.38+n)+Math.sin(.11*x-.18*y)+Math.sin(y*.37+x*.15)
   const c=y===top?'233152':y-top<3?'e5fdff':y-top<8+vein?'95d4ea':y-top<13+2*vein?'5589af':vein>1.3?'344c75':vein>-.4?'26365b':vein>-1.3?'1d284b':'131a37'
   rect(x,y,1,1,y>=base-1?'121d36':c)
  }
 }
 for(let x=4;x<60;){
  const a=Math.floor(25+5*Math.sin(x*.21+n)),len=15+r(27),width=2+r(6)
  for(let y=0;y<len;y++){
   const dx=Math.ceil(width*(1-y/len))
   rect(x-dx,a+y,dx*2,1,'24436d')
   rect(x-dx+1,a+y,dx,1,y<4?'4778a6':'81d8f1')
   rect(x,a+y,dx,1,y<5?'335783':'4289b9')
   if(y>4)rect(x-dx+1,a+y,1,1,'daffff')
  }
  x+=width+3+r(4)
 }
 require('./contour.cjs')(b,w,h,()=>0x192947)
 save('vault_ice'+n)
}
