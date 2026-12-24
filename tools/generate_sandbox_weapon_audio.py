"""Original synthetic arcade game effects: transient, tonal body and decaying room tail."""
from pathlib import Path
import numpy as np
from scipy.signal import butter,sosfilt
from scipy.io.wavfile import write
SR=44100
OUT=Path(__file__).resolve().parents[1]/'assets'/'sfx'
PROFILES={'pistol':(0.48,190,0.065,0.60),'smg':(0.36,240,0.045,0.48),'rifle':(0.63,115,0.11,0.72),'shotgun':(0.72,82,0.15,0.85),'heavy':(0.90,52,0.23,0.92)}
for j,(family,(duration,tone,decay,low_mix)) in enumerate(PROFILES.items()):
    for v in range(3):
        rng=np.random.default_rng(8601+j*17+v)
        t=np.arange(round(SR*duration))/SR
        noise=rng.normal(0,1,len(t))
        low=sosfilt(butter(2,750,fs=SR,output='sos'),noise)
        mid=sosfilt(butter(2,[500,4000],btype='bandpass',fs=SR,output='sos'),noise)
        top=sosfilt(butter(2,3000,btype='highpass',fs=SR,output='sos'),noise)
        body=np.sin(2*np.pi*tone*(1+0.035*v)*t)*np.exp(-t/(decay*.55))
        transient=(.52*mid+.24*top)*np.exp(-t/.012)
        direct=transient+low_mix*(.64*low+.32*body)*np.exp(-t/decay)
        tail=np.zeros_like(t)
        for delay,level in ((.031,.18),(.057,.115),(.103,.075),(.169,.045)):
            n=round((delay+v*.002)*SR)
            tail[n:]+=direct[:-n]*level
        y=direct+tail+.12*low*np.exp(-t/(decay*1.8))
        y*=np.minimum(1,t/.00035)*np.minimum(1,(duration-t)/.025)
        y=np.tanh(y*2.6);y=y/max(1e-9,np.max(abs(y)))*.91
        write(OUT/f'gun_{family}_{v}.wav',SR,(y*32767).astype(np.int16))
