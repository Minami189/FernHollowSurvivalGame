// Cypress knees, fluted trunks, low willow crowns and hanging moss.
module.exports=function({start,save,rand,r,oval,line,rect,pick}) {
 const wood=['403c2b','63513b','897048','af915e']
 const moss=['323e29','505e2c','748233','9ca342','c5ba58']
 for(let v=0;v<6;v++){
  start(88,88)
  const willow=v%2===0, lean=r(9)-4
  const leaf=willow?['303e28','495f31','688040','8c9c47','acb455']:['344637','465c3c','5f7a48','879349','a6ab58']
  function branch(x,y,a,d,thick){
   for(let i=0;i<3;i++)line(x-thick/2+i,y,a-thick/2+i,d,wood[i],Math.max(1,thick-i*2))
  }
  function crown(x,y,a,h,tone){
   const lumps=[[0,0,a,h]]
   for(let i=0;i<19;i++){
    let t=i*6.28/19
    lumps.push([Math.cos(t)*a*.83,Math.sin(t)*h*.83,2+r(5),2+r(4)])
   }
   for(let j=-h-6;j<=h+6;j++)for(let k=-a-6;k<=a+6;k++){
    let edge=20
    for(const [X,Y,A,H] of lumps)edge=Math.min(edge,(Math.hypot((k-X)/A,(j-Y)/H)-1)*Math.min(A,H))
    if(edge>1)continue
    const light= j/h+.23*Math.sin(k*.51+j*.4)+.17*Math.sin(j*1.2-k*.6)+rand()*.23
    rect(x+k,y+j,1,1,leaf[edge>0?0:Math.max(1,Math.min(4,tone+(light<-.42?1:light>.68?-1:0)))])
   }
   for(let i=0;i<a;i++){
    let X=x+r(2*a)-a,Y=y+r(h)-h*.7
    line(X,Y,X+1,Y+2,leaf[Math.min(4,tone+1)])
   }
   for(let i=0;i<(willow?12:4);i++){
    let X=x+r(2*a)-a,Y=y+h*.55,n=willow?6+r(17):3+r(10)
    for(let j=0;j<n;j++){
     let bend=Math.round(Math.sin(j/5+v))
     rect(X+bend,Y+j,2,1,moss[1])
     if(j<n-1)rect(X+bend,Y+j,1,1,moss[2+r(2)])
     if(!r(4))rect(X+bend-1,Y+j,1,2,moss[2])
    }
   }
  }
  crown(43,35,27,12,2)
  for(const side of [-1,1]){
   branch(44,54,44+side*16,39,6)
   branch(44+side*16,39,44+side*21,25,4)
   branch(44+side*14,41,44+side*26,37,3)
  }
  for(let j=0;j<51;j++){
   let x=44+lean*(1-j/51)+Math.sin(j*.17)*1.6
   let a=2+j*.057+Math.max(0,j-40)*.69
   rect(x-a,22+j,2*a,1,wood[0])
   rect(x-a+1,22+j,2*a-3,1,wood[1])
   rect(x-a+1,22+j,Math.max(1,a*.48),1,wood[2])
   if(j>25)rect(x+Math.sin(j*.2),22+j,1,1,wood[0])
  }
  for(const side of [-1,1]){
   branch(44+side*3,60,44+side*10,70,5)
   branch(44+side*10,70,44+side*17,72,4)
   for(let i=0;i<4;i++){
    let X=44+side*(12+r(11)),Y=70+r(6)
    rect(X,Y-4,3,6,wood[0]);rect(X+1,Y-6,1,7,wood[2])
   }
  }
  branch(43,64,40,75,5)
  for(let i=0;i<3;i++){
   let x=24+i*20+r(4)-2
   crown(x,willow?27+r(7):36+r(6),14,8,2+i%2)
  }
  if(willow){
   crown(33,18,17,10,3)
   crown(57,18,15,9,3)
   crown(45,11,14,7,3)
  }else{
   crown(45,26,20,8,2)
   crown(42+lean,17,14,7,3)
   crown(42+lean,9,8,6,3)
  }
  save('swamp'+v)
 }
}
