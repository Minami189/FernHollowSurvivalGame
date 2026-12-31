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
   if(bank<1.8) rect(x,y,1,1,north?'544638':'564733')
   else if(bank<4.5)rect(x,y,1,1,rock?'856748':'72603e')
   else if(bank<9)rect(x,y,1,1,rock?'685437':'656338',.76)
   else if(bank<16)rect(x,y,1,1,'525633',(16-bank)*.06)
   if((tone[k]<4||tone[k]===7)&&dist>3&&dist<10&&rand()<.036)edges.push([x,y,rock])
   continue
  }
  const d=dist+shoal*Math.min(3,dist*.18)+grain
  // Muted silt at the edge, then pools of blue-green with broken reflections.
  const pool=sin(x*.059+sin(y*.09))+cos(y*.083+cos(x*.04))+.36*shoal
  const glint=cos(y*.43+x*.14+2*pool)+sin(x*.34-y*.17+shoal)+grain+pool*.35
  const deep=pool<-.75?'303f43':pool>.78?'435856':'374a4c'
  const c=d<1.8?'807255':d<4?'78765f':d<7?'747f70':d<11?'596f68':d<20?'435d5a':deep
  if(tone[k]>=3){
   const shallow=tone[k]>=4
   const drift=sin(x*.027+y*.012+1.8*cos(y*.022))+cos(y*.032-x*.014+sin(x*.061))+.32*shoal+.53*sin(x*.011-y*.009)
   const blend=Math.max(0,Math.min(1,.5+((shallow?1:-1)*lip[k]+drift*7+grain*2)/122))
   const slime=sin(x*.22+y*.04)+cos(y*.27+x*.16)+sin(y*.1-x*.05)
   const ripple=sin(y*.64+x*.093)+cos(y*.81-x*.17)+grain
   const base=d<2?'807255':d<6?'77775b':d<12?'657357':d<19?'506349':pool<-.75?'303e32':'394d3a'
   rect(x,y,1,1,base)
   const light=drift>1.6?'79936c':drift<-.88?'55735d':'648567'
   rect(x,y,1,1,light,Math.min(1,d/14)*blend)
   if(slime>1.4&&d<26)rect(x,y,1,1,'a1aa64',.23)
   if((ripple>1.91||ripple< -1.62)&&sin(x*.092+y*.013)+cos(y*.116+x*.023)>.42)rect(x,y,1,1,ripple>0?'d6dfa0':'385f48',.1+.13*blend)
   if(tone[k]===5&&lip[k]>11&&d>5){
    const dx=x%13-6,dy=(y+Math.floor(x/13)*7)%19-9
    if(dx*dx+dy*dy*2<31)rect(x,y,1,1,dy>1?'655c49':dy< -1?'dfd099':'a39370')
   }
   if(tone[k]===7&&drift>1.85&&rand()<.0045)shallows.push([x,y])
   if(tone[k]===7&&dist>20&&drift< -1.85&&rand()<.0013)edges.push([x,y,false])
  }else rect(x,y,1,1,c)
  if(glint>1.12||glint< -1.25)rect(x,y,1,1,glint<0?'253836':tone[k]>=3?'8ca883':'679995',Math.abs(glint)*.105)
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
  rect(x,y,2+r(6),1,tone[y*w+x]===3?'c5cd83':'98c4ba',.1+rand()*.19)
  if(!r(3)){rect(x-2,y+2,3,1,'abdfcb',.21);rect(x+1,y+1,3,1,'284e4e',.22)}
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
  // Submerged, uneven slate clusters. Leave the marked ford stones legible.
  if(tone[y*w+x]!==5 && sin(x*.032-y*.027)>.42){
   for(let j=0;j<3;j++){
    const u=x+Math.round(9*sin(j*4+x)),v=y+Math.round(8*cos(j*5+y))
    const a=4+Math.round(3*cos(u*v)*cos(u*v))
    if(depth[v*w+u]<a+1||!wet[v*w+u]||tone[v*w+u]!==tone[y*w+x])continue
    for(let l=-a;l<=a;l++)for(let k=-a;k<=a;k++){
     const edge=k*k+l*l*1.7+sin(k+l*2)*3
     if(edge>a*a)continue
     const tint=edge>(a-1.2)**2?'293033':l>1?'40464a':l< -1?'777574':'5a5b5b'
     rect(u+k,v+l,1,1,tint,.69)
    }
   }
  }
  if(sin(x*.038+y*.045)>0.32){
   for(let j=0;j<3;j++){
    const a=x+r(11)-5,b=y+r(7)-3
    oval(a,b+1,3,2,'28665e');oval(a,b,3,2,'83a94d')
    rect(a-2,b-2,4,1,'c2cf73');rect(a-3,b-1,1,1,'b7cb70');rect(a+1,b,3,1,'397c6a')
    if(!r(12)){rect(a-1,b-3,3,2,'ffadc1');rect(a,b-4,2,2,'fff0cd')}
   }
  }else if(!r(2)){stone(x,y,2+r(4));rect(x-5,y+3,8,1,'c0dfba',.6)}
 }
}
