// Layer faceted outcrops, broken ledges and biome-specific cap stone.
module.exports=function({start,save,rect,line,oval}){
 const palettes=[
  ['393329','534537','745d43','978058','626632','8b963e','b7be5e'],
  ['302e3a','4a4650','68646a','97887e','87a5ca','d4e8f4','ffffff'],
  ['39252a','553134','784238','a96041','9e5739','c47642','edaa57'],
  ['40302c','614c42','806353','a78667','7d743e','a89a51','cdba69']
 ]
 for(const low of [false,true])for(let zone=0;zone<4;zone++)for(let variant=0;variant<3;variant++){
  let seed=104+variant*79
  const rand=n=>Math.floor((seed=seed*16807%2147483647)*n/2147483647)
  const c=palettes[zone]
  start(64,68)
  function rock(cx,cy,w,h){
   if(low){cx=32+Math.round((cx-32)*.79);w=Math.round(w*.8);h=Math.round(h*.62)}
   const lean=rand(9)-4
   for(let x=-w;x<=w;x++){
    const u=x/w
    const edge=Math.sqrt(1-u*u)
    const foot=cy+Math.round(edge*w*.35+Math.sin(x*.42)+rand(2))
    const top=cy-h+Math.round(h*(1-edge)*.37+Math.abs(x-lean)*.12+Math.sin(x*.45))
    const lip=top+Math.round(edge*w*.48+Math.sin(x*.31)*2)
    for(let y=foot;y>=top;y--){
     let tone=x<lean?3:2
     if(x>lean+w*.45||y>foot-4)tone=1
     const crack=(x+Math.round(y*.12+Math.cos(y*.26))+100)%11
     if(crack<2&&y>lip+rand(7))tone--
     if(y===lip+1)tone=1
     if(y>lip+2 && y<foot-5 && crack===2 && x<lean)tone=3
     if(y<=lip)tone=y>lip-3?4:x<lean?6:5
     if(y<lip-1&&rand(21)==0)tone=5
     if(y==foot||y==top||Math.abs(x)==w)tone=0
     rect(cx+x,y,1,1,c[tone])
    }
   }
   for(let i=0;i<w*.38;i++){
    let x=rand(w*1.6)-Math.floor(.8*w),y=cy-h+Math.round(w*.4+Math.abs(x)*.09)
    if(zone===0){
     line(cx+x,y,cx+x-1,y+rand(10),c[4],2)
     rect(cx+x,y,1,3,c[6])
    }else if(zone===1&&i<4){
     line(cx+x,y,cx+x+2,y+3+rand(5),'a5d6ee',3)
     rect(cx+x+2,y+1,1,5,'eefcff')
    }else rect(cx+x,y,2,1,c[6])
   }
  }
  rock(31,49,24,45-variant*5)
  rock(16,52,13,22+rand(10))
  rock(48,53,13,24+rand(9))
  rock(30,57,11,13+rand(6))
  for(let i=0;i<12;i++){
   let x=low?12+rand(40):7+rand(49),y=59+rand(5)
   rect(x,y,3,2,c[1]);rect(x,y,2,1,c[3])
  }
  save((low?'ledge':'crag')+zone+'_'+variant)
 }
}
