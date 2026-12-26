// Rising, raspy elephant call with irregular lip vibration and a falling release.
const fs=require('fs'),path=require('path')
const rate=44100,n=Math.round(rate*1.63),wave=new Float32Array(n)
let phase=0,drift=0,air=0,peak=0,seed=8117
const noise=()=>2*(seed=seed*16807%2147483647)/2147483647-1
for(let i=0;i<n;i++){
 const t=i/rate,u=i/n
 drift=.996*drift+.004*noise()
 air=.8*air+.2*noise()
 const pitch=145+275*(1-Math.exp(-t*9))-234*u**3+20*Math.sin(t*31)+drift*380
 phase+=2*Math.PI*pitch/rate
 const reed=Math.sin(phase+.34*Math.sin(phase*2)+air*.36)
 const rasp=.35*Math.sin(phase*2.01)+.22*Math.sin(phase*3)+.24*Math.sin(phase*.5)
 const envelope=Math.min(1,t*14)*(1-u**4)**2*(.78+.13*Math.sin(t*47)+.09*Math.cos(t*24))
 wave[i]=Math.tanh(1.3*(reed+rasp+air*.33))*envelope
 peak=Math.max(peak,Math.abs(wave[i]))
}
const wav=Buffer.alloc(44+n*2)
wav.write('RIFF');wav.writeUInt32LE(wav.length-8,4);wav.write('WAVEfmt ',8)
wav.writeUInt32LE(16,16);wav.writeUInt16LE(1,20);wav.writeUInt16LE(1,22)
wav.writeUInt32LE(rate,24);wav.writeUInt32LE(rate*2,28);wav.writeUInt16LE(2,32)
wav.writeUInt16LE(16,34);wav.write('data',36);wav.writeUInt32LE(n*2,40)
for(let i=0;i<n;i++)wav.writeInt16LE(Math.round(14800*wave[i]/peak),44+i*2)
fs.writeFileSync(path.join(__dirname,'../assets/sounds/trumpet.wav'),wav)
