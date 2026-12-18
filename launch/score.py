from pathlib import Path
import numpy as np
import soundfile as sf
from scipy.signal import resample_poly, butter, sosfilt
import hashlib, json
from math import pi

beat = Path("work/beat.wav")
if hashlib.sha256(beat.read_bytes()).hexdigest()!="f44949cbaa5a2f261a3e64ddc1115b690a824362ccae361fc483364cf99e4c3e":
    raise ValueError("Use the original ld47.wav")
music,rate=sf.read(beat)
assert rate==48000
n=int(rate*19.5)
t=np.arange(n)/rate
rng=np.random.default_rng(450)
bed=music[:n].copy()
low=sosfilt(butter(3,600,fs=rate,output="sos"),bed,axis=0)
p=np.interp(t,[0,1.26,1.49,1.5,5.91,6.13,6.98,7.3,9,9.16,10.38,10.63,14.91,15,17.19,17.25,18.76,19.48],[.12,.2,0,.64,.58,.16,.16,.53,.53,.15,.15,.6,.61,.38,.4,.62,.48,0])
mix=bed*p[:,None]
mix[:72000]=low[:72000]*.19
def layer(s,x,gain,pan=0):
    i=round(s*rate)
    x=x[:n-i]*gain
    k=min(len(x)//3,65)
    x[:k]*=np.linspace(0,1,k)
    x[-k:]*=np.linspace(1,0,k)
    mix[i:i+len(x)]+=x[:,None]*np.sqrt([1-pan,1+pan])
def sec(d):return np.arange(int(rate*d))/rate
def note(s,hz,gain,d=.16,pan=0):
    u=sec(d)
    layer(s,np.sin(2*pi*hz*u)*np.exp(-u*5/d),gain,pan)
def key(s,pan=0,g=.14):
    u=sec(.072)
    layer(s,(rng.standard_normal(len(u))*.35+np.sin(2*pi*rng.uniform(660,960)*u))*np.exp(-u*91),g,pan)
def hit(s,g):
    u=sec(.53)
    layer(s,np.sin(2*pi*(50*u+3.1*(1-np.exp(-37*u))))*np.exp(-u*9),g)
def sweep(s,length=.32):
    u=sec(length)
    noise=sosfilt(butter(2,3600,fs=rate,output="sos"),rng.standard_normal(len(u)))
    layer(s-length,noise*(u/length)**3,.18,-.23)
for i in range(12):key(.06+i*.061,i*.05-.3)
for s in [1.5,1.875,2.25,3.15,4.5,6,7.125,9,10.5,12,12.75,15,17.25]:hit(s,.42 if s in [1.5,2.25,4.5,12,17.25] else .23)
for s in [1.5,3.10,4.5,6,9,12,12.75,15,17.25]:sweep(s)
for s in [3.13,3.19,5.98,6.07,7.11,10.49,17.32]:key(s,g=.27)
for i in range(8): note(2.49+i*.069,340*1.15**i,.113,.12,-.6+.15*i)
for i in range(13):note(12+i*.055,530*1.09**i,.05,.08,.4*(-1)**i)
for s in [4.5,7.15,17.25]:
    for i,hz in enumerate([659,830,988]):note(s+i*.094,hz,.15,.46)
env={}
for s,name in [(6.23,'love'),(9.11,'wanted')]:
    sample,sr=sf.read('../examples/'+name+'.wav')
    wave=resample_poly(sample,rate,sr)
    layer(s,np.tanh(wave*2.4),.72)
    env[name]=[round(float(np.std(x)**.6),4) for x in np.array_split(wave,80)]
mix=np.tanh(mix*1.17)*.86
mix[-1400:]*=np.linspace(1,0,1400)[:,None]
sf.write('work/score.wav',mix,rate)
Path('work/env.js').write_text('const envelope = '+json.dumps(env))
