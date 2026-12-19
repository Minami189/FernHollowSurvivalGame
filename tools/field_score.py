"""Render the original score as sample-aligned loops. Requires NumPy."""
from pathlib import Path
import wave
import numpy as np

OUT = Path(__file__).parents[1] / "assets" / "music"
OUT.mkdir(exist_ok=True)
SR = 22050
rng = np.random.default_rng(452)
# tempo, tonic, scale, bass movement, two melodic answers, lead voice, drum intensity
major = [0,2,4,5,7,9,11]
minor = [0,2,3,5,7,8,10]
dorian = [0,2,3,5,7,9,10]
score = {
 "idle": (78,50,major,[0,4,5,3,0,2,3,4],[2,4,8,7,4,5,4,2,1,2,0,4],"harp",0),
 "mire": (68,45,dorian,[0,3,0,6,2,3,5,0],[0,2,1,-1,3,2,4,5,3,1,-1,0],"reed",0),
 "frost": (84,52,minor,[0,5,2,6,3,0,5,4],[7,9,11,8,6,4,7,5,3,4,1,2],"bell",0),
 "cinder": (94,45,[0,1,3,5,7,8,10],[0,1,0,3,5,4,1,0],[4,7,8,7,5,4,3,1,0,3,1,0],"lute",1),
 "night": (62,47,minor,[0,3,5,2,6,3,4,0],[4,2,7,6,4,1,0,-2,1,2,4,0],"bell",0),
 "combat": (124,48,dorian,[0,0,3,6,0,5,3,4],[7,4,2,4,6,7,8,7,9,6,4,3],"lute",2),
 "stag": (100,43,dorian,[0,0,3,2,0,6,3,0],[0,0,2,3,1,0,4,2,5,4,2,0],"reed",3),
 "queen": (136,50,minor,[0,5,3,4,0,2,6,4],[11,9,7,4,6,8,11,10,8,6,4,7],"bell",3),
 "maw": (146,45,[0,1,4,5,7,8,10],[0,1,0,4,5,3,1,0],[7,8,4,3,1,0,4,3,7,5,4,0],"lute",4)
}

def save(name, samples):
    audio = np.tanh(samples / max(.01, np.std(samples)*4.5)) * .72
    with wave.open(str(OUT / (name+".wav")), "wb") as f:
        f.setparams((1,2,SR,0,"NONE","NONE"))
        f.writeframes((audio*32767).astype("<i2").tobytes())

def timbre(hz, seconds, voice):
    t = np.arange(int(seconds*SR))/SR
    p = 2*np.pi*t*hz
    a, decay = .009, 3.6
    if voice=="bell":
        tone = np.sin(p+.55*np.sin(2.01*p)*np.exp(-6*t))+.19*np.sin(3.006*p)
        decay = 2.5
    elif voice=="reed":
        q = p+.09*np.sin(29*t)
        tone = np.sin(q)+.21*np.sin(3*q)+.07*np.sin(5*q)
        a, decay = .08, 1.4
    elif voice=="pad":
        tone = .52*np.sin(p)+.48*np.sin(p*1.004)+.14*np.sin(2*p)
        a, decay = .35, .45
    elif voice=="bass":
        tone = np.sin(p)+.32*np.sin(2*p)+.13*np.sin(3*p)
        decay = 2
    elif voice=="drum":
        tone = np.sin(p+6*(1-np.exp(-38*t)))+.15*rng.standard_normal(len(t))*np.exp(-80*t)
        a, decay = .002, 6
    else:
        tone = np.sin(p)+np.exp(-5*t)*(.46*np.sin(2*p)+.21*np.sin(3*p)+.1*np.sin(5*p))
        decay = 5 if voice=="lute" else 3
    return tone*np.minimum(1,t/a)*np.exp(-decay*t/seconds)*np.minimum(1,(seconds-t)/.11)

for name,(tempo,key,scale,roots,mel,lead,drums) in score.items():
    beat = 60/tempo
    buf = np.zeros(round(SR*beat*64))
    def note(at, degree, length, volume, voice):
        pitch = key+scale[degree%7]+12*(degree//7)
        hz = 440*2**((pitch-69)/12)
        data = timbre(hz, length*beat, voice)*volume
        start = round(at*beat*SR)%len(buf)
        n = min(len(data),len(buf)-start)
        buf[start:start+n] += data[:n]
        buf[:len(data)-n] += data[n:]
    for i in range(16):
        bar = i*4
        root = roots[i%8]
        for j in (0,2,4,8):
            note(bar, root+j if root+j<12 else root+j-7,4.75,.09 if j!=8 else .045,"pad")
        note(bar,root-7,3.8,.23,"bass")
        for k,d in enumerate([0,4,7,2,4,8,7,4]):
            if drums or (k+i)%3==0:
                note(bar+.5*k,root+d,1.6,.077 if drums else .105,"harp")
        slots = [0,1.5,2.5] if i%2==0 else [.5,1,2]
        for k,offset in enumerate(slots):
            if (not drums and (k+i)%4==0) or (i%8==7 and k>0):
                continue
            d = mel[(3*i+k)%12]+(2 if 8<=i<12 else 0)
            note(bar+offset,d+7,1.85 if k==2 else 1.25,.18,lead)
        if drums:
            for off in ([0,2.5] if drums<3 else [0,.75,2,2.5,3.5]):
                note(bar+off,-10 if off==0 else -6,.92,.31 if off%1==0 else .15,"drum")
            if drums>=2:
                for off in [1,3]:
                    note(bar+off,root-7,.76,.18,"bass")
                    note(bar+off,1,.39,.13,"drum")
            if drums>=3:
                note(bar+3.5,root+4,.5,.13,lead)
    save(name,buf)
cue = np.zeros(int(SR*1.34))
for off,hz in [(0,147),(.22,147),(.48,220)]:
    for v in ["reed","drum"]:
        data = timbre(hz if v=="reed" else hz*.5,.8 if off>.4 else .39,v)
        start = int(SR*off)
        cue[start:start+len(data)] += data
save("wave_call",cue)
