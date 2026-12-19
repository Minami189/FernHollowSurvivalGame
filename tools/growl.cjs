// Low, irregular vocal pulses with a descending pitch and two throat resonances.
const fs=require('fs'),path=require('path')
const rate=44100,n=Math.round(rate*1.48),wave=new Float32Array(n)
let seed=1981
const noise=()=>2*(seed=seed*16807%2147483647)/2147483647-1
function formant(f,width){
 const a=Math.exp(-Math.PI*width/rate),k=2*a*Math.cos(2*Math.PI*f/rate)
 let y=0,z=0
 return x=>{const v=x*(1-a)+k*y-a*a*z; z=y;y=v;return v}
}
const chest=formant(137,75),throat=formant(391,86),snarl=formant(895,175)
let phase=0,drift=0,air=0,peak=0
for(let i=0;i<n;i++){
 const t=i/rate,u=i/n
 drift=.997*drift+.003*noise()
 air=.81*air+.19*noise()
 phase+=2*Math.PI*(51+32*Math.sin(Math.PI*Math.pow(u,.63))+4*Math.sin(44*t)+95*drift)/rate
 const flap=Math.max(0,Math.sin(phase))**5*(.7+.3*Math.cos(phase*.5))
 const excitation=flap-.12+air*.47
 const sample=chest(excitation)*.65+throat(excitation)+snarl(excitation)*.65
 const envelope=Math.min(1,t*16)*(1-u**2)**1.7*(.82+.13*Math.sin(31*t)+.05*Math.sin(62*t))
 wave[i]=Math.tanh(.19*sample)*envelope
 peak=Math.max(peak,Math.abs(wave[i]))
}
const wav=Buffer.alloc(44+n*2)
wav.write('RIFF');wav.writeUInt32LE(wav.length-8,4);wav.write('WAVEfmt ',8)
wav.writeUInt32LE(16,16);wav.writeUInt16LE(1,20);wav.writeUInt16LE(1,22)
wav.writeUInt32LE(rate,24);wav.writeUInt32LE(rate*2,28);wav.writeUInt16LE(2,32)
wav.writeUInt16LE(16,34);wav.write('data',36);wav.writeUInt32LE(n*2,40)
for(let i=0;i<n;i++)wav.writeInt16LE(Math.round(21400*wave[i]/peak),44+i*2)
fs.writeFileSync(path.join(__dirname,'../assets/sounds/growl.wav'),wav)
