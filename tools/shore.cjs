// The visual waterline follows the union of the actual Godot collision strips.
module.exports = function shore({w,h,rect,oval,line,rand,r,pick,mireEdge,frostEdge,ashEdge}) {
 const boxes = JSON.parse(require('fs').readFileSync('outputs/.godot/banks.json'))
 const tone=new Uint8Array(w*h),wet = new Uint8Array(w*h), depth = new Float32Array(w*h)
 for(const [x,y,a,b,type] of boxes){
  const l=Math.max(0,Math.round((x+3900)/2)),right=Math.min(w,Math.round((x+3900+a)/2))
  for(let j=Math.max(0,Math.round((y+8000)/2));j<Math.min(h,Math.round((y+8000+b)/2));j++)
   {wet.fill(1,j*w+l,j*w+right);tone.fill(type,j*w+l,j*w+right)}
 }
 // Distance from both sides of the bank, including the river junctions.
 depth.fill(99)
 for(const step of [1,-1]){
  const end=step>0?w*h:-1
  for(let k=step>0?0:w*h-1;k!==end;k+=step){
   for(const t of [step,w*step,(w-1)*step,(w+1)*step]){
    const j=k-t
    if(j<0||j>=w*h||Math.abs(k%w-j%w)>1)continue
    const cost=wet[j]!==wet[k]?0:depth[j]+(Math.abs(t)===1||Math.abs(t)===w?1:1.414)
    if(cost<depth[k]){ depth[k]=cost;if(!wet[k])tone[k]=tone[j] }
   }
  }
 }
 const {sin,cos}=Math
 // Project the back cliff down from each snow lip. Keep the near lip in front.
 const cliff=[
  ['85d9ef','62badf','4993c4','4278ab'],
  ['5ba6d6','4685b9','366498','2f5386'],
  ['4374aa','335b8c','2a4777','243661'],
  ['304c7c','263d6c','21345d','1a2a50'],
  ['233661','1e2d54','192649','16213f']
 ]
 const drop=new Uint16Array(w),icicles=[],edges=[], shallows=[], currents=[]
 // Distance to the other depth, independent of the outer shoreline.
 const lip=new Uint8Array(w*h).fill(80)
 for(const step of [1,-1]){
  for(let k=step>0?0:w*h-1;k>=0&&k<w*h;k+=step){
   if(!wet[k]||tone[k]<3)continue
   for(const off of [step,w*step,(w-1)*step,(w+1)*step]){
    const j=k-off
    if(wet[j]&&tone[j]>=3)lip[k]=Math.min(lip[k],(tone[j]>=4)===(tone[k]>=4)?lip[j]+(Math.abs(off)===1||Math.abs(off)===w?2:3):0)
   }
  }
 }
 for(let k=0;k<wet.length;k++){
  const dist=depth[k]
  if(!wet[k]&&dist>23)continue
  const x=k%w,y=Math.floor(k/w)
  drop[x]=wet[k]&&tone[k]===1?drop[x]+1:0
  const shoal=sin(x*.09+y*.04)+cos(y*.164-x*.046)+.54*sin(x*.36+y*.42)
  const grain=sin(x*.53+y*.71)*.45+rand()*.57
  const bank=dist+shoal*1.65+grain
  const north=wet[k-w*5]===0
  const X=x*2-3900,Y=y*2-8000
  if(tone[k]===1||tone[k]===2){
   const pit=tone[k]===2
   if(!wet[k]){
    if(bank<12)rect(x,y,1,1,pit?(bank<2?'37212a':bank<5?'643637':'bd6233'):(bank<2?'e5f7ff':bank<5?'c6e4f4':'a5c6e0'),Math.min(1,(12-bank)/6))
    continue
   }
   const d=dist+shoal+grain
   if(pit){
    const seam=sin(x*.32+y*.037)+cos(x*.51-y*.124)
    const lip=d+seam*2+(wet[k-w*23]===0?-9:0)
    let tone=lip<1?'934334':lip<5?'622b30':lip<11?'401e2b':lip<18?'291827':'160f1c'
    if(seam>1.75&&lip<10)tone=lip<2?'ffc05a':'ed5927'
    rect(x,y,1,1,tone)
    if(d>14&&rand()<.001)rect(x,y,1,2,'ff783a')
   }else{
    const z=drop[x]
    const u=x+Math.floor(y*.08+sin(y*.06)*1.4)
    const flute=sin(u*.166)+cos(u*.34)*.67+sin(x*.048)*.84
    const cut=z+flute*4+sin(x*.057)*6+grain
    const shade=flute>.93?0:flute>.02?1:flute>-.88?2:3
    const layer=cut<16?0:cut<29?1:cut<45?2:cut<64?3:4
    let color=cliff[layer][shade]
    if(z<5+grain||d<1.6)color='f3ffff'
    else if(z<8+grain)color='a6ecfc'
    else if(d<4)color='74badc'
    else if(d<7&&z>12)color='3a6291'
    else if(z>22&&d<12)color='172140'
    else if(cut>70)color=sin(x*.037+y*.095)+cos(y*.23-x*.013)+grain>1.53?'22355e':'192649'
    else if(cut<35&&flute>1.15&&sin(u*.91)>.83)color='9ce5f9'
    rect(x,y,1,1,color)
    if(z===6&&rand()<.095)icicles.push([x,y])
   }
   continue
  }
  if(!wet[k]){
   const rock=sin(.027*x+.067*y)+sin(x*.06-y*.012)>0
   if(tone[k]>=3&&dist<22)rect(x,y,1,1,shoal>0?'816546':'97804f',.62*(1-dist/22))
   if(bank<1.8) rect(x,y,1,1,north?'706144':'685636')
   else if(bank<5.5)rect(x,y,1,1,rock?'a69064':'84834d')
   else if(bank<10)rect(x,y,1,1,rock?'d6b276':'939e54',.82)
   else if(bank<19)rect(x,y,1,1,'788a49',(19-bank)*.05)
   if((tone[k]<4||tone[k]===7)&&dist>3&&dist<10&&rand()<.036)edges.push([x,y,rock])
   continue
  }
  const d=dist+shoal*Math.min(3,dist*.18)+grain
  const deep=x>2520?'315e72':'306874'
  let c=d<1.3?'aed5af':d<4?'84bd98':d<10?'5aaa96':d<18?'46988f':d<28?'398287':deep
  if(north&&dist<4)c=dist<1?'425644':'537e69'
  if(tone[k]>=3){
   const shallow=tone[k]>=4
   const drift=sin(x*.027+y*.012+1.8*cos(y*.022))+cos(y*.032-x*.014+sin(x*.061))+.32*shoal+.53*sin(x*.011-y*.009)
   const blend=Math.max(0,Math.min(1,.5+((shallow?1:-1)*lip[k]+drift*7+grain*2)/122))
   const slime=sin(x*.22+y*.04)+cos(y*.27+x*.16)+sin(y*.1-x*.05)
   const ripple=sin(y*.64+x*.093)+cos(y*.81-x*.17)+grain
   const base=d<2?'bdba68':d<6?'9caa58':d<12?'7d964b':d<19?'5e7c40':'3b582f'
   rect(x,y,1,1,base)
   const light=drift>1.6?'87a765':drift<-.88?'6e955c':'7d9e60'
   rect(x,y,1,1,light,Math.min(1,d/14)*blend)
   if(slime>1.4&&d<26)rect(x,y,1,1,'b4bc4b',.46)
   if((ripple>1.91||ripple< -1.62)&&sin(x*.092+y*.013)+cos(y*.116+x*.023)>.42)rect(x,y,1,1,ripple>0?'d6dfa0':'385f48',.1+.13*blend)
   if(tone[k]===5&&lip[k]>11&&d>5){
    const dx=x%13-6,dy=(y+Math.floor(x/13)*7)%19-9
    if(dx*dx+dy*dy*2<31)rect(x,y,1,1,dy>1?'655c49':dy< -1?'dfd099':'a39370')
   }
   if(tone[k]===7&&drift>1.85&&rand()<.0045)shallows.push([x,y])
   if(tone[k]===7&&dist>20&&drift< -1.85&&rand()<.0013)edges.push([x,y,false])
  }else rect(x,y,1,1,c)
  if(tone[k]!==7&&(sin(x*.06+y*.37)+sin(x*.16-y*.62)+grain)>1.72)rect(x,y,1,1,'8bdbba',.13)
  if(dist>5&&dist<16&&rand()<.005)shallows.push([x,y])
  if(dist>12&&rand()<(tone[k]===7?.0016:.004))currents.push([x,y])
 }
 for(const [x,y] of icicles){
  const size=7+r(18)
  for(let j=0;j<size;j++){
   const radius=Math.floor((size-j)*.14)
   for(let a=-radius;a<=radius;a++){
    const k=(y+j)*w+x+a
    if(wet[k]&&tone[k]===1&&depth[k]>2)
     rect(x+a,y+j,1,1,a<0?'d0fbff':a===0?'91e1f6':'53a5d3')
   }
  }
 }
 for(const [x,y] of currents){
  rect(x,y,3+r(9),1,tone[y*w+x]===3?'c5cd63':'a2e0cd',.18+rand()*.32)
  if(!r(3))rect(x-2,y+2,3,1,'abdfcb',.36)
 }
 function stone(x,y,a){
  const h=Math.max(1,Math.round(a*.62))
  oval(x,y+1,a+1,h,'394f43',.74)
  oval(x,y,a,h,'635f4b')
  oval(x,y-1,a-1,h-1,'958b70')
  rect(x-Math.floor(a*.6),y-h,Math.max(1,a),1,'d6c198')
 }
 for(const [x,y,rock] of edges){
  if(Math.abs(y-4240)<17&&depth[y*w+x]>4)continue
  if(rock&&r(2)){stone(x,y,2+r(4));continue}
  if(!r(3))continue
  const tall=cos(x/31-y/13)>.5
  for(let j=0;j<4;j++){
   const a=x+r(7)-3,b=y+r(5)-2,h=2+r(tall?10:4),lean=r(5)-2
   line(a,b,a+lean,b-h,'526738',2)
   line(a,b,a+lean,b-h,pick(['94ac54','b4b755','c9bc65']))
   if(h>8)rect(a+lean,b-h-2,2,4,'934d28')
  }
 }
 for(const [x,y] of shallows){
  if(sin(x*.038+y*.045)>0.32){
   for(let j=0;j<3;j++){
    const a=x+r(11)-5,b=y+r(7)-3
    oval(a,b+1,3,2,'28665e');oval(a,b,3,2,'83a94d')
    rect(a-1,b-2,3,1,'c2cf73');rect(a+1,b,3,1,'397c6a')
    if(!r(12)){rect(a-1,b-3,3,2,'ffadc1');rect(a,b-4,2,2,'fff0cd')}
   }
  }else if(!r(2)){stone(x,y,2+r(4));rect(x-5,y+3,8,1,'c0dfba',.6)}
 }
}
