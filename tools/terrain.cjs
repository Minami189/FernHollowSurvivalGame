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
start(4000,1920)

const path=x=>x<1600||x>2680?-1000:960+7*Math.sin((x-1600)/54)+6*Math.sin((x-1600)/110)
for(let x=0;x<w;x++){

 for(let y=0;y<h;y++){
 let f=Math.sin(x/37+y/22)+Math.sin(y/12-x/41)+.32*Math.cos(x/9+y/6)+.13*Math.sin(y/2+x/4)+rand()*.14
 rect(x,y,1,1,f<-.75?'899655':f>.96?'a8af67':'99a45e')
 }}
for(let i=0;i<26000;i++){
 let x=r(w),y=r(h)
 if(Math.abs(y-path(x))<27){if(!r(4))rect(x,y,2+r(3),1,'c9926d');continue}
 let c=pick(['77864a','858e50','b7b970'])
 for(let j=0;j<3;j++){let d=r(3)+1;line(x+j*2,y,x+j*3-1,y-d,c)}
 if(!r(22)){rect(x+1,y-4,2,2,'efce74');rect(x+1,y-5,2,1,'fff0ae')}
}
for(let i=0;i<680;i++){
 let x=r(w),y=r(h)
 if(Math.abs(y-path(x))<44)continue
 for(let j=0;j<13;j++){
 let X=x+r(17),Y=y+r(6),d=r(7)+3
 let bend=r(9)-4
 line(X,Y,X+bend,Y-d,'677842',3);line(X+1,Y,X+bend+1,Y-d,'b9bd65')
 }}

// Blend biome palettes over several grass patches. Keep the path warm throughout.
const smooth=v=>{v=Math.min(1,Math.max(0,v));return v*v*(3-2*v)}
for(let x=0;x<w;x++){
 const X=2*x-3200, road=path(x), divide=750+150*Math.sin(X/450)
 for(let y=0;y<h;y++){
  const Y=2*y-1440
  const drift=32*Math.sin(x/39+y/23)+15*Math.sin(x/11-y/15)
  const east=smooth(.5+(X-1850-150*Math.sin(Y/355)+drift)/500)
  const west=smooth(((-1050+135*Math.sin(Y/401)+73*Math.sin(Y/165))-X+drift+80)/190)
  if(west){
   const k=y*(w*4+1)+4*x+1
   const mire=Math.sin(x/43+y/28)+Math.cos(y/18-x/37)+.23*Math.sin(x*.28+y*.31)
   const target=mire<-.9?[79,82,45]:mire>1.12?[116,127,57]:[95,112,49]
   const a=west*(Math.abs(y-road)<25?.34:.69)
   for(let i=0;i<3;i++)b[k+i]=Math.round(b[k+i]*(1-a)+target[i]*a)
  }
  if(!east)continue
  const south=smooth(.5+(Y-divide+drift)/430)
  const weight=east
  const snow=Math.sin(x/34+y/21)+Math.cos(y/15-x/43)+.22*Math.sin(y*.52+x*.34)
  const driftEdge=snow+.18*Math.cos(y/2+x/4)+.2*Math.sin(y/5-x/6)
  const cover=.28+.65*smooth((driftEdge+1.68)/1.52)
  const frost=driftEdge<-.6?[187,208,215]:driftEdge>.87?[242,249,255]:[211,229,240]
  const k=y*(w*4+1)+4*x+1
  const blade=![137,168,153].includes(b[k])
  for(let i=0;i<3;i++){
   const target=frost[i]*(1-south)+[192,88,43][i]*south
   b[k+i]=Math.round(b[k+i]+weight*((blade?cover*.57:cover)*(1-south)+.49*south)*(target-b[k+i]))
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
   const X=Math.round((x0+dx*t/length+3200)/2),Y=Math.round((y0+dy*t/length+1440)/2)
   for(let y=Y-23;y<=Y+23;y++)for(let x=X-23;x<=X+23;x++){
    const k=y*w+x
    distance[k]=Math.min(distance[k],Math.hypot(x-X,y-Y))
   }
  }
 }
}
for(let y=0;y<h;y++)for(let x=0;x<w;x++){
 const tip=Math.max(1600,Math.min(x,2680))
 const wide=smooth(Math.min(x-1600,2680-x)/115)
 const d=Math.min(distance[y*w+x],Math.hypot(x-tip,y-path(tip))-10*wide)
 if(d>22)continue
 const v=d+2*Math.sin(x/9+y/23)+1.6*Math.sin(y/7-x/13)+rand()*3
 const dust=.75+.13*Math.cos(x/14+y/36)
 const frost=smooth((x-2470)/200)*smooth((1120-y)/120)
 if(v<18){
  rect(x,y,1,1,v>16?'99754e':r(42)?'dda575':'ba825e',(dust+.1*wide)*smooth((18-v)/6))
  if(frost)rect(x,y,1,1,'c4bdc9',frost*.75*smooth((18-v)/6))
 }
}
// Old guardian sites. Broken flagstones mark the perimeter of the fighting space.
const rooms=JSON.parse(fs.readFileSync('outputs/.godot/rooms.json'))
rooms.forEach(([X,Y],zone)=>{
 const cx=(X+3200)/2,cy=(Y+1440)/2
 if(zone===0){
  // Walkable shallows. The same shoreline formula is used by Atlas.wading.
  for(let y=-190;y<=190;y++)for(let x=-190;x<=190;x++){
   const d=170+5*Math.sin(x/18)+4*Math.cos(y/14)-Math.hypot(x,y)
   if(d< -9)continue
   const swell=Math.cos(y/9+x/28)+Math.sin(x/15-y/6)+.24*Math.sin(x/4+y*.67)
   const tone=d<0?'a6a553':d<3?'d1d583':d<7?'91ae58':d<15?'739954':swell>1.23?'608f63':swell<-.95?'396854':'477a59'
   rect(cx+x,cy+y,1,1,tone,smooth((d+9)/9))
   if(d>6&&r(130)===0)rect(cx+x,cy+y,3+r(7),1,'c5dd8d',.49)
   if(d>7&&d<34&&r(117)===0){
    oval(cx+x,cy+y+1,4,2,'365845')
    oval(cx+x,cy+y,4,2,'99b248')
    rect(cx+x-2,cy+y-2,4,1,'d1d771')
   }
  }
  return
 }
 const [soil,shade,stone,glint]=[
  ['655532','4c4825','ab996d','ebbd50'],
  ['829ec0','506b8c','b7d9ed','ffffff'],
  ['873c2d','5b3028','b47048','ff9e37']
 ][zone]
 for(let y=-163;y<=163;y++)for(let x=-163;x<=163;x++){
  const radius=Math.hypot(x,y)+6*Math.sin(x/14)+4*Math.cos(y/9)+r(3)
  const stain=.58+.11*Math.cos(x/17+y/13)+.1*Math.cos(y/5-x/11)
  if(radius<160)rect(cx+x,cy+y,1,1,soil,stain*smooth((160-radius)/32))
 }
 for(let i=0;i<63;i++){
  if(r(6)==0)continue
  const theta=i*Math.PI*2/63, radius=101+r(4)
  const x=cx+radius*Math.cos(theta),y=cy+radius*Math.sin(theta)
  const dx=3*Math.cos(theta),dy=3*Math.sin(theta)
  line(x-dx,y-dy,x+dx,y+dy,shade,5)
  line(x-dx,y-dy,x+dx,y+dy,stone,3)
  if(i%7===0)rect(x,y,3,3,glint)
 }
 for(let i=0;i<190;i++){
  const angle=r(628)*.01,radius=r(130)
  const x=cx+radius*Math.cos(angle),y=cy+radius*Math.sin(angle)
  rect(x,y,2+r(3),1,shade,.58)
  if(radius<109)continue
  for(let j=0;j<4;j++){
   const a=x+r(12),b=y+r(7)
   if(zone==2){
    line(a,b,a+4,b+3,shade,2)
    line(a+4,b+3,a+9,b+1,glint)
   }else{
    line(a,b,a+j-2,b-5,shade,2)
    rect(a+j-2,b-6,2,2,zone==0&&j>0?'8c9d39':glint)
   }
  }
 }
})
require('./shore.cjs')({w,h,rect,oval,line,rand,r,pick})
save('woodlands')
require('./swamp.cjs')({start,save,rand,r,oval,line,rect,pick})
require('./crags.cjs')({start,save,rect,line,oval})
