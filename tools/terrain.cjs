// Run with Node from any directory. One texture pixel represents two world units.
process.chdir(require('path').resolve(__dirname,'../..'))
const fs=require('fs'),z=require('zlib')
fs.mkdirSync('outputs/assets',{recursive:true})
let seed=345,w,h,b
const rand=()=> (seed=seed*16807%2147483647)/2147483647,r=n=>Math.floor(rand()*n),pick=a=>a[r(a.length)]
function start(x,y){w=x;h=y;b=Buffer.alloc((w*4+1)*h)}
function save(name){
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


for(let x=0;x<w;x++){

 for(let y=0;y<h;y++){
 let f=Math.sin(x/37+y/22)+Math.sin(y/12-x/41)+.32*Math.cos(x/9+y/6)+.13*Math.sin(y/2+x/4)+rand()*.14
 rect(x,y,1,1,f<-.75?'899655':f>.96?'a8af67':'99a45e')
 }}
for(let i=0;i<176000;i++){
 let x=r(w),y=r(h)
 let c=pick(['77864a','858e50','b7b970'])
 for(let j=0;j<3;j++){let d=r(3)+1;line(x+j*2,y,x+j*3-1,y-d,c)}
 if(!r(22)){rect(x+1,y-4,2,2,'efce74');rect(x+1,y-5,2,1,'fff0ae')}
}
for(let i=0;i<4320;i++){
 let x=r(w),y=r(h)
 for(let j=0;j<13;j++){
 let X=x+r(17),Y=y+r(6),d=r(7)+3
 let bend=r(9)-4
 line(X,Y,X+bend,Y-d,'677842',3);line(X+1,Y,X+bend+1,Y-d,'b9bd65')
 }}

// Blend biome palettes over several grass patches. Keep the path warm throughout.
const smooth=v=>{v=Math.min(1,Math.max(0,v));return v*v*(3-2*v)}
for(let x=0;x<w;x++){
 const X=2*x-3900, divide=frostEdge[x]
 for(let y=0;y<h;y++){
  const Y=2*y-8000
  const drift=128*Math.sin(x/105+y/72)+58*Math.sin(x/39+y/23)+21*Math.sin(x/11-y/15)
  const ash=smooth(.5+(X-ashEdge[y]+drift)/1520)
  const cold=smooth(.5+(divide-Y+drift)/1610)*smooth(.5+(X-mireEdge[y]-drift)/1280)
  const east=Math.max(cold,ash)
  const west=smooth(.5+(mireEdge[y]-X+drift)/1280)
  if(west){
   const k=y*(w*4+1)+4*x+1
   const mire=Math.sin(x/43+y/28)+Math.cos(y/18-x/37)+.23*Math.sin(x*.28+y*.31)
   const target=mire<-.9?[79,82,45]:mire>1.12?[116,127,57]:[95,112,49]
   const a=west*.76
   for(let i=0;i<3;i++)b[k+i]=Math.round(b[k+i]*(1-a)+target[i]*a)
  }
  if(!east)continue
  const south=ash
  const weight=east
  const snow=Math.sin(x/34+y/21)+Math.cos(y/15-x/43)+.22*Math.sin(y*.52+x*.34)
  const driftEdge=snow+.18*Math.cos(y/2+x/4)+.2*Math.sin(y/5-x/6)
  const cover=.72+.28*smooth((driftEdge+1.68)/1.52)
  const frost=driftEdge<-.6?[187,208,215]:driftEdge>.87?[242,249,255]:[211,229,240]
  const k=y*(w*4+1)+4*x+1
  const blade=![137,168,153].includes(b[k])
  for(let i=0;i<3;i++){
   const target=frost[i]*(1-south)+[192,88,43][i]*south
   b[k+i]=Math.round(b[k+i]+weight*((blade?cover*.76:cover)*(1-south)+.49*south)*(target-b[k+i]))
  }
 }
}
// Worn side trails. Accumulate the nearest segment so overlapping bends blend.
const trails=JSON.parse(fs.readFileSync('outputs/.godot/trails.json'))
const distance=new Float32Array(w*h).fill(100)
for(const route of trails){
 for(let i=1;i<route.length;i++){
  const [x0,y0]=route[i-1], [x1,y1]=route[i]
  const dx=x1-x0,dy=y1-y0,length=Math.hypot(dx,dy)
  for(let t=0;t<=length;t+=2){
   const X=Math.round((x0+dx*t/length+3900)/2),Y=Math.round((y0+dy*t/length+8000)/2)
   for(let y=Y-23;y<=Y+23;y++)for(let x=X-23;x<=X+23;x++){
    const k=y*w+x
    const fade=Math.min(i===1?t:100,i===route.length-1?length-t:100)
    distance[k]=Math.min(distance[k],Math.hypot(x-X,y-Y)+12*Math.max(0,1-fade/85))
   }
  }
 }
}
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
   const c=y===top?'233152':y-top<4?'e5fdff':y-top<8+vein?'95d4ea':y-top<12+2*vein?'5589af':vein>1.3?'344c75':vein>-.4?'26365b':vein>-1.3?'1d284b':'131a37'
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
 save('vault_ice'+n)
}
