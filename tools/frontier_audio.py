"""Synthesize original mono Foley and attack cues at 24 kHz."""
import math as m
import random
import wave
from array import array
from pathlib import Path

random.seed(33)
rate = 24000
for name, duration in dict(fire=1.25, eat=.47, claw=.35, ice_hit=.54, quill=.31, whisper=5).items():
    samples = []
    pops = [(random.uniform(.01, 1.18), random.uniform(.1,.45)) for _ in range(29)]
    low = mid = band = phase = 0
    for i in range(int(duration * rate)):
        t = i / rate
        x = t / duration
        n = random.uniform(-1,1)
        low += .028*(n-low)
        mid += .32*(n-mid)
        sine = lambda hz: m.sin(m.tau*hz*t)
        pulse = lambda a,w: m.exp(-((t-a)/w)**2)
        if name=="fire":
            s = .74*low + .13*mid + .04*n
            s += sum(amp*n*m.exp(-230*(t-a)) for a,amp in pops if 0<t-a<.03)
            s *= min(1,t*12)*(1-x**2)
        if name=="eat":
            s = sum(pulse(a,.037)*(.32*n+.5*mid+sine(206-145*t)*.19) + pulse(a+.05,.05)*.12*sine(104) for a in [.06,.215,.349])
        if name=="claw":
            s = pulse(.12,.075)*(low*2+mid*.45)+pulse(.19,.06)*(.22*sine(202-320*t)+.12*sine(380-590*t))
        if name=="quill":
            s = pulse(.08,.065)*(.35*mid+.15*sine(1370-1740*t))+.22*pulse(.036,.009)*n
        if name=="ice_hit":
            s = pulse(.1,.066)*(.37*n+low*2)+sum(.11*sine(f)*m.exp(-6*t) for f in [1083,1640,2228,2755])
        if name=="whisper":
            # Breathy, shifting vowel bands over overlapping exhalations.
            phase += m.tau*(650+210*sine(.71)+80*sine(1.3))/rate
            band += .022*(n*m.cos(phase)-band)
            s = (mid*.09+band*m.cos(phase)*1.7+low*.35)*(.68+.22*sine(3.1)+.13*sine(5.1))
            s *= sum(pulse(a,.38) for a in [.47,1.12,2.09,3.03,3.57,4.56])*(.42+x)
        samples.append(s*min(1,t*150,(duration-t)*80))
    peak = max(map(abs,samples))
    with wave.open(str(Path(__file__).parents[1]/'assets'/'sounds'/(name+'.wav')), 'wb') as out:
        out.setparams((1,2,rate,0,'NONE','NONE'))
        out.writeframes(array('h',(int(v*18000/peak) for v in samples)).tobytes())
