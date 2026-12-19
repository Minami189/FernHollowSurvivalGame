// The visual waterline follows the union of the actual Godot collision strips.
module.exports = function shore({w,h,rect,oval,line,rand,r,pick}) {
 const boxes = JSON.parse(require('fs').readFileSync('outputs/.godot/banks.json'))
 const wet = new Uint8Array(w*h), depth = new Float32Array(w*h)
 for(const [x,y,a,b] of boxes){
  const l=Math.max(0,Math.round((x+3200)/2)),right=Math.min(w,Math.round((x+3200+a)/2))
  for(let j=Math.max(0,Math.round((y+1440)/2));j<Math.min(h,Math.round((y+1440+b)/2));j++)
   wet.fill(1,j*w+l,j*w+right)
 }
 // Keep the palette breaks on dry land. Catch new lakes crossing a boundary.
 for(const [x,,width] of boxes)for(const divide of [-730,1420])
  if(x<divide&&x+width>divide)throw Error('Water crosses palette boundary at '+divide)
 // Distance from both sides of the bank, including the river junctions.
 depth.fill(99)
 for(const step of [1,-1]){
  const end=step>0?w*h:-1
  for(let k=step>0?0:w*h-1;k!==end;k+=step){
   for(const t of [step,w*step,(w-1)*step,(w+1)*step]){
    const j=k-t
    if(j<0||j>=w*h||Math.abs(k%w-j%w)>1)continue
    const cost=wet[j]!==wet[k]?0:depth[j]+(Math.abs(t)===1||Math.abs(t)===w?1:1.414)
    if(cost<depth[k]) depth[k]=cost
   }
  }
 }
 const {sin,cos}=Math
 const cracks=[],edges=[], shallows=[], currents=[]
 for(let k=0;k<wet.length;k++){
  const dist=depth[k]
  if(!wet[k]&&dist>23)continue
  const x=k%w,y=Math.floor(k/w)
  const shoal=sin(x*.09+y*.04)+cos(y*.164-x*.046)+.54*sin(x*.36+y*.42)
  const grain=sin(x*.53+y*.71)*.45+rand()*.57
  const bank=dist+shoal*1.65+grain
  const north=wet[k-w*5]===0
  const X=x*2-3200,Y=y*2-1440
  if(X>1420){
   const join=Y-610-150*sin(X/450)+shoal*4+sin(x*.19)*6
   const pit=join>0
   if(Math.abs(join)<20&&wet[k]){
    rect(x,y,1,1,join< -13?'bce6ef':join< -7?'687c98':join<5?'403449':join<12?'2d1e32':'201322')
    continue
   }
   if(!wet[k]){
    if(bank<12)rect(x,y,1,1,pit?(bank<2?'37212a':bank<5?'643637':'bd6233'):(bank<2?'536d96':bank<6?'f9ffff':'add1ec'),Math.min(1,(12-bank)/6))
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
    const facet=sin(x/19+y/24)+cos(y/8+x/15)+.14*grain
    const ray=(x+Math.floor(y*.76)+Math.floor(8*sin(y/30)))%89
    let tone=d<2?'efffff':d<5?'a3e4f6':d<10?'70bada':facet>1?'80c9ea':facet<-.86?'5392be':'66afd5'
    if(ray<3||ray>79)tone=ray<2?'c2efff':'95d5ed'
    rect(x,y,1,1,tone)
    if(dist>34&&rand()<.00048){
     // Record fractures for a second pass above the facets.
     cracks.push([x,y])
    }
   }
   continue
  }
  if(!wet[k]){
   const rock=sin(.027*x+.067*y)+sin(x*.06-y*.012)>0
   if(bank<1.8) rect(x,y,1,1,north?'706144':'685636')
   else if(bank<5.5)rect(x,y,1,1,rock?'a69064':'84834d')
   else if(bank<10)rect(x,y,1,1,rock?'d6b276':'939e54',.82)
   else if(bank<19)rect(x,y,1,1,'788a49',(19-bank)*.05)
   if(dist>3&&dist<10&&rand()<.036)edges.push([x,y,rock])
   continue
  }
  const d=dist+shoal*Math.min(3,dist*.18)+grain
  const deep=x>2520?'315e72':'306874'
  let c=d<1.3?'aed5af':d<4?'84bd98':d<10?'5aaa96':d<18?'46988f':d<28?'398287':deep
  if(north&&dist<4)c=dist<1?'425644':'537e69'
  if(x<1235){
   c=d<2?'c1b755':d<6?'97a13f':d<11?'788c35':d<22?'576f32':'3d542a'
   const slime=sin(x*.22+y*.04)+cos(y*.27+x*.16)+sin(y*.1-x*.05)
   if(slime>1.27&&d<25)c=slime>2.1?'a4ab35':'7c932e'
   if(slime>1.1&&rand()<.09)c='b6ba50'
  }
  rect(x,y,1,1,c)
  if((sin(x*.06+y*.37)+sin(x*.16-y*.62)+grain)>1.72)rect(x,y,1,1,'8bdbba',.13)
  if(dist>5&&dist<16&&rand()<.005)shallows.push([x,y])
  if(dist>12&&rand()<.004)currents.push([x,y])
 }
 for(const [x,y] of cracks){
  const side=r(2)?1:-1
  for(const [a,b,c,d] of [[-21,-9,-5,-2],[-5,-2,-9,3],[-9,3,18,12],[-5,-2,11,-13],[11,-13,20,-14]]){
   line(x+a*side,y+b+1,x+c*side,y+d+1,'c0f1ff')
   line(x+a*side,y+b,x+c*side,y+d,'41759e')
  }
 }
 for(const [x,y] of currents){
  rect(x,y,3+r(9),1,x<1235?'c5cd63':'a2e0cd',.18+rand()*.32)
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
  if(Math.abs(y-960)<17&&depth[y*w+x]>4)continue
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
